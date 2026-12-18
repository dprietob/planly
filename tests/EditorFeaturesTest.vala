using Planly.Editor;
using Planly.Domain;

namespace PlanlyTests {

    private WallSegment feature_draw_wall (EditorController controller,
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

    public void add_editor_feature_tests ()
    {
        GLib.Test.add_func ("/editor/place_door_and_window", () => {
            var controller = new EditorController ();
            var wall = feature_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);

            controller.tool = EditorTool.DOOR;
            GLib.assert_true (controller.place_at (2.0, 0.0));
            var door = controller.selected_opening;
            GLib.assert_true (door != null);
            GLib.assert_true (door.is_door);
            GLib.assert_true (door.wall == wall);
            GLib.assert_true (doubles_close (2.0, door.offset));
            GLib.assert_true (doubles_close (0.9, door.width));
            GLib.assert_true (doubles_close (2.1, door.height));
            GLib.assert_true (doubles_close (0.0, door.sill));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
            GLib.assert_true (controller.selection_summary ().contains ("Door"));
            GLib.assert_true (controller.selected_wall == null);

            controller.undo ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
            GLib.assert_true (controller.selected_opening == null);
            GLib.assert_true (controller.selected_wall != null);

            controller.redo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
            GLib.assert_true (controller.selected_opening != null);
            GLib.assert_true (controller.selected_opening.is_door);
            GLib.assert_true (doubles_close (2.0,
                controller.selected_opening.offset));

            controller.tool = EditorTool.WINDOW;
            GLib.assert_true (controller.place_at (3.9, 0.0));
            var window = controller.selected_opening;
            GLib.assert_true (window != null);
            GLib.assert_false (window.is_door);
            // Clamped to keep the whole opening inside the wall.
            GLib.assert_true (doubles_close (3.4, window.offset));
            GLib.assert_true (doubles_close (1.2, window.width));
            GLib.assert_true (doubles_close (1.2, window.height));
            GLib.assert_true (doubles_close (0.9, window.sill));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);

            controller.undo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
            controller.undo ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
        });

        GLib.Test.add_func ("/editor/place_opening_errors", () => {
            var controller = new EditorController ();
            string last_error = "";
            controller.error_reported.connect ((message) => {
                last_error = message;
            });

            var wall = feature_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.tool = EditorTool.DOOR;

            last_error = "";
            GLib.assert_false (controller.place_at (10.0, 10.0));
            GLib.assert_true (last_error.length > 0);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);

            controller.select_wall (wall);
            GLib.assert_true (controller.set_wall_height (wall, 1.5));
            controller.tool = EditorTool.WINDOW;
            last_error = "";
            GLib.assert_false (controller.place_at (2.0, 0.0));
            GLib.assert_true (last_error.length > 0);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);

            controller.select_wall (wall);
            GLib.assert_true (controller.set_wall_length (wall, 0.5));
            controller.tool = EditorTool.DOOR;
            last_error = "";
            GLib.assert_false (controller.place_at (0.25, 0.0));
            GLib.assert_true (last_error.length > 0);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
        });

        GLib.Test.add_func ("/editor/place_column_and_undo", () => {
            var controller = new EditorController ();
            controller.set_default_height (2.8);
            controller.tool = EditorTool.COLUMN;
            GLib.assert_true (controller.place_at (1.234, 2.345));

            var column = controller.selected_column;
            GLib.assert_true (column != null);
            GLib.assert_true (controller.selected_wall == null);
            GLib.assert_true (doubles_close (1.23, column.x));
            GLib.assert_true (doubles_close (2.35, column.y));
            GLib.assert_true (doubles_close (Column.DEFAULT_WIDTH, column.width));
            GLib.assert_true (doubles_close (Column.DEFAULT_DEPTH, column.depth));
            GLib.assert_true (doubles_close (2.8, column.height));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.column_count);
            GLib.assert_true (controller.selection_summary ().contains ("Column"));

            uint column_id = column.id;
            controller.undo ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.column_count);
            GLib.assert_true (controller.selected_column == null);

            controller.redo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.column_count);
            GLib.assert_true (controller.selected_column != null);
            GLib.assert_cmpuint (column_id, GLib.CompareOperator.EQ,
                controller.selected_column.id);
            GLib.assert_true (doubles_close (1.23, controller.selected_column.x));
        });

        GLib.Test.add_func ("/editor/selection_picking_includes_openings_and_columns", () => {
            var controller = new EditorController ();
            var wall = feature_draw_wall (controller, 0.0, 0.0, 6.0, 0.0);
            controller.add_opening_at (OpeningKind.DOOR, 2.0, 0.0);
            var door = controller.selected_opening;
            var column = controller.add_column_at (4.0, 0.0);
            GLib.assert_true (door != null && column != null);

            controller.tool = EditorTool.SELECT;
            GLib.assert_true (controller.select_at (2.0, 0.0));
            GLib.assert_true (controller.selected_opening == door);
            GLib.assert_true (controller.selected_column == null);

            GLib.assert_true (controller.select_at (4.0, 0.0));
            GLib.assert_true (controller.selected_column == column);
            GLib.assert_true (controller.selected_opening == null);

            GLib.assert_true (controller.select_at (5.5, 0.0));
            GLib.assert_true (controller.selected_wall == wall);
            GLib.assert_true (controller.selected_column == null);

            GLib.assert_false (controller.select_at (20.0, 20.0));
            GLib.assert_true (controller.selected_wall == null);
            GLib.assert_true (controller.selected_opening == null);
            GLib.assert_true (controller.selected_column == null);
        });

        GLib.Test.add_func ("/editor/opening_inspector_edits_undo", () => {
            var controller = new EditorController ();
            string last_error = "";
            controller.error_reported.connect ((message) => {
                last_error = message;
            });
            feature_draw_wall (controller, 0.0, 0.0, 6.0, 0.0);
            controller.add_opening_at (OpeningKind.DOOR, 1.0, 0.0);
            var door = controller.selected_opening;
            GLib.assert_true (door != null);

            GLib.assert_true (controller.set_opening_offset (door, 2.0));
            GLib.assert_true (doubles_close (2.0, door.offset));
            GLib.assert_true (controller.set_opening_width (door, 1.2));
            GLib.assert_true (doubles_close (1.2, door.width));
            GLib.assert_true (controller.set_opening_height (door, 2.2));
            GLib.assert_true (doubles_close (2.2, door.height));
            // Doors always reach the floor.
            GLib.assert_false (controller.set_opening_sill (door, 0.5));
            GLib.assert_true (doubles_close (0.0, door.sill));

            controller.undo ();
            door = controller.selected_opening;
            GLib.assert_true (door != null && door.is_door);
            GLib.assert_true (doubles_close (2.1, door.height));
            controller.undo ();
            door = controller.selected_opening;
            GLib.assert_true (door != null && door.is_door);
            GLib.assert_true (doubles_close (0.9, door.width));
            controller.undo ();
            door = controller.selected_opening;
            GLib.assert_true (door != null && door.is_door);
            GLib.assert_true (doubles_close (1.0, door.offset));
            controller.redo ();
            door = controller.selected_opening;
            GLib.assert_true (door != null && door.is_door);
            GLib.assert_true (doubles_close (2.0, door.offset));

            GLib.assert_true (controller.set_opening_width (door, 1.2));
            last_error = "";
            GLib.assert_false (controller.set_opening_width (door, 10.0));
            GLib.assert_true (last_error.length > 0);
            GLib.assert_true (doubles_close (1.2, door.width));
            controller.undo ();
            door = controller.selected_opening;
            GLib.assert_true (door != null);
            GLib.assert_true (doubles_close (0.9, door.width));
            GLib.assert_true (doubles_close (2.0, door.offset));

            controller.add_opening_at (OpeningKind.WINDOW, 4.5, 0.0);
            var window = controller.selected_opening;
            GLib.assert_true (window != null && !window.is_door);
            GLib.assert_true (controller.set_opening_sill (window, 0.6));
            GLib.assert_true (doubles_close (0.6, window.sill));
            GLib.assert_true (controller.set_opening_height (window, 1.5));
            GLib.assert_true (doubles_close (1.5, window.height));
            controller.undo ();
            window = controller.selected_opening;
            GLib.assert_true (window != null && !window.is_door);
            GLib.assert_true (doubles_close (1.2, window.height));
            controller.undo ();
            window = controller.selected_opening;
            GLib.assert_true (window != null && !window.is_door);
            GLib.assert_true (doubles_close (0.9, window.sill));
        });

        GLib.Test.add_func ("/editor/opening_drag_edit_with_undo", () => {
            var controller = new EditorController ();
            feature_draw_wall (controller, 0.0, 0.0, 6.0, 0.0);
            controller.add_opening_at (OpeningKind.DOOR, 1.0, 0.0);
            var door = controller.selected_opening;
            controller.add_opening_at (OpeningKind.WINDOW, 4.5, 0.0);
            var window = controller.selected_opening;
            GLib.assert_true (door != null && window != null);

            controller.select_opening (door);
            controller.begin_edit ();
            GLib.assert_true (controller.move_opening (door, 2.0));
            GLib.assert_true (doubles_close (2.0, door.offset));
            GLib.assert_false (controller.move_opening (door, 4.5));
            GLib.assert_true (doubles_close (2.0, door.offset));
            controller.finish_edit ();

            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
            GLib.assert_true (controller.selected_opening != null);
            GLib.assert_true (controller.selected_opening.is_door);

            controller.undo ();
            var openings = controller.plan.walls.openings ();
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, openings.length);
            var restored_door = openings[0].is_door ? openings[0] : openings[1];
            GLib.assert_true (doubles_close (1.0, restored_door.offset));
        });

        GLib.Test.add_func ("/editor/wall_resize_respects_openings", () => {
            var controller = new EditorController ();
            string last_error = "";
            controller.error_reported.connect ((message) => {
                last_error = message;
            });
            var wall = feature_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.add_opening_at (OpeningKind.DOOR, 3.0, 0.0);
            var door = controller.selected_opening;
            GLib.assert_true (door != null);
            GLib.assert_true (doubles_close (3.45, door.end_offset));

            controller.select_wall (wall);
            last_error = "";
            GLib.assert_false (controller.set_wall_length (wall, 3.0));
            GLib.assert_true (last_error.length > 0);
            GLib.assert_true (doubles_close (4.0, wall.length));

            GLib.assert_true (controller.set_wall_length (wall, 3.6));
            GLib.assert_true (doubles_close (3.6, wall.length));
            controller.undo ();
            wall = controller.selected_wall;
            GLib.assert_true (wall != null);
            GLib.assert_true (doubles_close (4.0, wall.length));

            last_error = "";
            GLib.assert_false (controller.set_wall_height (wall, 2.0));
            GLib.assert_true (last_error.length > 0);
            GLib.assert_true (doubles_close (2.5, wall.height));

            GLib.assert_true (controller.set_wall_height (wall, 2.2));
            GLib.assert_true (doubles_close (2.2, wall.height));
        });

        GLib.Test.add_func ("/editor/column_inspector_edits_undo", () => {
            var controller = new EditorController ();
            var column = controller.add_column_at (1.0, 1.0);
            GLib.assert_true (column != null);

            controller.begin_edit ();
            GLib.assert_true (controller.move_column (column, 2.0, 3.0));
            controller.finish_edit ();
            GLib.assert_true (doubles_close (2.0, column.x));
            GLib.assert_true (doubles_close (3.0, column.y));
            controller.undo ();
            var restored = controller.plan.columns ()[0];
            GLib.assert_true (doubles_close (1.0, restored.x));
            GLib.assert_true (doubles_close (1.0, restored.y));
            GLib.assert_true (controller.selected_column != null);

            controller.redo ();
            var redone = controller.plan.columns ()[0];
            GLib.assert_true (doubles_close (2.0, redone.x));
            GLib.assert_true (doubles_close (3.0, redone.y));

            GLib.assert_true (controller.set_column_x (redone, 4.0));
            GLib.assert_true (doubles_close (4.0, redone.x));
            GLib.assert_true (controller.set_column_y (redone, 5.0));
            GLib.assert_true (doubles_close (5.0, redone.y));
            GLib.assert_true (controller.set_column_width (redone, 0.6));
            GLib.assert_true (controller.set_column_depth (redone, 0.5));
            GLib.assert_true (controller.set_column_height (redone, 2.8));
            GLib.assert_true (doubles_close (0.6, redone.width));
            GLib.assert_true (doubles_close (0.5, redone.depth));
            GLib.assert_true (doubles_close (2.8, redone.height));

            controller.undo ();
            redone = controller.plan.columns ()[0];
            GLib.assert_true (doubles_close (2.5, redone.height));
            controller.undo ();
            redone = controller.plan.columns ()[0];
            GLib.assert_true (doubles_close (0.3, redone.depth));
            controller.undo ();
            redone = controller.plan.columns ()[0];
            GLib.assert_true (doubles_close (0.3, redone.width));
            controller.undo ();
            redone = controller.plan.columns ()[0];
            GLib.assert_true (doubles_close (4.0, redone.x));
            GLib.assert_true (doubles_close (3.0, redone.y));

            GLib.assert_true (controller.set_column_width (redone, 0.0));
            GLib.assert_true (doubles_close (Column.MINIMUM_SIZE, redone.width));
        });

        GLib.Test.add_func ("/editor/delete_opening_column_and_undo", () => {
            var controller = new EditorController ();
            feature_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.add_opening_at (OpeningKind.DOOR, 2.0, 0.0);
            var door = controller.selected_opening;
            GLib.assert_true (door != null);
            uint door_id = door.id;

            GLib.assert_true (controller.delete_selection ());
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.walls.wall_count);
            GLib.assert_true (controller.selected_opening == null);

            controller.undo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
            GLib.assert_true (controller.selected_opening != null);
            GLib.assert_cmpuint (door_id, GLib.CompareOperator.EQ,
                controller.selected_opening.id);
            controller.redo ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);

            var column = controller.add_column_at (1.0, 1.0);
            uint column_id = column.id;
            GLib.assert_true (controller.delete_selection ());
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.column_count);
            controller.undo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.column_count);
            GLib.assert_true (controller.selected_column != null);
            GLib.assert_cmpuint (column_id, GLib.CompareOperator.EQ,
                controller.selected_column.id);

            // Deleting a wall drops its openings and undo brings both back.
            var second = new EditorController ();
            var wall = feature_draw_wall (second, 0.0, 0.0, 4.0, 0.0);
            second.add_opening_at (OpeningKind.WINDOW, 2.0, 0.0);
            second.select_wall (wall);
            GLib.assert_true (second.delete_selection ());
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                second.plan.walls.wall_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                second.plan.walls.opening_count);
            second.undo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                second.plan.walls.wall_count);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                second.plan.walls.opening_count);
        });

        GLib.Test.add_func ("/editor/branch_split_keeps_opening_and_undo", () => {
            var controller = new EditorController ();
            feature_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.add_opening_at (OpeningKind.DOOR, 1.0, 0.0);
            var door = controller.selected_opening;
            GLib.assert_true (door != null);

            controller.tool = EditorTool.WALL;
            controller.start_wall (3.0, 0.0);
            controller.update_draft (3.0, 2.0, false);
            GLib.assert_true (controller.commit_draft () != null);
            controller.end_wall_chain ();

            GLib.assert_cmpint (3, GLib.CompareOperator.EQ,
                controller.plan.walls.wall_count);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);

            controller.undo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.walls.wall_count);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.walls.opening_count);
            var restored = controller.plan.walls.openings ()[0];
            GLib.assert_true (doubles_close (1.0, restored.offset));
            GLib.assert_true (controller.selected_opening != null);
        });

        GLib.Test.add_func ("/editor/status_summaries_for_openings_and_columns", () => {
            var controller = new EditorController ();
            feature_draw_wall (controller, 0.0, 0.0, 6.0, 0.0);
            controller.add_opening_at (OpeningKind.DOOR, 2.0, 0.0);
            GLib.assert_true (controller.selection_summary ().contains ("Door"));
            GLib.assert_true (controller.selection_summary ().contains ("0.9 m"));
            GLib.assert_true (controller.selection_summary ().contains ("2.1 m"));

            controller.add_opening_at (OpeningKind.WINDOW, 4.0, 0.0);
            GLib.assert_true (controller.selection_summary ().contains ("Window"));
            GLib.assert_true (controller.selection_summary ().contains ("1.2 m"));

            controller.add_column_at (5.0, 1.0);
            GLib.assert_true (controller.selection_summary ().contains ("Column"));
            GLib.assert_true (controller.selection_summary ().contains ("0.3 m"));
        });

        GLib.Test.add_func ("/editor/zoom_fit_includes_columns", () => {
            var controller = new EditorController ();
            controller.set_viewport_size (800, 600);
            feature_draw_wall (controller, 0.0, 0.0, 2.0, 0.0);
            controller.add_column_at (20.0, 10.0);
            controller.zoom_to_fit ();
            double center_x = controller.camera.to_world_x (400.0);
            double center_y = controller.camera.to_world_y (300.0);
            GLib.assert_true (center_x > 9.0 && center_x < 11.0);
            GLib.assert_true (center_y > 4.0 && center_y < 6.0);
        });
    }
}
