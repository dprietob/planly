using Planly.Domain;

namespace PlanlyTests {

    private void add_state_square (WallGraph graph)
    {
        var first = graph.add_node (0.0, 0.0);
        var second = graph.add_node (4.0, 0.0);
        var third = graph.add_node (4.0, 3.0);
        var fourth = graph.add_node (0.0, 3.0);
        graph.add_wall (first, second, 0.12, 2.5, null);
        graph.add_wall (second, third, 0.20, 2.8, null);
        graph.add_wall (third, fourth, 0.12, 2.5, null);
        graph.add_wall (fourth, first, 0.30, 3.0, null);
    }

    public void add_plan_state_tests ()
    {
        GLib.Test.add_func ("/domain/state_round_trip", () => {
            var graph = new WallGraph ();
            add_state_square (graph);

            var state = graph.capture_state ();
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, state.nodes.length);
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, state.walls.length);

            graph.clear ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.node_count);
            graph.restore_state (state);

            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, graph.node_count);
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_true (doubles_close (12.0, graph.total_room_area ()));
            GLib.assert_true (state.equals (graph.capture_state ()));
        });

        GLib.Test.add_func ("/domain/state_keeps_ids_and_dimensions", () => {
            var graph = new WallGraph ();
            add_state_square (graph);
            var before = graph.walls ();
            var state = graph.capture_state ();

            graph.clear ();
            graph.restore_state (state);
            var after = graph.walls ();

            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, after.length);
            for (int index = 0; index < before.length; index++) {
                GLib.assert_cmpuint (before[index].id, GLib.CompareOperator.EQ, after[index].id);
                GLib.assert_true (doubles_close (before[index].thickness,
                    after[index].thickness));
                GLib.assert_true (doubles_close (before[index].height, after[index].height));
            }
        });

        GLib.Test.add_func ("/domain/state_restores_next_ids", () => {
            var graph = new WallGraph ();
            add_state_square (graph);
            var state = graph.capture_state ();

            graph.restore_state (state);
            var added = graph.add_node (10.0, 10.0);
            GLib.assert_cmpuint (state.next_node_id, GLib.CompareOperator.EQ, added.id);
        });

        GLib.Test.add_func ("/domain/state_ignores_dangling_walls", () => {
            var graph = new WallGraph ();
            add_state_square (graph);
            var state = graph.capture_state ();

            // A wall whose end node is missing must not resurrect a half wall.
            WallState[] walls = new WallState[state.walls.length + 1];
            for (int index = 0; index < state.walls.length; index++) {
                walls[index] = state.walls[index];
            }
            walls[state.walls.length] = { 999, state.nodes[0].id, 12345, 0.12, 2.5 };
            NodeState[] nodes = state.nodes;
            var mutated = new PlanState (nodes, walls, state.openings, state.columns,
                state.furniture);

            graph.restore_state (mutated);
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, graph.wall_count);
        });

        GLib.Test.add_func ("/domain/state_equality_detects_changes", () => {
            var graph = new WallGraph ();
            add_state_square (graph);
            var first = graph.capture_state ();
            var second = graph.capture_state ();
            GLib.assert_true (first.equals (second));

            graph.walls ()[0].thickness = 0.4;
            GLib.assert_false (first.equals (graph.capture_state ()));
        });

        GLib.Test.add_func ("/domain/state_equality_detects_opening_and_column_changes", () => {
            var plan = new FloorPlan ();
            var start = plan.walls.add_node (0.0, 0.0);
            var end = plan.walls.add_node (4.0, 0.0);
            string? error = null;
            var wall = plan.walls.add_wall (start, end, 0.2, 2.5, out error)[0];
            var opening = plan.walls.add_opening (wall, OpeningKind.DOOR, 2.0, 0.9,
                2.1, 0.0, out error);
            var column = plan.add_column (1.0, 1.0, 0.3, 0.3, 2.5);
            var first = plan.capture_state ();
            GLib.assert_true (first.equals (plan.capture_state ()));

            GLib.assert_true (plan.walls.move_opening (opening, 2.5, out error));
            GLib.assert_false (first.equals (plan.capture_state ()));
            GLib.assert_true (plan.walls.move_opening (opening, 2.0, out error));
            GLib.assert_true (first.equals (plan.capture_state ()));

            GLib.assert_true (plan.resize_column (column, 0.4, 0.4, 2.5));
            GLib.assert_false (first.equals (plan.capture_state ()));
            GLib.assert_true (plan.resize_column (column, 0.3, 0.3, 2.5));
            GLib.assert_true (first.equals (plan.capture_state ()));

            GLib.assert_true (plan.move_column (column, 2.0, 2.0));
            GLib.assert_false (first.equals (plan.capture_state ()));
        });
        GLib.Test.add_func ("/domain/state_round_trip_furniture", () => {
            var plan = new FloorPlan ();
            var item = plan.add_furniture_with_dimensions (
                FurnitureKind.POLYGON, 1.25, 2.5, 1.4, 0.8);
            plan.rotate_furniture (item, 30.0);
            plan.set_furniture_price (item, 125.5);
            uint item_id = item.id;

            var state = plan.capture_state ();
            GLib.assert_true (state.equals (plan.capture_state ()));
            GLib.assert_cmpuint (2, GLib.CompareOperator.EQ,
                state.next_furniture_id);

            // Destroying the current item must not affect the snapshot.
            plan.remove_furniture (item);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, plan.furniture_count);
            GLib.assert_false (state.equals (plan.capture_state ()));

            plan.restore_state (state);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, plan.furniture_count);
            var restored = plan.furniture ()[0];
            GLib.assert_cmpuint (item_id, GLib.CompareOperator.EQ, restored.id);
            GLib.assert_true (restored.kind == FurnitureKind.POLYGON);
            GLib.assert_true (doubles_close (1.4, restored.width));
            GLib.assert_true (doubles_close (0.8, restored.depth));
            GLib.assert_true (doubles_close (30.0, restored.rotation_degrees));
            GLib.assert_true (doubles_close (125.5, restored.price));
            GLib.assert_true (state.equals (plan.capture_state ()));

            var next = plan.add_furniture (FurnitureKind.RECTANGLE, 0.0, 0.0);
            GLib.assert_cmpuint (2, GLib.CompareOperator.EQ, next.id);
        });

        GLib.Test.add_func ("/domain/state_equality_detects_furniture_changes", () => {
            var plan = new FloorPlan ();
            var item = plan.add_furniture (FurnitureKind.RECTANGLE, 1.0, 1.0);
            var first = plan.capture_state ();
            GLib.assert_true (plan.set_furniture_price (item, 10.0));
            GLib.assert_false (first.equals (plan.capture_state ()));
            GLib.assert_true (plan.set_furniture_price (item, 0.0));
            GLib.assert_true (first.equals (plan.capture_state ()));
            GLib.assert_true (plan.rotate_furniture (item, 90.0));
            GLib.assert_false (first.equals (plan.capture_state ()));
        });
    }
}
