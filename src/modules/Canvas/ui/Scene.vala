namespace Planly.Canvas {

    // Main drawing canvas.
    //
    // This widget owns only interaction and rendering: mouse/keyboard
    // handling, the Cairo cache and the selection overlay. The document
    // (shapes, selection, tool, zoom) lives in CanvasController, and every
    // mutation goes through an Action. The widget is bound to its
    // controller with bind_controller() because GtkBuilder creates it
    // from window.ui without constructor arguments.
    //
    // Zoom applies cr.scale(zoom, zoom) when painting; mouse events are
    // divided by the zoom level to obtain logical canvas coordinates.
    //
    // WALL tool — click-to-click model:
    //   Click            -> place vertex / start wall
    //   Motion           -> segment preview
    //   Double click     -> finish wall (open)
    //   Double click near the origin -> close polygon
    //   Escape           -> cancel
    //
    // SELECT tool — two editing modes:
    //   TRANSFORM mode (single click on a shape)
    //     Drag body        -> move
    //     Drag corner      -> resize
    //     Drag rotate knob -> rotate
    //   VERTEX mode (double click on a shape)
    //     Drag vertex      -> move vertex
    //     Shift vertical   -> snap X to the nearest vertex
    //     Shift horizontal -> snap Y to the nearest vertex
    //     Click on body    -> back to TRANSFORM mode
    //     Escape           -> back to TRANSFORM mode
    //   Click on empty canvas -> deselect
    public class Scene : Gtk.DrawingArea
    {

        // Selection modes of the selected shape.
        private enum SelectionMode {
            NONE,
            TRANSFORM,
            VERTEX
        }

        // Ongoing pointer interaction.
        private enum InteractionType {
            NONE,
            MOVE,
            RESIZE,
            ROTATE,
            VERTEX,
            BEZIER_HANDLE
        }

        // Minimum canvas size and margin around the content (logical px).
        private const double CANVAS_MIN_WIDTH = 1280.0;
        private const double CANVAS_MIN_HEIGHT = 800.0;
        private const double CANVAS_CONTENT_PAD = 300.0;

        private CanvasController controller;
        private ColorTheme color_theme;
        private WallRenderer wall_renderer;

        // Mirrors of the controller state, updated through its signals.
        private double zoom_level = 1.0;
        private ToolType active_tool = ToolType.SELECT;
        private Shape? selected_shape = null;

        // Wall being drawn click by click (not yet on the canvas).
        private Wall? wall_being_drawn = null;
        // True when the last single press actually added a vertex.
        private bool wall_vertex_was_added = false;

        private SelectionMode selection_mode = SelectionMode.NONE;
        private InteractionType interaction_type = InteractionType.NONE;
        private double interaction_start_x = 0.0;
        private double interaction_start_y = 0.0;

        // Resize
        private int resize_corner = -1;
        private double resize_anchor_x = 0.0;
        private double resize_anchor_y = 0.0;
        private double resize_original_width = 0.0;
        private double resize_original_height = 0.0;

        // Rotation
        private double rotation_center_x = 0.0;
        private double rotation_center_y = 0.0;
        private double rotation_original_angle = 0.0;

        // Snapshot taken at the start of a drag, to revert on collision.
        private Vertex[] snapshot_vertices = {};

        // Dragged vertex (during a drag)
        private int vertex_drag_index = -1;

        // Vertex selected for keyboard control (-1 = none)
        private int selected_vertex_index = -1;

        // Bézier handle being dragged
        private int bezier_vertex_index = -1;
        private bool is_outgoing_bezier_handle = false;

        // Shift held (for vertex snapping)
        private bool is_shift_pressed = false;

        // Transform handle sizes
        private const double TH_SIZE = 5.0;
        private const double ROT_DIST = 28.0;

        // Cairo cache
        private Cairo.ImageSurface cache_surface;
        private Cairo.Context cache_cr;

        // Event controllers
        private Gtk.EventControllerScroll scroll_ctrl;
        private Gtk.EventControllerMotion motion_ctrl;

        public signal void metrics_updated(string size_px, string size_m, string area_m2);

        // Binds the widget to its controller and theme. Called by Window
        // right after the GtkTemplate children are initialized.
        public void bind_controller(CanvasController controller, ColorTheme color_theme)
        {
            this.controller = controller;
            this.color_theme = color_theme;
            wall_renderer = new WallRenderer(color_theme);

            selected_shape = controller.selected_shape;
            active_tool = controller.active_tool;
            zoom_level = controller.zoom_level;

            controller.selection_changed.connect((shape) => {
                selected_shape = shape;
                queue_draw();
            });
            controller.tool_changed.connect((tool) => {
                apply_tool_change(tool);
            });
            controller.zoom_changed.connect((level) => {
                zoom_level = level;
                update_size_request();
                queue_draw();
            });
            controller.shapes_changed.connect(() => {
                update_size_request();
                rebuild_cache();
                queue_draw();
            });

            rebuild_cache();
            queue_draw();
        }

        construct {
            cache_surface = new Cairo.ImageSurface(
                Cairo.Format.ARGB32, (int) CANVAS_MIN_WIDTH, (int) CANVAS_MIN_HEIGHT
                );
            cache_cr = new Cairo.Context(cache_surface);
            clear_cache_background();

            hexpand = true;
            vexpand = true;

            set_focusable(true);
            update_size_request();
            set_draw_func(draw_func);
            setup_controllers();

            // When the widget grows, grow the cache
            // so shapes stay visible across the viewport.
            resize.connect(on_widget_resized);
        }

        private void setup_controllers()
        {
            var click = new Gtk.GestureClick();
            click.set_button(Gdk.BUTTON_PRIMARY);
            click.pressed.connect(on_pressed);
            click.released.connect(on_released);
            add_controller(click);

            motion_ctrl = new Gtk.EventControllerMotion();
            motion_ctrl.motion.connect(on_motion);
            add_controller(motion_ctrl);

            var key = new Gtk.EventControllerKey();
            key.key_pressed.connect(on_key_pressed);
            key.key_released.connect(on_key_released);
            add_controller(key);

            scroll_ctrl = new Gtk.EventControllerScroll(
                Gtk.EventControllerScrollFlags.VERTICAL
                );
            scroll_ctrl.set_propagation_phase(Gtk.PropagationPhase.CAPTURE);
            scroll_ctrl.scroll.connect(on_scroll);
            add_controller(scroll_ctrl);
        }

        private double to_canvas(double wc)
        {
            return wc / zoom_level;
        }

        private void on_pressed(int n_press, double x, double y)
        {
            grab_focus();
            double canvas_x = to_canvas(x);
            double canvas_y = to_canvas(y);

            if (active_tool == ToolType.WALL) {
                handle_wall_click(n_press, canvas_x, canvas_y);
                return;
            }

            if (active_tool == ToolType.SELECT) {
                on_select_press(n_press, canvas_x, canvas_y);
            }
        }

        private void on_select_press(int n_press, double canvas_x, double canvas_y)
        {
            if (n_press == 2) {
                handle_select_double_click(canvas_x, canvas_y);
            } else {
                handle_select_single_click(canvas_x, canvas_y);
            }
        }

        private void handle_select_double_click(double canvas_x, double canvas_y)
        {
            if (selection_mode == SelectionMode.VERTEX && selected_shape is Wall) {
                if (try_toggle_bezier_on_vertex(canvas_x, canvas_y)) return;
                if (try_insert_vertex_on_segment(canvas_x, canvas_y)) return;
            }

            if (selected_shape != null &&
                (selected_shape.contains_point(canvas_x, canvas_y) ||
                selected_shape.has_handle_at(canvas_x, canvas_y))) {
                interaction_type = InteractionType.NONE;
                enter_vertex_mode();
            } else {
                Shape? found_shape = controller.hit_shape(canvas_x, canvas_y);
                if (found_shape != null && found_shape != selected_shape) {
                    do_select(found_shape);
                    enter_transform_mode();
                }
            }
        }

        private void handle_select_single_click(double canvas_x, double canvas_y)
        {
            if (selection_mode == SelectionMode.VERTEX && selected_shape != null) {
                if (selected_shape is Wall) {
                    if (try_start_bezier_drag(canvas_x, canvas_y)) return;
                    if (try_start_vertex_drag(canvas_x, canvas_y)) return;
                }
                if (selected_shape.contains_point(canvas_x, canvas_y)) return;
            }

            if (selection_mode == SelectionMode.TRANSFORM && selected_shape != null) {
                if (try_start_rotation(canvas_x, canvas_y)) return;
                var bounding_box = selected_shape.get_bbox();
                int handle_index = hit_resize_handle(bounding_box, canvas_x, canvas_y);
                if (handle_index >= 0) {
                    start_resize(handle_index, bounding_box, canvas_x, canvas_y);
                    return;
                }
            }

            Shape? found_shape = controller.hit_shape(canvas_x, canvas_y);
            do_select(found_shape);
            if (found_shape != null) {
                enter_transform_mode();
                interaction_type = InteractionType.MOVE;
                interaction_start_x = canvas_x;
                interaction_start_y = canvas_y;
                metrics_updated(found_shape.get_size_px(), found_shape.get_size_m(),
                    found_shape.get_area_m2());
            } else {
                selection_mode = SelectionMode.NONE;
                interaction_type = InteractionType.NONE;
                metrics_updated("", "", "");
            }
        }

        // Applies a tool change coming from the controller: cancels any
        // wall being drawn and clears the selection.
        private void apply_tool_change(ToolType tool)
        {
            active_tool = tool;
            wall_being_drawn = null;
            wall_vertex_was_added = false;
            interaction_type = InteractionType.NONE;

            if (selected_shape != null) {
                controller.select_shape(null);
                selection_mode = SelectionMode.NONE;
                rebuild_cache();
            }

            queue_draw();
        }

        // Called when the color theme changes so the cache is rebuilt
        // with the new palette.
        public void theme_changed()
        {
            rebuild_cache();
            queue_draw();
        }

        public void zoom_reset()
        {
            if (controller != null) {
                controller.zoom_reset();
            }
        }

        public void zoom_in()
        {
            if (controller != null) {
                controller.zoom_in();
            }
        }

        public void zoom_out()
        {
            if (controller != null) {
                controller.zoom_out();
            }
        }

        // Toggles Bézier on the vertex under (canvas_x, canvas_y). Returns true when it acted.
        private bool try_toggle_bezier_on_vertex(double canvas_x, double canvas_y)
        {
            var wall = (Wall) selected_shape;
            int vertex_index = wall.find_vertex(canvas_x, canvas_y);
            if (vertex_index < 0) return false;
            interaction_type = InteractionType.NONE;
            new ToggleBezierAction(wall).execute(vertex_index);
            rebuild_cache();
            queue_draw();
            return true;
        }

        // Inserts a vertex on the segment under (canvas_x, canvas_y). Returns true when it acted.
        private bool try_insert_vertex_on_segment(double canvas_x, double canvas_y)
        {
            var wall = (Wall) selected_shape;
            if (wall.has_handle_at(canvas_x, canvas_y)) return false;
            double proj_x, proj_y;
            int seg = wall.find_segment_at(canvas_x, canvas_y, 10.0, out proj_x, out proj_y);
            if (seg < 0) return false;
            int new_idx = new InsertVertexAction(wall).execute(seg, proj_x, proj_y);
            vertex_drag_index   = new_idx;
            interaction_type = InteractionType.VERTEX;
            interaction_start_x = proj_x;
            interaction_start_y = proj_y;
            rebuild_cache();
            queue_draw();
            return true;
        }

        // Starts dragging a Bézier handle. Returns true when it acted.
        private bool try_start_bezier_drag(double canvas_x, double canvas_y)
        {
            bool is_outgoing_handle;
            int bezier_index = ((Wall) selected_shape).find_bezier_handle(
                canvas_x, canvas_y, out is_outgoing_handle);
            if (bezier_index < 0) return false;
            bezier_vertex_index        = bezier_index;
            is_outgoing_bezier_handle  = is_outgoing_handle;
            interaction_type = InteractionType.BEZIER_HANDLE;
            interaction_start_x        = canvas_x;
            interaction_start_y        = canvas_y;
            take_transform_snapshot();
            return true;
        }

        // Selects a vertex and starts dragging it. Returns true when it acted.
        private bool try_start_vertex_drag(double canvas_x, double canvas_y)
        {
            var wall = (Wall) selected_shape;
            int vertex_index = wall.find_vertex(canvas_x, canvas_y);
            if (vertex_index < 0) return false;
            selected_vertex_index      = vertex_index;
            wall.selected_vertex       = vertex_index;
            vertex_drag_index          = vertex_index;
            interaction_type = InteractionType.VERTEX;
            interaction_start_x        = canvas_x;
            interaction_start_y        = canvas_y;
            take_transform_snapshot();
            rebuild_cache();
            queue_draw();
            return true;
        }

        // Starts rotation when the cursor is over the rotation handle. Returns true when it acted.
        private bool try_start_rotation(double canvas_x, double canvas_y)
        {
            var bounding_box = selected_shape.get_bbox();
            double rotation_handle_x = bounding_box.x + bounding_box.w / 2.0;
            double rotation_handle_y = bounding_box.y - ROT_DIST;
            if (dist2(canvas_x, canvas_y, rotation_handle_x, rotation_handle_y) >
                (TH_SIZE + 3) * (TH_SIZE + 3)) return false;
            interaction_type = InteractionType.ROTATE;
            interaction_start_x    = canvas_x;
            interaction_start_y    = canvas_y;
            rotation_center_x      = bounding_box.x + bounding_box.w / 2.0;
            rotation_center_y      = bounding_box.y + bounding_box.h / 2.0;
            rotation_original_angle = Math.atan2(canvas_y - rotation_center_y,
                    canvas_x - rotation_center_x);
            take_transform_snapshot();
            return true;
        }

        private void on_released(int n_press, double x, double y)
        {
            if (active_tool == ToolType.SELECT) {
                interaction_type = InteractionType.NONE;
                resize_corner       = -1;
                vertex_drag_index   = -1;
                bezier_vertex_index = -1;
                rebuild_cache();
                // Update the size request on release (not during the drag)
                update_size_request();
                queue_draw();
                if (selected_shape != null) {
                    metrics_updated(
                        selected_shape.get_size_px(),
                        selected_shape.get_size_m(),
                        selected_shape.get_area_m2()
                        );
                }
                return;
            }
        }

        private void on_motion(double x, double y)
        {
            double canvas_x = to_canvas(x);
            double canvas_y = to_canvas(y);

            var ev = motion_ctrl.get_current_event();
            if (ev != null) {
                var mods  = ev.get_modifier_state();
                is_shift_pressed = (mods & Gdk.ModifierType.SHIFT_MASK) != 0;
            }

            if (wall_being_drawn != null) {
                wall_being_drawn.update_preview(canvas_x, canvas_y);

                // Calcular si la previsualización actual está bloqueada
                int vertex_count  = wall_being_drawn.vertex_count;
                double last_x = wall_being_drawn.get_vertex_x(vertex_count - 1);
                double last_y = wall_being_drawn.get_vertex_y(vertex_count - 1);

                bool has_collision = controller.would_block_drawing(last_x, last_y, canvas_x, canvas_y) ||
                    wall_being_drawn.new_segment_crosses_self(
                    last_x, last_y, canvas_x, canvas_y, vertex_count - 1);

                // Near the first vertex: check enclosure and closing self-crossing
                if (!has_collision && wall_being_drawn.near_first_vertex(canvas_x, canvas_y)) {
                    double first_x = wall_being_drawn.get_vertex_x(0);
                    double first_y = wall_being_drawn.get_vertex_y(0);
                    has_collision = controller.would_enclose_existing(wall_being_drawn) ||
                        wall_being_drawn.new_segment_crosses_self(
                        last_x, last_y, first_x, first_y, vertex_count - 1, true);
                }
                wall_being_drawn.preview_blocked = has_collision;

                queue_draw();
                metrics_updated(
                    wall_being_drawn.get_size_px(),
                    wall_being_drawn.get_size_m(),
                    wall_being_drawn.get_area_m2()
                    );
                return;
            }

            if (active_tool == ToolType.SELECT && selected_shape != null) {
                switch (interaction_type) {
                case InteractionType.MOVE: do_move(canvas_x, canvas_y); return;
                case InteractionType.RESIZE: do_resize(canvas_x, canvas_y); return;
                case InteractionType.ROTATE: do_rotate(canvas_x, canvas_y); return;
                case InteractionType.VERTEX: do_vertex(canvas_x, canvas_y); return;
                case InteractionType.BEZIER_HANDLE: do_bezier(canvas_x, canvas_y); return;
                }
                return;
            }
        }

        private void handle_wall_click(int n_press, double canvas_x, double canvas_y)
        {
            if (n_press == 2) {
                handle_wall_double_click(canvas_x, canvas_y);
            } else {
                handle_wall_single_click(canvas_x, canvas_y);
            }
        }

        private void handle_wall_double_click(double canvas_x, double canvas_y)
        {
            if (wall_being_drawn == null) return;

            if (wall_vertex_was_added) {
                wall_being_drawn.remove_last_vertex();
                wall_vertex_was_added = false;
            }

            if (wall_being_drawn.near_first_vertex(canvas_x, canvas_y)) {
                if (closing_segment_is_valid()) {
                    wall_being_drawn.close();
                    commit_wall();
                } else {
                    cancel_wall();
                }
            } else if (wall_being_drawn.vertex_count >= 2) {
                if (try_close_wall_via_point(canvas_x, canvas_y)) {
                    commit_wall();
                } else {
                    queue_draw();  // the user must use the green point or Escape
                }
            } else {
                cancel_wall();
            }
        }

        private void handle_wall_single_click(double canvas_x, double canvas_y)
        {
            wall_vertex_was_added = false;

            if (wall_being_drawn == null) {
                if (!controller.would_block_drawing(canvas_x, canvas_y, canvas_x, canvas_y)) {
                    wall_being_drawn = new Wall();
                    wall_being_drawn.start_draw(canvas_x, canvas_y);
                }
            } else if (wall_being_drawn.near_first_vertex(canvas_x, canvas_y)) {
                if (closing_segment_is_valid()) {
                    wall_being_drawn.close();
                    commit_wall();
                    return;
                }
            } else {
                int vertex_count = wall_being_drawn.vertex_count;
                double last_x = wall_being_drawn.get_vertex_x(vertex_count - 1);
                double last_y = wall_being_drawn.get_vertex_y(vertex_count - 1);
                if (!controller.would_block_drawing(last_x, last_y, canvas_x, canvas_y) &&
                    !wall_being_drawn.new_segment_crosses_self(
                        last_x, last_y, canvas_x, canvas_y, vertex_count - 1)) {
                    new AddVertexAction(wall_being_drawn).execute(canvas_x, canvas_y);
                    wall_vertex_was_added = true;
                }
            }
            queue_draw();
        }

        // True when the closing segment V(n-1)->V0 can be drawn (no collision, no self-crossing).
        private bool closing_segment_is_valid()
        {
            int vertex_count = wall_being_drawn.vertex_count;
            double last_x = wall_being_drawn.get_vertex_x(vertex_count - 1);
            double last_y = wall_being_drawn.get_vertex_y(vertex_count - 1);
            double first_x = wall_being_drawn.get_vertex_x(0);
            double first_y = wall_being_drawn.get_vertex_y(0);
            return !controller.would_block_drawing(last_x, last_y, first_x, first_y) &&
                   !controller.would_enclose_existing(wall_being_drawn) &&
                   !wall_being_drawn.new_segment_crosses_self(
                last_x, last_y, first_x, first_y, vertex_count - 1, true);
        }

        // Tries to close the wall adding (canvas_x, canvas_y) before V0. Returns true on success.
        private bool try_close_wall_via_point(double canvas_x, double canvas_y)
        {
            int vertex_count = wall_being_drawn.vertex_count;
            double last_x  = wall_being_drawn.get_vertex_x(vertex_count - 1);
            double last_y  = wall_being_drawn.get_vertex_y(vertex_count - 1);
            double first_x = wall_being_drawn.get_vertex_x(0);
            double first_y = wall_being_drawn.get_vertex_y(0);

            if (controller.would_block_drawing(last_x, last_y, canvas_x, canvas_y) ||
                controller.would_block_drawing(canvas_x, canvas_y, first_x, first_y) ||
                wall_being_drawn.new_segment_crosses_self(
                    last_x, last_y, canvas_x, canvas_y, vertex_count - 1)) {
                return false;
            }

            new AddVertexAction(wall_being_drawn).execute(canvas_x, canvas_y);
            int new_vertex_count = wall_being_drawn.vertex_count;
            if (controller.would_enclose_existing(wall_being_drawn) ||
                wall_being_drawn.new_segment_crosses_self(
                    wall_being_drawn.get_vertex_x(new_vertex_count - 1),
                    wall_being_drawn.get_vertex_y(new_vertex_count - 1),
                    first_x, first_y, new_vertex_count - 1, true)) {
                wall_being_drawn.remove_last_vertex();
                return false;
            }

            wall_being_drawn.close();
            return true;
        }

        // Stores the finished wall on the canvas through the controller.
        private void commit_wall()
        {
            if (wall_being_drawn == null) {
                return;
            }
            var finished_wall = wall_being_drawn;
            wall_being_drawn = null;
            new FinishWallAction(finished_wall).execute();
            controller.create_wall(finished_wall);
            queue_draw();
            metrics_updated("", "", "");
        }

        // Discards the wall being drawn without storing it.
        private void cancel_wall()
        {
            wall_being_drawn = null;
            queue_draw();
            metrics_updated("", "", "");
        }

        private void do_move(double canvas_x, double canvas_y)
        {
            double delta_x = canvas_x - interaction_start_x;
            double delta_y = canvas_y - interaction_start_y;

            // Try the full movement
            new MoveShapeAction(selected_shape).execute(delta_x, delta_y);

            if (!controller.collides_with_any(selected_shape)) {
                // No collision: accept it
                interaction_start_x = canvas_x;
                interaction_start_y = canvas_y;
            } else {
                // Revert the combined movement
                new MoveShapeAction(selected_shape).execute(-delta_x, -delta_y);

                // Slide along X
                if (Math.fabs(delta_x) > 0.01) {
                    new MoveShapeAction(selected_shape).execute(delta_x, 0.0);
                    if (!controller.collides_with_any(selected_shape)) {
                        interaction_start_x = canvas_x;   // X accepted
                    } else {
                        new MoveShapeAction(selected_shape).execute(-delta_x, 0.0);
                    }
                }

                // Slide along Y (on top of the X attempt)
                if (Math.fabs(delta_y) > 0.01) {
                    new MoveShapeAction(selected_shape).execute(0.0, delta_y);
                    if (!controller.collides_with_any(selected_shape)) {
                        interaction_start_y = canvas_y;   // Y accepted
                    } else {
                        new MoveShapeAction(selected_shape).execute(0.0, -delta_y);
                    }
                }
            }

            rebuild_cache();
            queue_draw();
            metrics_updated(selected_shape.get_size_px(), selected_shape.get_size_m(),
                selected_shape.get_area_m2());
        }

        private void do_resize(double canvas_x, double canvas_y)
        {
            if (!(selected_shape is Wall)) return;
            var wall = (Wall) selected_shape;

            double sx_des = resize_original_width > 1.0
                ? double.max(Math.fabs(canvas_x - resize_anchor_x) / resize_original_width, 0.01)
                : 1.0;
            double sy_des = resize_original_height > 1.0
                ? double.max(Math.fabs(canvas_y - resize_anchor_y) / resize_original_height, 0.01)
                : 1.0;

            restore_transform_snapshot(wall);
            new ResizeShapeAction(wall).execute(sx_des, sy_des, resize_anchor_x, resize_anchor_y);

            if (controller.collides_with_any(wall)) {
                // Find the largest collision-free scale factor
                double best_factor = 0.0, lower_bound = 0.0, upper_bound = 1.0;
                for (int i = 0; i < 8; i++) {
                    double midpoint_factor = (lower_bound + upper_bound) / 2.0;
                    restore_transform_snapshot(wall);
                    new ResizeShapeAction(wall).execute(1.0 + midpoint_factor * (sx_des - 1.0),
                        1.0 + midpoint_factor * (sy_des - 1.0),
                        resize_anchor_x, resize_anchor_y);
                    if (controller.collides_with_any(wall)) upper_bound = midpoint_factor;
                    else {
                        best_factor = midpoint_factor; lower_bound = midpoint_factor;
                    }
                }
                restore_transform_snapshot(wall);
                if (best_factor > 0.0) {
                    new ResizeShapeAction(wall).execute(1.0 + best_factor * (sx_des - 1.0),
                        1.0 + best_factor * (sy_des - 1.0),
                        resize_anchor_x, resize_anchor_y);
                }
            }

            rebuild_cache();
            queue_draw();
            metrics_updated(wall.get_size_px(), wall.get_size_m(), wall.get_area_m2());
        }

        private void do_rotate(double canvas_x, double canvas_y)
        {
            if (!(selected_shape is Wall)) return;
            var wall  = (Wall) selected_shape;
            double delta_des = Math.atan2(canvas_y - rotation_center_y,
                    canvas_x - rotation_center_x)
                - rotation_original_angle;

            restore_transform_snapshot(wall);
            new RotateShapeAction(wall).execute(delta_des, rotation_center_x, rotation_center_y);

            if (controller.collides_with_any(wall)) {
                // Find the largest collision-free rotation angle
                double best_factor = 0.0, lower_bound = 0.0, upper_bound = 1.0;
                for (int i = 0; i < 8; i++) {
                    double midpoint_factor = (lower_bound + upper_bound) / 2.0;
                    restore_transform_snapshot(wall);
                    new RotateShapeAction(wall).execute(midpoint_factor * delta_des,
                        rotation_center_x, rotation_center_y);
                    if (controller.collides_with_any(wall)) upper_bound = midpoint_factor;
                    else {
                        best_factor = midpoint_factor; lower_bound = midpoint_factor;
                    }
                }
                restore_transform_snapshot(wall);
                if (best_factor > 0.0) {
                    new RotateShapeAction(wall).execute(best_factor * delta_des,
                        rotation_center_x, rotation_center_y);
                }
            }

            rebuild_cache();
            queue_draw();
            metrics_updated(wall.get_size_px(), wall.get_size_m(), wall.get_area_m2());
        }

        private void do_bezier(double canvas_x, double canvas_y)
        {
            if (!(selected_shape is Wall)) return;
            var wall = (Wall) selected_shape;

            // Restore the drag-start state, apply, and check collisions
            restore_transform_snapshot(wall);
            new MoveBezierHandleAction(wall).execute(bezier_vertex_index, is_outgoing_bezier_handle,
                canvas_x, canvas_y);
            if (controller.collides_with_any(wall)) restore_transform_snapshot(wall);

            rebuild_cache();
            queue_draw();
            metrics_updated(wall.get_size_px(), wall.get_size_m(), wall.get_area_m2());
        }

        private void do_vertex(double canvas_x, double canvas_y)
        {
            if (!(selected_shape is Wall)) return;
            var wall = (Wall) selected_shape;

            double final_x = canvas_x, final_y = canvas_y;
            if (is_shift_pressed) {
                double tdx = canvas_x - interaction_start_x;
                double tdy = canvas_y - interaction_start_y;
                if (Math.fabs(tdy) >= Math.fabs(tdx)) {
                    final_x = controller.snap_nearest_x(canvas_x, wall, vertex_drag_index);
                } else {
                    final_y = controller.snap_nearest_y(canvas_y, wall, vertex_drag_index);
                }
            }

            // Restore the drag-start state, apply, and check collision/self-intersection
            restore_transform_snapshot(wall);
            new MoveVertexAction(wall).execute(vertex_drag_index, final_x, final_y);
            if (controller.collides_with_any(wall) || wall.has_self_intersection()) {
                restore_transform_snapshot(wall);
            }

            rebuild_cache();
            queue_draw();
            metrics_updated(wall.get_size_px(), wall.get_size_m(), wall.get_area_m2());
        }

        // Applies the selection through the controller without changing
        // the mode. Also resets the keyboard-selected vertex index.
        private void do_select(Shape? target)
        {
            selected_vertex_index = -1;
            controller.select_shape(target);
        }

        // Enters TRANSFORM mode (bounding box + scale/rotate handles).
        private void enter_transform_mode()
        {
            selection_mode = SelectionMode.TRANSFORM;
            selected_vertex_index = -1;
            if (selected_shape != null) {
                selected_shape.vertex_handles_visible = false;
                if (selected_shape is Wall) {
                    ((Wall) selected_shape).selected_vertex = -1;
                }
            }
            rebuild_cache();
            queue_draw();
        }

        // Enters VERTEX mode (vertex handles, no bounding box).
        private void enter_vertex_mode()
        {
            selection_mode = SelectionMode.VERTEX;
            if (selected_shape != null) {
                selected_shape.vertex_handles_visible = true;
            }
            rebuild_cache();
            queue_draw();
        }

        private int hit_resize_handle(BBoxRect bounding_box, double canvas_x, double canvas_y)
        {
            double[] hx = { bounding_box.x, bounding_box.x + bounding_box.w,
                            bounding_box.x + bounding_box.w, bounding_box.x };
            double[] hy = { bounding_box.y, bounding_box.y,
                            bounding_box.y + bounding_box.h, bounding_box.y + bounding_box.h };
            for (int i = 0; i < 4; i++) {
                if (dist2(canvas_x, canvas_y, hx[i], hy[i]) <= TH_SIZE * TH_SIZE * 4)
                    return i;
            }
            return -1;
        }

        private void start_resize(int corner, BBoxRect bounding_box,
            double canvas_x, double canvas_y)
        {
            resize_corner          = corner;
            interaction_type = InteractionType.RESIZE;
            interaction_start_x    = canvas_x;
            interaction_start_y    = canvas_y;
            resize_original_width  = bounding_box.w;
            resize_original_height = bounding_box.h;
            switch (corner) {
            case 0:
                resize_anchor_x = bounding_box.x + bounding_box.w;
                resize_anchor_y = bounding_box.y + bounding_box.h;
                break;
            case 1:
                resize_anchor_x = bounding_box.x;
                resize_anchor_y = bounding_box.y + bounding_box.h;
                break;
            case 2:
                resize_anchor_x = bounding_box.x;
                resize_anchor_y = bounding_box.y;
                break;
            default:
                resize_anchor_x = bounding_box.x + bounding_box.w;
                resize_anchor_y = bounding_box.y;
                break;
            }
            take_transform_snapshot();
        }

        private void take_transform_snapshot()
        {
            if (selected_shape is Wall) {
                snapshot_vertices = ((Wall) selected_shape).get_snapshot();
            }
        }

        private void restore_transform_snapshot(Wall wall)
        {
            wall.restore_snapshot(snapshot_vertices);
        }

        private double dist2(double ax, double ay, double bx, double by)
        {
            double dx = ax - bx, dy = ay - by;
            return dx * dx + dy * dy;
        }

        // Keyboard handling: editing operations in SELECT mode.
        // Zoom shortcuts are handled by the win.zoom-* actions instead.
        private bool on_key_pressed(uint keyval, uint keycode, Gdk.ModifierType state)
        {
            if (keyval == Gdk.Key.Shift_L || keyval == Gdk.Key.Shift_R) {
                is_shift_pressed = true;
            }

            // Delete the whole shape in transform mode
            if (keyval == Gdk.Key.Delete && selection_mode == SelectionMode.TRANSFORM && selected_shape != null) {
                selection_mode = SelectionMode.NONE;
                interaction_type = InteractionType.NONE;
                controller.delete_shape(selected_shape);
                queue_draw();
                metrics_updated("", "", "");
                return true;
            }

            // Delete the selected vertex in vertex editing mode
            if (keyval == Gdk.Key.Delete &&
                selection_mode == SelectionMode.VERTEX && selected_shape is Wall &&
                selected_vertex_index >= 0) {
                var del_wall = (Wall) selected_shape;
                if (new DeleteVertexAction(del_wall).execute(selected_vertex_index)) {
                    selected_vertex_index = -1;
                    del_wall.selected_vertex = -1;
                    rebuild_cache();
                    queue_draw();
                    metrics_updated(del_wall.get_size_px(),
                        del_wall.get_size_m(),
                        del_wall.get_area_m2());
                }
                return true;
            }

            if (keyval == Gdk.Key.Escape) {
                if (wall_being_drawn != null) {
                    wall_being_drawn = null;
                    queue_draw();
                    metrics_updated("", "", "");
                    return true;
                }
                if (selected_shape != null) {
                    if (selection_mode == SelectionMode.VERTEX) {
                        // Back to transform mode from vertex mode
                        interaction_type = InteractionType.NONE;
                        enter_transform_mode();
                    } else {
                        // Deselect
                        do_select(null);
                        selection_mode = SelectionMode.NONE;
                        interaction_type = InteractionType.NONE;
                        rebuild_cache();
                        queue_draw();
                        metrics_updated("", "", "");
                    }
                    return true;
                }
            }

            // Arrows: move the selected vertex in editing mode
            if (selection_mode == SelectionMode.VERTEX && selected_shape is Wall && selected_vertex_index >= 0) {
                double movement_step = (state & Gdk.ModifierType.SHIFT_MASK) != 0 ? 10.0 : 1.0;
                var keyboard_wall = (Wall) selected_shape;
                double old_x = keyboard_wall.get_vertex_x(selected_vertex_index);
                double old_y = keyboard_wall.get_vertex_y(selected_vertex_index);
                bool moved = true;

                switch (keyval) {
                case Gdk.Key.Up:
                    new MoveVertexAction(keyboard_wall).execute(selected_vertex_index, old_x, old_y - movement_step);
                    break;
                case Gdk.Key.Down:
                    new MoveVertexAction(keyboard_wall).execute(selected_vertex_index, old_x, old_y + movement_step);
                    break;
                case Gdk.Key.Left:
                    new MoveVertexAction(keyboard_wall).execute(selected_vertex_index, old_x - movement_step, old_y);
                    break;
                case Gdk.Key.Right:
                    new MoveVertexAction(keyboard_wall).execute(selected_vertex_index, old_x + movement_step, old_y);
                    break;
                default:
                    moved = false;
                    break;
                }

                if (moved) {
                    // Revert when the new position collides or self-intersects
                    if (controller.collides_with_any(keyboard_wall) ||
                        keyboard_wall.has_self_intersection()) {
                        new MoveVertexAction(keyboard_wall).execute(selected_vertex_index, old_x, old_y);
                        moved = false;
                    }
                }

                if (moved) {
                    rebuild_cache();
                    queue_draw();
                    metrics_updated(keyboard_wall.get_size_px(),
                        keyboard_wall.get_size_m(),
                        keyboard_wall.get_area_m2());
                }
                return true;
            }

            if (wall_being_drawn != null) {
                wall_being_drawn.on_key_pressed(keyval);
            }
            return false;
        }

        private void on_key_released(uint keyval, uint keycode, Gdk.ModifierType state)
        {
            if (keyval == Gdk.Key.Shift_L || keyval == Gdk.Key.Shift_R) {
                is_shift_pressed = false;
            }
            if (wall_being_drawn != null) {
                wall_being_drawn.on_key_released(keyval);
            }
        }

        private bool on_scroll(double delta_x, double delta_y)
        {
            var current_event = scroll_ctrl.get_current_event();
            if (current_event == null) {
                return false;
            }
            var mods = current_event.get_modifier_state();
            if ((mods & Gdk.ModifierType.CONTROL_MASK) == 0) {
                return false;
            }
            if (delta_y < 0) {
                zoom_in();
            } else if (delta_y > 0) {
                zoom_out();
            }
            return true;
        }

        // Recomputes the DrawingArea size from the content (minimum CANVAS_MIN_WIDTH x CANVAS_MIN_HEIGHT logical px, plus padding).
        private void update_size_request()
        {
            if (controller == null) {
                return;
            }
            double required_width  = CANVAS_MIN_WIDTH;
            double required_height = CANVAS_MIN_HEIGHT;

            foreach (unowned var shape in controller.all_shapes()) {
                var bbox = shape.get_bbox();
                required_width  = double.max(required_width, bbox.x + bbox.w + CANVAS_CONTENT_PAD);
                required_height = double.max(required_height, bbox.y + bbox.h + CANVAS_CONTENT_PAD);
            }

            if (wall_being_drawn != null && wall_being_drawn.vertex_count > 0) {
                var bbox = wall_being_drawn.get_bbox();
                required_width  = double.max(required_width, bbox.x + bbox.w + CANVAS_CONTENT_PAD);
                required_height = double.max(required_height, bbox.y + bbox.h + CANVAS_CONTENT_PAD);
            }

            set_size_request(
                (int)(required_width  * zoom_level),
                (int)(required_height * zoom_level)
                );
        }

        private void draw_func(Gtk.DrawingArea area, Cairo.Context context,
            int width, int height)
        {
            if (color_theme != null) {
                color_theme.active.canvas_background.apply(context);
                context.paint();
            }

            context.scale(zoom_level, zoom_level);

            context.set_source_surface(cache_surface, 0, 0);
            context.paint();

            if (wall_renderer != null && wall_being_drawn != null) {
                wall_renderer.paint(context, wall_being_drawn);
            }

            // Transform overlay only in TRANSFORM mode
            if (selected_shape != null && selection_mode == SelectionMode.TRANSFORM) {
                draw_selection_overlay(context);
            }
        }

        private void draw_selection_overlay(Cairo.Context cr)
        {
            var bounding_box = selected_shape.get_bbox();
            if (bounding_box.w < 1.0 && bounding_box.h < 1.0) return;

            if (color_theme == null) return;
            var palette = color_theme.active;

            cr.save();
            cr.set_line_width(1.0);

            // Bbox punteado
            double[] dash = { 5.0, 3.0 };
            cr.set_dash(dash, 0.0);
            palette.bbox_outline.apply(cr);
            cr.rectangle(bounding_box.x, bounding_box.y, bounding_box.w, bounding_box.h);
            cr.stroke();
            cr.set_dash(new double[0], 0.0);

            // 4 esquinas de redimensionado
            double[] hx = { bounding_box.x, bounding_box.x + bounding_box.w,
                            bounding_box.x + bounding_box.w, bounding_box.x };
            double[] hy = { bounding_box.y, bounding_box.y,
                            bounding_box.y + bounding_box.h, bounding_box.y + bounding_box.h };
            for (int i = 0; i < 4; i++) {
                palette.bbox_handle_fill.apply(cr);
                cr.rectangle(hx[i] - TH_SIZE, hy[i] - TH_SIZE, TH_SIZE * 2, TH_SIZE * 2);
                cr.fill();
                palette.bbox_handle_stroke.apply(cr);
                cr.rectangle(hx[i] - TH_SIZE, hy[i] - TH_SIZE, TH_SIZE * 2, TH_SIZE * 2);
                cr.stroke();
            }

            // Handle de rotación
            double rotation_handle_x = bounding_box.x + bounding_box.w / 2.0;
            double rotation_handle_y = bounding_box.y - ROT_DIST;
            palette.bbox_rotation_line.apply(cr);
            cr.move_to(bounding_box.x + bounding_box.w / 2.0, bounding_box.y);
            cr.line_to(rotation_handle_x, rotation_handle_y);
            cr.stroke();
            palette.bbox_handle_fill.apply(cr);
            cr.arc(rotation_handle_x, rotation_handle_y, TH_SIZE + 1, 0, 2.0 * Math.PI);
            cr.fill();
            palette.bbox_handle_stroke.apply(cr);
            cr.arc(rotation_handle_x, rotation_handle_y, TH_SIZE + 1, 0, 2.0 * Math.PI);
            cr.stroke();

            cr.restore();
        }

        // Grows the cache when the widget outgrows it (the cache never shrinks) and redraws.
        private void on_widget_resized(int widget_width, int widget_height)
        {
            int needed_w = (int) Math.ceil(widget_width  / zoom_level) + 2;
            int needed_h = (int) Math.ceil(widget_height / zoom_level) + 2;

            if (needed_w > cache_surface.get_width() ||
                needed_h > cache_surface.get_height()) {
                // La caché nunca se encoge, solo crece
                int new_w = int.max(needed_w, cache_surface.get_width());
                int new_h = int.max(needed_h, cache_surface.get_height());
                cache_surface = new Cairo.ImageSurface(Cairo.Format.ARGB32, new_w, new_h);
                cache_cr      = new Cairo.Context(cache_surface);
                rebuild_cache();
            }
            queue_draw();
        }

        /**
         * Reconstruye la caché Cairo con el contenido actual.
         * Does not modify the size request, so ongoing drags are not interrupted.
         */
        // Rebuilds the Cairo cache with the current content.
        // Does not touch the size request, to avoid interrupting drags.
        private void rebuild_cache()
        {
            if (controller == null || wall_renderer == null) {
                return;
            }
            clear_cache_background();
            foreach (var shape in controller.all_shapes()) {
                if (shape is Wall) {
                    wall_renderer.paint(cache_cr, (Wall) shape);
                }
            }
        }

        private void clear_cache_background()
        {
            cache_cr.set_operator(Cairo.Operator.SOURCE);
            if (color_theme != null) {
                color_theme.active.canvas_background.apply(cache_cr);
            }
            cache_cr.paint();
            cache_cr.set_operator(Cairo.Operator.OVER);
        }
    }
}
