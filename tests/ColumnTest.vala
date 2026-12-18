using Planly.Domain;

namespace PlanlyTests {

    public void add_column_tests ()
    {
        GLib.Test.add_func ("/domain/column_geometry_math", () => {
            var column = new Column.with_dimensions (1.0, 2.0, 0.4, 0.3, 2.5);
            GLib.assert_true (doubles_close (0.8, column.minimum_x));
            GLib.assert_true (doubles_close (1.2, column.maximum_x));
            GLib.assert_true (doubles_close (1.85, column.minimum_y));
            GLib.assert_true (doubles_close (2.15, column.maximum_y));

            var outline = column.outline ();
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, outline.length);
            GLib.assert_true (doubles_close (0.8, outline[0].x));
            GLib.assert_true (doubles_close (0.8, outline[3].x));
            GLib.assert_true (column.contains (1.0, 2.0, 0.0));
            GLib.assert_true (column.contains (1.25, 2.15, 0.1));
            GLib.assert_false (column.contains (1.5, 2.0, 0.0));

            var default_column = new Column (5.0, 6.0);
            GLib.assert_true (doubles_close (5.0, default_column.x));
            GLib.assert_true (doubles_close (6.0, default_column.y));
            GLib.assert_true (doubles_close (Column.DEFAULT_WIDTH,
                default_column.width));
            GLib.assert_true (doubles_close (Column.DEFAULT_DEPTH,
                default_column.depth));
        });

        GLib.Test.add_func ("/domain/floor_plan_columns_crud", () => {
            var plan = new FloorPlan ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, plan.column_count);

            var first = plan.add_column (1.0, 2.0, 0.3, 0.4, 2.5);
            GLib.assert_cmpuint (1, GLib.CompareOperator.EQ, first.id);
            GLib.assert_true (doubles_close (0.3, first.width));
            var second = plan.add_column (1.0, 2.0, 0.5, 0.5, 3.0);
            GLib.assert_cmpuint (2, GLib.CompareOperator.EQ, second.id);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, plan.column_count);

            // Topmost column wins where footprints overlap.
            GLib.assert_true (plan.column_at (1.0, 2.0, 0.0) == second);
            GLib.assert_true (plan.column_at (1.0, 2.0, 0.0) != first);
            GLib.assert_true (plan.column_at (5.0, 5.0, 0.01) == null);

            GLib.assert_true (plan.remove_column (second));
            GLib.assert_false (plan.remove_column (second));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, plan.column_count);
            GLib.assert_true (plan.column_at (1.0, 2.0, 0.0) == first);
        });

        GLib.Test.add_func ("/domain/floor_plan_column_limits", () => {
            var plan = new FloorPlan ();
            var tiny = plan.add_column (0.0, 0.0, 0.001, 100.0, 0.01);
            GLib.assert_true (doubles_close (Column.MINIMUM_SIZE, tiny.width));
            GLib.assert_true (doubles_close (Column.MAXIMUM_SIZE, tiny.depth));
            GLib.assert_true (doubles_close (Column.MINIMUM_HEIGHT, tiny.height));
        });

        GLib.Test.add_func ("/domain/floor_plan_column_edits", () => {
            var plan = new FloorPlan ();
            var column = plan.add_column (1.0, 2.0, 0.3, 0.3, 2.5);

            GLib.assert_true (plan.move_column (column, 3.0, 4.0));
            GLib.assert_true (doubles_close (3.0, column.x));
            GLib.assert_true (doubles_close (4.0, column.y));
            GLib.assert_false (plan.move_column (column, 3.0, 4.0));

            GLib.assert_true (plan.resize_column (column, 0.6, 0.7, 2.8));
            GLib.assert_true (doubles_close (0.6, column.width));
            GLib.assert_true (doubles_close (0.7, column.depth));
            GLib.assert_true (doubles_close (2.8, column.height));
            GLib.assert_false (plan.resize_column (column, 0.6, 0.7, 2.8));

            GLib.assert_true (plan.resize_column (column, 0.0, 0.0, 0.0));
            GLib.assert_true (doubles_close (Column.MINIMUM_SIZE, column.width));
            GLib.assert_true (doubles_close (Column.MINIMUM_HEIGHT, column.height));

            var foreign = new Column (0.0, 0.0);
            GLib.assert_false (plan.move_column (foreign, 1.0, 1.0));
            GLib.assert_false (plan.resize_column (foreign, 1.0, 1.0, 1.0));
        });

        GLib.Test.add_func ("/domain/floor_plan_bounds_include_columns", () => {
            var plan = new FloorPlan ();
            double minimum_x;
            double minimum_y;
            double maximum_x;
            double maximum_y;
            plan.bounds (out minimum_x, out minimum_y, out maximum_x, out maximum_y);
            GLib.assert_true (doubles_close (0.0, minimum_x));
            GLib.assert_true (doubles_close (0.0, maximum_x));

            plan.add_column (-1.0, 2.0, 0.4, 0.6, 2.5);
            plan.bounds (out minimum_x, out minimum_y, out maximum_x, out maximum_y);
            GLib.assert_true (doubles_close (-1.2, minimum_x));
            GLib.assert_true (doubles_close (1.7, minimum_y));
            GLib.assert_true (doubles_close (-0.8, maximum_x));
            GLib.assert_true (doubles_close (2.3, maximum_y));

            var start = plan.walls.add_node (0.0, 0.0);
            var end = plan.walls.add_node (4.0, 0.0);
            string? error = null;
            plan.walls.add_wall (start, end, 0.2, 2.5, out error);
            plan.add_column (10.0, 10.0, 0.4, 0.4, 2.5);
            plan.bounds (out minimum_x, out minimum_y, out maximum_x, out maximum_y);
            GLib.assert_true (doubles_close (-1.2, minimum_x));
            GLib.assert_true (doubles_close (0.0, minimum_y));
            GLib.assert_true (doubles_close (10.2, maximum_x));
            GLib.assert_true (doubles_close (10.2, maximum_y));
        });

        GLib.Test.add_func ("/domain/floor_plan_state_round_trip_columns", () => {
            var plan = new FloorPlan ();
            var start = plan.walls.add_node (0.0, 0.0);
            var end = plan.walls.add_node (4.0, 0.0);
            string? error = null;
            var created = plan.walls.add_wall (start, end, 0.2, 2.5, out error);
            plan.walls.add_opening (created[0], OpeningKind.DOOR, 2.0, 0.9, 2.1,
                0.0, out error);
            var column = plan.add_column (1.5, 2.5, 0.4, 0.35, 2.8);

            var state = plan.capture_state ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, state.columns.length);
            GLib.assert_true (state.equals (plan.capture_state ()));

            var restored_plan = new FloorPlan ();
            restored_plan.restore_state (state);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, restored_plan.column_count);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                restored_plan.walls.wall_count);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                restored_plan.walls.opening_count);

            var restored = restored_plan.columns ()[0];
            GLib.assert_cmpuint (column.id, GLib.CompareOperator.EQ, restored.id);
            GLib.assert_true (doubles_close (1.5, restored.x));
            GLib.assert_true (doubles_close (2.5, restored.y));
            GLib.assert_true (doubles_close (0.4, restored.width));
            GLib.assert_true (doubles_close (0.35, restored.depth));
            GLib.assert_true (doubles_close (2.8, restored.height));

            var next = restored_plan.add_column (0.0, 0.0, 0.3, 0.3, 2.5);
            GLib.assert_cmpuint (state.next_column_id, GLib.CompareOperator.EQ,
                next.id);
        });
    }
}
