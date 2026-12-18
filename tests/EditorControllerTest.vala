using Planly.Editor;
using Planly.Domain;

namespace PlanlyTests {

    private WallSegment? draw_wall (EditorController controller,
        double start_x, double start_y, double end_x, double end_y)
    {
        controller.tool = EditorTool.WALL;
        if (controller.draft == null) {
            controller.start_wall (start_x, start_y);
        }
        controller.update_draft (end_x, end_y, false);
        var wall = controller.commit_draft ();
        controller.end_wall_chain ();
        return wall;
    }

    private void draw_rectangle (EditorController controller, double x, double y,
        double width, double height)
    {
        draw_wall (controller, x, y, x + width, y);
        draw_wall (controller, x + width, y, x + width, y + height);
        draw_wall (controller, x + width, y + height, x, y + height);
        draw_wall (controller, x, y + height, x, y);
    }

    public void add_editor_controller_tests ()
    {
        GLib.Test.add_func ("/editor/defaults", () => {
            var controller = new EditorController ();
            GLib.assert_true (controller.tool == EditorTool.SELECT);
            GLib.assert_true (controller.selected_wall == null);
            GLib.assert_true (controller.selected_node == null);
            GLib.assert_true (controller.draft == null);
            GLib.assert_false (controller.can_undo);
            GLib.assert_false (controller.can_redo);
            GLib.assert_true (controller.plan.walls.wall_count == 0);
            GLib.assert_true (controller.units.system == UnitSystem.METRIC);
        });

        GLib.Test.add_func ("/editor/draw_single_wall", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 4.0, 0.0);

            GLib.assert_true (wall != null);
            GLib.assert_true (controller.plan.walls.wall_count == 1);
            GLib.assert_true (doubles_close (4.0, wall.length));
            GLib.assert_true (doubles_close (controller.plan.default_thickness,
                wall.thickness));
            GLib.assert_true (doubles_close (controller.plan.default_height,
                wall.height));
            GLib.assert_true (controller.can_undo);
            GLib.assert_false (controller.can_redo);
            GLib.assert_true (controller.selected_wall == wall);
            GLib.assert_true (controller.draft == null);
        });

        GLib.Test.add_func ("/editor/chain_builds_room", () => {
            var controller = new EditorController ();
            controller.tool = EditorTool.WALL;
            controller.start_wall (0.0, 0.0);
            controller.update_draft (4.0, 0.0, false);
            controller.commit_draft ();
            controller.update_draft (4.0, 3.0, false);
            controller.commit_draft ();
            controller.update_draft (0.0, 3.0, false);
            controller.commit_draft ();
            controller.update_draft (0.0, 0.0, false);
            var closing = controller.commit_draft ();
            controller.end_wall_chain ();

            GLib.assert_true (closing != null);
            GLib.assert_true (controller.plan.walls.wall_count == 4);
            var rooms = controller.plan.rooms ();
            GLib.assert_true (rooms.length == 1);
            GLib.assert_true (doubles_close (12.0, rooms[0].area));
            GLib.assert_true (doubles_close (12.0, controller.plan.total_room_area ()));
        });

        GLib.Test.add_func ("/editor/snap_to_node", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 1.0, 0.0);

            var snap = controller.snap (1.004, 0.003);
            GLib.assert_true (snap.kind == SnapKind.NODE);
            GLib.assert_true (snap.node != null);
            GLib.assert_true (snap.node == wall.end);
            GLib.assert_true (doubles_close (1.0, snap.x));
            GLib.assert_true (doubles_close (0.0, snap.y));
        });

        GLib.Test.add_func ("/editor/snap_to_wall", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 2.0, 0.0);

            var snap = controller.snap (0.5, 0.04);
            GLib.assert_true (snap.kind == SnapKind.WALL);
            GLib.assert_true (snap.wall == wall);
            GLib.assert_true (doubles_close (0.5, snap.x));
            GLib.assert_true (doubles_close (0.0, snap.y));
        });

        GLib.Test.add_func ("/editor/snap_to_grid", () => {
            var controller = new EditorController ();
            var snap = controller.snap (0.1234, 0.5678);
            GLib.assert_true (snap.kind == SnapKind.GRID);
            GLib.assert_true (doubles_close (0.12, snap.x));
            GLib.assert_true (doubles_close (0.57, snap.y));
        });

        GLib.Test.add_func ("/editor/snap_angle_constraint", () => {
            var controller = new EditorController ();
            var snap = controller.snap (1.0, 0.12, true, 0.0, 0.0);
            GLib.assert_true (snap.kind == SnapKind.ANGLE);
            GLib.assert_true (doubles_close (0.0, snap.y));
            GLib.assert_true (snap.x > 0.99);
        });

        GLib.Test.add_func ("/editor/drag_node_with_undo", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 2.0, 0.0);

            controller.select_node (wall.start);
            controller.begin_edit ();
            controller.move_node (wall.start, 0.5, 0.5);
            controller.finish_edit ();

            GLib.assert_true (doubles_close (0.5, wall.start.x));
            GLib.assert_true (doubles_close (0.5, wall.start.y));

            controller.undo ();
            var restored = controller.plan.walls.walls ();
            GLib.assert_true (restored.length == 1);
            GLib.assert_true (doubles_close (0.0, restored[0].start.x));
            GLib.assert_true (doubles_close (0.0, restored[0].start.y));
        });

        GLib.Test.add_func ("/editor/translate_wall_with_undo", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 2.0, 0.0);
            controller.select_wall (wall);

            controller.begin_edit ();
            controller.translate_wall (wall, 1.0, 1.0);
            controller.finish_edit ();

            GLib.assert_true (doubles_close (1.0, wall.start.x));
            GLib.assert_true (doubles_close (3.0, wall.end.x));
            GLib.assert_true (doubles_close (1.0, wall.start.y));

            controller.undo ();
            var restored = controller.plan.walls.walls ()[0];
            GLib.assert_true (doubles_close (0.0, restored.start.x));
            GLib.assert_true (doubles_close (0.0, restored.start.y));
            GLib.assert_true (doubles_close (2.0, restored.end.x));
        });

        GLib.Test.add_func ("/editor/edit_wall_properties", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 2.0, 0.0);
            controller.select_wall (wall);

            GLib.assert_true (controller.set_wall_length (wall, 5.0));
            GLib.assert_true (doubles_close (5.0, wall.length));

            GLib.assert_true (controller.set_wall_angle (wall, 90.0));
            GLib.assert_true (doubles_close (0.0, wall.end.x, 0.0001));
            GLib.assert_true (doubles_close (5.0, wall.end.y, 0.0001));

            GLib.assert_true (controller.set_wall_thickness (wall, 0.30));
            GLib.assert_true (doubles_close (0.30, wall.thickness));
            GLib.assert_true (controller.set_wall_height (wall, 3.0));
            GLib.assert_true (doubles_close (3.0, wall.height));

            controller.undo ();
            GLib.assert_true (doubles_close (2.5, controller.plan.walls.walls ()[0].height));
            controller.undo ();
            GLib.assert_true (doubles_close (Planly.Domain.WallSegment.DEFAULT_THICKNESS,
                controller.plan.walls.walls ()[0].thickness));
        });

        GLib.Test.add_func ("/editor/wall_property_limits", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 2.0, 0.0);
            controller.select_wall (wall);

            controller.set_wall_thickness (wall, 0.0);
            GLib.assert_true (doubles_close (Planly.Domain.WallGraph.MINIMUM_THICKNESS,
                wall.thickness));
            controller.set_wall_height (wall, 0.0);
            GLib.assert_true (doubles_close (Planly.Domain.WallGraph.MINIMUM_HEIGHT,
                wall.height));
            GLib.assert_false (controller.set_wall_length (wall, 0.0));
        });

        GLib.Test.add_func ("/editor/delete_and_undo", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 2.0, 0.0);
            uint wall_id = wall.id;
            controller.select_wall (wall);

            GLib.assert_true (controller.delete_selection ());
            GLib.assert_true (controller.plan.walls.wall_count == 0);
            GLib.assert_true (controller.selected_wall == null);

            controller.undo ();
            GLib.assert_true (controller.plan.walls.wall_count == 1);
            GLib.assert_true (controller.selected_wall != null);
            GLib.assert_true (controller.selected_wall.id == wall_id);

            controller.redo ();
            GLib.assert_true (controller.plan.walls.wall_count == 0);
        });

        GLib.Test.add_func ("/editor/delete_node_removes_walls", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 2.0, 0.0);
            controller.select_node (wall.start);
            GLib.assert_true (controller.delete_selection ());
            GLib.assert_true (controller.plan.walls.wall_count == 0);
            GLib.assert_true (controller.plan.walls.node_count == 0);
        });

        GLib.Test.add_func ("/editor/vertex_adhesion_splits_wall", () => {
            var controller = new EditorController ();
            draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            var branch = draw_wall (controller, 2.0, 0.0, 2.0, 3.0);

            GLib.assert_true (branch != null);
            GLib.assert_true (controller.plan.walls.wall_count == 3);
            var junction = controller.plan.walls.node_at (2.0, 0.0, 0.001);
            GLib.assert_true (junction != null);
            GLib.assert_true (controller.plan.walls.degree (junction) == 3);

            controller.undo ();
            GLib.assert_true (controller.plan.walls.wall_count == 1);
            GLib.assert_true (controller.plan.walls.node_count == 2);
        });

        GLib.Test.add_func ("/editor/defaults_apply_to_new_walls", () => {
            var controller = new EditorController ();
            controller.set_default_thickness (0.24);
            controller.set_default_height (3.10);
            var wall = draw_wall (controller, 0.0, 0.0, 1.0, 0.0);
            GLib.assert_true (doubles_close (0.24, wall.thickness));
            GLib.assert_true (doubles_close (3.10, wall.height));
        });

        GLib.Test.add_func ("/editor/selection_picking", () => {
            var controller = new EditorController ();
            var wall = draw_wall (controller, 0.0, 0.0, 4.0, 0.0);

            GLib.assert_true (controller.select_at (0.0, 0.0));
            GLib.assert_true (controller.selected_node == wall.start);
            GLib.assert_true (controller.selected_wall == null);

            GLib.assert_true (controller.select_at (2.0, 0.0));
            GLib.assert_true (controller.selected_wall == wall);
            GLib.assert_true (controller.selected_node == null);

            GLib.assert_false (controller.select_at (10.0, 10.0));
            GLib.assert_true (controller.selected_wall == null);
        });

        GLib.Test.add_func ("/editor/camera_actions", () => {
            var controller = new EditorController ();
            controller.set_viewport_size (800, 600);

            double initial = controller.camera.zoom;
            controller.zoom_in ();
            GLib.assert_true (controller.camera.zoom > initial);
            controller.zoom_out ();
            GLib.assert_true (doubles_close (initial, controller.camera.zoom));

            controller.set_pixels_per_meter (200.0);
            GLib.assert_true (doubles_close (200.0, controller.camera.pixels_per_meter));

            draw_rectangle (controller, 0.0, 0.0, 5.0, 4.0);
            controller.zoom_to_fit ();
            GLib.assert_true (controller.camera.zoom > 0.0);
            GLib.assert_true (doubles_close (2.5, controller.camera.to_world_x (400.0),
                0.01));
        });

        GLib.Test.add_func ("/editor/status_summaries", () => {
            var controller = new EditorController ();
            GLib.assert_true (controller.selection_summary () == "No walls yet");

            draw_rectangle (controller, 0.0, 0.0, 3.0, 2.0);
            controller.clear_selection ();
            GLib.assert_true (controller.selection_summary ().contains ("4 walls"));
            GLib.assert_true (controller.plan_summary ().contains ("1 room"));
            GLib.assert_true (controller.plan_summary ().contains ("6 m²"));

            controller.select_wall (controller.plan.walls.walls ()[0]);
            GLib.assert_true (controller.selection_summary ().contains ("3 m"));
        });

        GLib.Test.add_func ("/editor/unit_system_switch", () => {
            var controller = new EditorController ();
            draw_wall (controller, 0.0, 0.0, 3.0, 0.0);
            controller.select_wall (controller.plan.walls.walls ()[0]);
            GLib.assert_true (controller.selection_summary ().contains ("3 m"));

            controller.set_unit_system (UnitSystem.IMPERIAL);
            GLib.assert_true (controller.selection_summary ().contains ("9' 10.1\""));
        });

        GLib.Test.add_func ("/editor/undo_history_is_limited", () => {
            var controller = new EditorController ();
            for (int index = 0; index < EditorController.HISTORY_LIMIT + 20; index++) {
                draw_wall (controller, 0.0, index * 1.0, 1.0, index * 1.0);
            }
            // The oldest steps are dropped, but undo keeps working.
            int undone = 0;
            while (controller.can_undo && undone < EditorController.HISTORY_LIMIT + 5) {
                controller.undo ();
                undone++;
            }
            GLib.assert_true (undone <= EditorController.HISTORY_LIMIT);
            GLib.assert_false (controller.can_undo);
        });
    }
}
