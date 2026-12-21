using Planly.Domain;

namespace Planly.Editor {

    // The 2D drawing surface: turns pointer and keyboard input into
    // controller operations and paints the result with PlanPainter.
    //
    // It is a Gtk.DrawingArea, so the plan is redrawn by Cairo at the current
    // zoom and always stays sharp; panning and zooming only change the
    // camera, never the document.
    public class PlanView : Gtk.DrawingArea
    {

        private const double ZOOM_STEP = 1.15;
        private const double NUDGE_METERS = 0.01;
        private const double FAST_NUDGE_METERS = 0.10;

        private EditorController controller;
        private PlanPainter painter;
        private PlanPaintState paint_state = new PlanPaintState ();

        private bool fitted = false;
        private int last_width = 0;
        private int last_height = 0;

        private bool panning = false;
        private double pan_last_x = 0.0;
        private double pan_last_y = 0.0;

        private Planly.Domain.Node? dragged_node = null;
        private WallSegment? dragged_wall = null;
        private Opening? dragged_opening = null;
        private Column? dragged_column = null;
        private Furniture? dragged_furniture = null;
        private InstallationPoint? dragged_installation_point = null;
        private double drag_origin_x = 0.0;
        private double drag_origin_y = 0.0;
        private double drag_applied_x = 0.0;
        private double drag_applied_y = 0.0;
        private double drag_column_offset_x = 0.0;
        private double drag_column_offset_y = 0.0;
        private double drag_furniture_offset_x = 0.0;
        private double drag_furniture_offset_y = 0.0;

        private double cursor_world_x = 0.0;
        private double cursor_world_y = 0.0;
        private bool cursor_valid = false;

        private double last_pointer_x = -1.0;
        private double last_pointer_y = -1.0;

        private Gtk.EventControllerMotion motion_controller;
        private Gtk.EventControllerScroll scroll_controller;

        public signal void status_changed ();

        public PlanView (EditorController controller, ColorTheme theme)
        {
            this.controller = controller;
            painter = new PlanPainter (theme);

            hexpand = true;
            vexpand = true;
            set_focusable (true);
            set_cursor_from_name ("crosshair");
            set_draw_func (draw);

            setup_gestures ();
            setup_keyboard ();
            setup_signals ();

            controller.tool_changed.connect (() => {
                update_cursor ();
                queue_draw ();
            });
        }

        // ---- Public status -------------------------------------------------

        public string selection_text ()
        {
            return controller.selection_summary ();
        }

        public string plan_text ()
        {
            return controller.plan_summary ();
        }

        public string cursor_text ()
        {
            if (!cursor_valid) {
                return "—";
            }
            return controller.cursor_summary (cursor_world_x, cursor_world_y);
        }

        public void theme_changed ()
        {
            queue_draw ();
        }

        // ---- Setup ---------------------------------------------------------

        private void setup_gestures ()
        {
            var primary = new Gtk.GestureClick ();
            primary.set_button (Gdk.BUTTON_PRIMARY);
            primary.pressed.connect (on_primary_pressed);
            primary.released.connect (on_primary_released);
            add_controller (primary);

            var middle = new Gtk.GestureClick ();
            middle.set_button (Gdk.BUTTON_MIDDLE);
            middle.pressed.connect (on_middle_pressed);
            middle.released.connect (on_middle_released);
            add_controller (middle);

            var secondary = new Gtk.GestureClick ();
            secondary.set_button (Gdk.BUTTON_SECONDARY);
            secondary.pressed.connect (() => {
                if (controller.is_drawing_route) {
                    controller.cancel_installation_route_draft ();
                } else {
                    controller.end_wall_chain ();
                }
            });
            add_controller (secondary);

            motion_controller = new Gtk.EventControllerMotion ();
            motion_controller.motion.connect (on_motion);
            motion_controller.leave.connect (on_leave);
            add_controller (motion_controller);

            scroll_controller = new Gtk.EventControllerScroll (
                Gtk.EventControllerScrollFlags.BOTH_AXES);
            scroll_controller.scroll.connect (on_scroll);
            add_controller (scroll_controller);
        }

        private void setup_keyboard ()
        {
            var keys = new Gtk.EventControllerKey ();
            keys.key_pressed.connect (on_key_pressed);
            add_controller (keys);
        }

        private void setup_signals ()
        {
            controller.changed.connect (() => {
                queue_draw ();
                status_changed ();
            });
            controller.selection_changed.connect (() => {
                status_changed ();
            });
            controller.camera_changed.connect (() => {
                queue_draw ();
            });
            controller.history_changed.connect (() => {
                status_changed ();
            });
        }

        // ---- Geometry helpers ---------------------------------------------

        private double to_world_x (double screen_x)
        {
            return controller.camera.to_world_x (screen_x);
        }

        private double to_world_y (double screen_y)
        {
            return controller.camera.to_world_y (screen_y);
        }

        private void update_paint_state (double world_x, double world_y)
        {
            paint_state.hover_node = null;
            paint_state.hover_opening = null;
            paint_state.hover_column = null;
            paint_state.hover_furniture = null;
            paint_state.hover_installation_point = null;
            paint_state.hover_installation_route = null;
            paint_state.hover_wall = null;

            var node = controller.node_at (world_x, world_y);
            if (node != null) {
                paint_state.hover_node = node;
            } else {
                var opening = controller.opening_at (world_x, world_y);
                if (opening != null) {
                    paint_state.hover_opening = opening;
                } else {
                    var column = controller.column_at (world_x, world_y);
                    if (column != null) {
                        paint_state.hover_column = column;
                    } else {
                        var furniture = controller.furniture_at (world_x, world_y);
                        if (furniture != null) {
                            paint_state.hover_furniture = furniture;
                        } else {
                            var point = controller.installation_point_at (
                                world_x, world_y);
                            if (point != null) {
                                paint_state.hover_installation_point = point;
                            } else {
                                var route = controller.installation_route_at (
                                    world_x, world_y);
                                if (route != null) {
                                    paint_state.hover_installation_route = route;
                                } else {
                                    paint_state.hover_wall = controller.wall_at (
                                        world_x, world_y);
                                }
                            }
                        }
                    }
                }
            }
            update_cursor ();
        }

        private void update_cursor ()
        {
            if (panning) {
                set_cursor_from_name ("grabbing");
                return;
            }
            if (controller.tool != EditorTool.SELECT) {
                set_cursor_from_name ("crosshair");
                return;
            }
            if (paint_state.hover_node != null || paint_state.hover_wall != null
                || paint_state.hover_opening != null
                || paint_state.hover_column != null
                || paint_state.hover_furniture != null
                || paint_state.hover_installation_point != null
                || paint_state.hover_installation_route != null) {
                set_cursor_from_name ("pointer");
            } else {
                set_cursor_from_name ("default");
            }
        }

        // ---- Drawing -------------------------------------------------------

        private void draw (Gtk.DrawingArea area, Cairo.Context cr, int width, int height)
        {
            painter.paint (cr, width, height, controller, paint_state);
        }

        public override void size_allocate (int width, int height, int baseline)
        {
            base.size_allocate (width, height, baseline);
            controller.set_viewport_size (width, height);

            if (!fitted && width > 1 && height > 1) {
                fitted = true;
                controller.zoom_to_fit ();
            } else if (last_width > 0 && last_height > 0) {
                // Keep the world point at the centre when the window resizes.
                controller.pan_by ((width - last_width) / 2.0,
                    (height - last_height) / 2.0);
            }
            last_width = width;
            last_height = height;
        }

        // ---- Pointer -------------------------------------------------------

        private void on_primary_pressed (int press_count, double x, double y)
        {
            grab_focus ();
            double world_x = to_world_x (x);
            double world_y = to_world_y (y);
            last_pointer_x = x;
            last_pointer_y = y;

            if (controller.tool == EditorTool.WALL) {
                if (press_count >= 2) {
                    controller.end_wall_chain ();
                    return;
                }
                if (controller.draft == null) {
                    controller.start_wall (world_x, world_y);
                } else {
                    controller.commit_draft ();
                }
                update_snap_overlay (world_x, world_y, null);
                return;
            }

            if (controller.tool == EditorTool.INSTALLATION_ROUTE) {
                if (press_count >= 2) {
                    controller.finish_installation_route ();
                } else {
                    controller.place_at (world_x, world_y);
                }
                return;
            }

            if (controller.tool != EditorTool.SELECT) {
                controller.place_at (world_x, world_y);
                return;
            }

            // Select tool: pick, then start dragging what was picked.
            controller.select_at (world_x, world_y);
            if (controller.selected_node != null) {
                dragged_node = controller.selected_node;
                controller.begin_edit ();
            } else if (controller.selected_wall != null) {
                dragged_wall = controller.selected_wall;
                drag_origin_x = world_x;
                drag_origin_y = world_y;
                drag_applied_x = 0.0;
                drag_applied_y = 0.0;
                controller.begin_edit ();
            } else if (controller.selected_opening != null) {
                dragged_opening = controller.selected_opening;
                controller.begin_edit ();
            } else if (controller.selected_column != null) {
                dragged_column = controller.selected_column;
                drag_column_offset_x = dragged_column.x - world_x;
                drag_column_offset_y = dragged_column.y - world_y;
                controller.begin_edit ();
            } else if (controller.selected_furniture != null) {
                dragged_furniture = controller.selected_furniture;
                drag_furniture_offset_x = dragged_furniture.x - world_x;
                drag_furniture_offset_y = dragged_furniture.y - world_y;
                controller.begin_edit ();
            } else if (controller.selected_installation_point != null) {
                dragged_installation_point =
                    controller.selected_installation_point;
                controller.begin_edit ();
            }
        }

        private void on_primary_released (int press_count, double x, double y)
        {
            end_drag ();
        }

        private void end_drag ()
        {
            if (dragged_node == null && dragged_wall == null
                && dragged_opening == null && dragged_column == null
                && dragged_furniture == null
                && dragged_installation_point == null) {
                return;
            }
            dragged_node = null;
            dragged_wall = null;
            dragged_opening = null;
            dragged_column = null;
            dragged_furniture = null;
            dragged_installation_point = null;
            controller.finish_edit ();
            update_paint_state (cursor_world_x, cursor_world_y);
        }

        private void on_middle_pressed (int press_count, double x, double y)
        {
            panning = true;
            pan_last_x = x;
            pan_last_y = y;
            update_cursor ();
        }

        private void on_middle_released (int press_count, double x, double y)
        {
            panning = false;
            update_cursor ();
        }

        private void on_motion (double x, double y)
        {
            last_pointer_x = x;
            last_pointer_y = y;
            double world_x = to_world_x (x);
            double world_y = to_world_y (y);
            cursor_world_x = world_x;
            cursor_world_y = world_y;
            cursor_valid = true;

            if (panning) {
                controller.pan_by (x - pan_last_x, y - pan_last_y);
                pan_last_x = x;
                pan_last_y = y;
                paint_state.show_snap = false;
                status_changed ();
                return;
            }

            if (dragged_node != null) {
                var snap = controller.snap (world_x, world_y, false, 0.0, 0.0,
                    dragged_node);
                controller.move_node (dragged_node, snap.x, snap.y);
                paint_state.snap = snap;
                paint_state.show_snap = true;
                paint_state.cursor_x = world_x;
                paint_state.cursor_y = world_y;
                paint_state.show_cursor = true;
                paint_state.hover_node = null;
                paint_state.hover_wall = null;
                paint_state.hover_opening = null;
                paint_state.hover_column = null;
                paint_state.hover_furniture = null;
                paint_state.hover_installation_point = null;
                paint_state.hover_installation_route = null;
            } else if (dragged_wall != null) {
                double raw_delta_x = world_x - drag_origin_x;
                double raw_delta_y = world_y - drag_origin_y;
                double snapped_delta_x = EditorController.snap_to_grid (raw_delta_x);
                double snapped_delta_y = EditorController.snap_to_grid (raw_delta_y);
                controller.translate_wall (dragged_wall,
                    snapped_delta_x - drag_applied_x,
                    snapped_delta_y - drag_applied_y);
                drag_applied_x = snapped_delta_x;
                drag_applied_y = snapped_delta_y;
                paint_state.show_snap = false;
            } else if (dragged_opening != null) {
                var wall = dragged_opening.wall;
                double offset = EditorController.snap_to_grid (
                    wall.offset_at (world_x, world_y));
                offset = offset.clamp (dragged_opening.width / 2.0,
                    wall.length - dragged_opening.width / 2.0);
                controller.move_opening (dragged_opening, offset);
                paint_state.show_snap = false;
            } else if (dragged_column != null) {
                double target_x = EditorController.snap_to_grid (
                    world_x + drag_column_offset_x);
                double target_y = EditorController.snap_to_grid (
                    world_y + drag_column_offset_y);
                controller.move_column (dragged_column, target_x, target_y);
                paint_state.show_snap = false;
            } else if (dragged_furniture != null) {
                double target_x = EditorController.snap_to_grid (
                    world_x + drag_furniture_offset_x);
                double target_y = EditorController.snap_to_grid (
                    world_y + drag_furniture_offset_y);
                if (!controller.snap_furniture_move (dragged_furniture,
                    target_x, target_y)) {
                    controller.move_furniture (dragged_furniture, target_x, target_y);
                }
                paint_state.show_snap = false;
            } else if (dragged_installation_point != null) {
                double target_x = EditorController.snap_to_grid (world_x);
                double target_y = EditorController.snap_to_grid (world_y);
                controller.move_installation_point (
                    dragged_installation_point, target_x, target_y,
                    dragged_installation_point.height);
                paint_state.show_snap = false;
            } else if (controller.tool == EditorTool.WALL && controller.draft != null) {
                controller.update_draft (world_x, world_y,
                    modifiers_include_shift (motion_controller));
                update_snap_overlay (world_x, world_y, null);
            } else {
                paint_state.show_snap = false;
                paint_state.snap = null;
                update_paint_state (world_x, world_y);
            }

            queue_draw ();
            status_changed ();
        }

        private void update_snap_overlay (double world_x, double world_y,
            Planly.Domain.Node? excluded_node)
        {
            double origin_x = 0.0;
            double origin_y = 0.0;
            if (controller.draft != null) {
                origin_x = controller.draft.start.x;
                origin_y = controller.draft.start.y;
            }

            var snap = controller.snap (world_x, world_y,
                controller.draft != null && modifiers_include_shift (motion_controller),
                origin_x, origin_y, excluded_node);
            paint_state.snap = snap;
            paint_state.show_snap = true;
            paint_state.cursor_x = world_x;
            paint_state.cursor_y = world_y;
            paint_state.show_cursor = true;
            paint_state.hover_node = null;
            paint_state.hover_wall = null;
            paint_state.hover_opening = null;
            paint_state.hover_column = null;
            paint_state.hover_furniture = null;
            paint_state.hover_installation_point = null;
            paint_state.hover_installation_route = null;
        }

        private void on_leave ()
        {
            cursor_valid = false;
            paint_state.hover_node = null;
            paint_state.hover_wall = null;
            paint_state.hover_opening = null;
            paint_state.hover_column = null;
            paint_state.hover_furniture = null;
            paint_state.hover_installation_point = null;
            paint_state.hover_installation_route = null;
            paint_state.show_snap = false;
            paint_state.snap = null;
            queue_draw ();
            status_changed ();
        }

        private bool on_scroll (double delta_x, double delta_y)
        {
            if (modifiers_include_shift (scroll_controller)) {
                controller.pan_by (delta_y * 24.0, 0.0);
                return true;
            }

            double factor = Math.pow (ZOOM_STEP, -delta_y);
            double focus_x = last_pointer_x >= 0.0 ? last_pointer_x
                : controller.camera.to_screen_x (0.0);
            double focus_y = last_pointer_y >= 0.0 ? last_pointer_y
                : controller.camera.to_screen_y (0.0);
            controller.zoom_at (focus_x, focus_y, factor);
            return true;
        }

        // Scroll and motion events carry their modifiers on the controller
        // that is handling them.
        private bool modifiers_include_shift (Gtk.EventController source)
        {
            return (source.get_current_event_state ()
                & Gdk.ModifierType.SHIFT_MASK) != 0;
        }

        // ---- Keyboard ------------------------------------------------------

        private bool on_key_pressed (uint keyval, uint keycode,
            Gdk.ModifierType modifier)
        {
            bool control = (modifier & Gdk.ModifierType.CONTROL_MASK) != 0;
            bool shift = (modifier & Gdk.ModifierType.SHIFT_MASK) != 0;

            switch (keyval) {
            case Gdk.Key.Delete:
                controller.delete_selection ();
                return true;
            case Gdk.Key.BackSpace:
                if (controller.is_drawing_route) {
                    controller.remove_last_installation_route_vertex ();
                    return true;
                }
                controller.delete_selection ();
                return true;
            case Gdk.Key.Escape:
                if (controller.is_drawing_route) {
                    controller.cancel_installation_route_draft ();
                } else if (controller.draft != null) {
                    controller.end_wall_chain ();
                } else {
                    controller.clear_selection ();
                }
                return true;
            case Gdk.Key.Return:
            case Gdk.Key.KP_Enter:
                if (controller.is_drawing_route) {
                    controller.finish_installation_route ();
                    return true;
                }
                if (controller.draft != null) {
                    controller.commit_draft ();
                    controller.end_wall_chain ();
                    return true;
                }
                break;
            case Gdk.Key.z:
                if (control) {
                    if (shift) {
                        controller.redo ();
                    } else {
                        controller.undo ();
                    }
                    return true;
                }
                break;
            case Gdk.Key.y:
                if (control) {
                    controller.redo ();
                    return true;
                }
                break;
            case Gdk.Key.w:
            case Gdk.Key.W:
                if (!control) {
                    controller.tool = EditorTool.WALL;
                    return true;
                }
                break;
            case Gdk.Key.v:
            case Gdk.Key.V:
                if (!control) {
                    controller.tool = EditorTool.SELECT;
                    return true;
                }
                break;
            case Gdk.Key.d:
            case Gdk.Key.D:
                if (!control) {
                    controller.tool = EditorTool.DOOR;
                    return true;
                }
                break;
            case Gdk.Key.n:
            case Gdk.Key.N:
                if (!control) {
                    controller.tool = EditorTool.WINDOW;
                    return true;
                }
                break;
            case Gdk.Key.c:
            case Gdk.Key.C:
                if (!control) {
                    controller.tool = EditorTool.COLUMN;
                    return true;
                }
                break;
            case Gdk.Key.p:
            case Gdk.Key.P:
                if (!control) {
                    controller.tool = EditorTool.INSTALLATION_POINT;
                    return true;
                }
                break;
            case Gdk.Key.r:
            case Gdk.Key.R:
                if (!control) {
                    controller.tool = EditorTool.INSTALLATION_ROUTE;
                    return true;
                }
                break;
            case Gdk.Key.f:
            case Gdk.Key.F:
                if (!control) {
                    controller.zoom_to_fit ();
                    return true;
                }
                break;
            case Gdk.Key.Left:
                return nudge (-(shift ? FAST_NUDGE_METERS : NUDGE_METERS), 0.0);
            case Gdk.Key.Right:
                return nudge (shift ? FAST_NUDGE_METERS : NUDGE_METERS, 0.0);
            case Gdk.Key.Up:
                return nudge (0.0, -(shift ? FAST_NUDGE_METERS : NUDGE_METERS));
            case Gdk.Key.Down:
                return nudge (0.0, shift ? FAST_NUDGE_METERS : NUDGE_METERS);
            default:
                break;
            }
            return false;
        }

        private bool nudge (double delta_x, double delta_y)
        {
            if (controller.selected_node != null) {
                controller.begin_edit ();
                controller.move_node (controller.selected_node,
                    controller.selected_node.x + delta_x,
                    controller.selected_node.y + delta_y);
                controller.finish_edit ();
                return true;
            }
            if (controller.selected_wall != null) {
                controller.begin_edit ();
                controller.translate_wall (controller.selected_wall, delta_x, delta_y);
                controller.finish_edit ();
                return true;
            }
            if (controller.selected_furniture != null) {
                var item = controller.selected_furniture;
                controller.begin_edit ();
                controller.move_furniture (item, item.x + delta_x, item.y + delta_y);
                controller.finish_edit ();
                return true;
            }
            if (controller.selected_installation_point != null) {
                var point = controller.selected_installation_point;
                controller.begin_edit ();
                controller.move_installation_point (point,
                    point.x + delta_x, point.y + delta_y, point.height);
                controller.finish_edit ();
                return true;
            }
            return false;
        }
    }
}
