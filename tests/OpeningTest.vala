using Planly.Domain;

namespace PlanlyTests {

    private WallSegment make_opening_wall (WallGraph graph, double length = 4.0,
        double thickness = 0.2, double height = 2.5)
    {
        var start = graph.add_node (0.0, 0.0);
        var end = graph.add_node (length, 0.0);
        string? error = null;
        var created = graph.add_wall (start, end, thickness, height, out error);
        GLib.assert_true (error == null);
        GLib.assert_true (created.length == 1);
        return created[0];
    }

    public void add_opening_tests ()
    {
        GLib.Test.add_func ("/domain/opening_defaults", () => {
            GLib.assert_true (doubles_close (0.9,
                Opening.default_width (OpeningKind.DOOR)));
            GLib.assert_true (doubles_close (1.2,
                Opening.default_width (OpeningKind.WINDOW)));
            GLib.assert_true (doubles_close (2.1,
                Opening.default_height (OpeningKind.DOOR)));
            GLib.assert_true (doubles_close (1.2,
                Opening.default_height (OpeningKind.WINDOW)));
            GLib.assert_true (doubles_close (0.0,
                Opening.default_sill (OpeningKind.DOOR)));
            GLib.assert_true (doubles_close (0.9,
                Opening.default_sill (OpeningKind.WINDOW)));

            var graph = new WallGraph ();
            var wall = make_opening_wall (graph);
            var door = new Opening (OpeningKind.DOOR, wall);
            GLib.assert_true (door.is_door);
            GLib.assert_true (door.kind == OpeningKind.DOOR);
            var window = new Opening (OpeningKind.WINDOW, wall);
            GLib.assert_false (window.is_door);
        });

        GLib.Test.add_func ("/domain/opening_geometry_math", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 4.0, 0.2, 2.5);
            string? error = null;
            var door = graph.add_opening (wall, OpeningKind.DOOR, 2.0, 0.9, 2.1,
                0.0, out error);
            GLib.assert_true (door != null);
            GLib.assert_true (error == null);
            GLib.assert_true (doubles_close (1.55, door.start_offset));
            GLib.assert_true (doubles_close (2.45, door.end_offset));
            GLib.assert_true (doubles_close (2.1, door.top));

            var center = door.center ();
            GLib.assert_true (doubles_close (2.0, center.x));
            GLib.assert_true (doubles_close (0.0, center.y));

            var gap = door.gap_outline (0.05);
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, gap.length);
            GLib.assert_true (doubles_close (1.55, gap[0].x, 1e-6));
            GLib.assert_true (doubles_close (0.15, gap[0].y, 1e-6));
            GLib.assert_true (doubles_close (2.45, gap[1].x, 1e-6));
            GLib.assert_true (doubles_close (-0.15, gap[3].y, 1e-6));

            GLib.assert_true (door.contains (2.0, 0.05, 0.001));
            GLib.assert_false (door.contains (2.0, 0.2, 0.001));
            GLib.assert_false (door.contains (1.3, 0.0, 0.001));
            GLib.assert_true (door.contains (1.45, 0.0, 0.15));
        });

        GLib.Test.add_func ("/domain/graph_opening_crud_and_sort", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 5.0, 0.2, 2.6);
            string? error = null;

            var window = graph.add_opening (wall, OpeningKind.WINDOW, 3.5, 1.2, 1.2,
                0.9, out error);
            GLib.assert_true (window != null);
            GLib.assert_true (error == null);
            var door = graph.add_opening (wall, OpeningKind.DOOR, 1.0, 0.9, 2.1,
                0.5, out error);
            GLib.assert_true (door != null);
            // Doors reach the floor, so the sill is forced to zero.
            GLib.assert_true (doubles_close (0.0, door.sill));
            GLib.assert_cmpuint (1, GLib.CompareOperator.EQ, window.id);
            GLib.assert_cmpuint (2, GLib.CompareOperator.EQ, door.id);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.opening_count);

            var ordered = graph.openings_on (wall);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, ordered.length);
            GLib.assert_true (ordered[0] == door);
            GLib.assert_true (ordered[1] == window);

            var all = graph.openings ();
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, all.length);
        });

        GLib.Test.add_func ("/domain/graph_rejects_invalid_openings", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 4.0, 0.2, 2.5);
            string? error = null;

            var detached_start = graph.add_node (10.0, 0.0);
            var detached_end = graph.add_node (11.0, 0.0);
            var detached = new WallSegment (detached_start, detached_end);
            GLib.assert_true (graph.add_opening (detached, OpeningKind.DOOR, 0.5,
                0.9, 2.1, 0.0, out error) == null);
            GLib.assert_true (error != null);

            error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.DOOR, 1.0, 0.05,
                2.1, 0.0, out error) == null);
            GLib.assert_true (error != null);

            error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.WINDOW, 1.0, 1.0,
                0.05, 0.9, out error) == null);
            GLib.assert_true (error != null);

            error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.WINDOW, 1.0, 1.0,
                1.0, -0.1, out error) == null);
            GLib.assert_true (error != null);

            error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.DOOR, 0.1, 0.9,
                2.1, 0.0, out error) == null);
            GLib.assert_true (error != null);

            error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.WINDOW, 1.0, 1.0,
                2.0, 1.0, out error) == null);
            GLib.assert_true (error != null);

            error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.DOOR,
                double.NAN, 0.9, 2.1, 0.0, out error) == null);
            GLib.assert_true (error != null);

            var door = graph.add_opening (wall, OpeningKind.DOOR, 1.0, 0.9, 2.1,
                0.0, out error);
            GLib.assert_true (door != null);
            error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.WINDOW, 1.4,
                1.0, 1.0, 0.9, out error) == null);
            GLib.assert_true (error != null);

            // Touching edges do not overlap.
            error = null;
            var adjacent = graph.add_opening (wall, OpeningKind.WINDOW, 1.95, 1.0,
                1.0, 0.9, out error);
            GLib.assert_true (adjacent != null);
            GLib.assert_true (error == null);
        });

        GLib.Test.add_func ("/domain/opening_move_and_resize", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 4.0, 0.2, 2.5);
            string? error = null;
            var door = graph.add_opening (wall, OpeningKind.DOOR, 1.0, 0.9, 2.1,
                0.0, out error);
            var window = graph.add_opening (wall, OpeningKind.WINDOW, 3.2, 1.0, 1.0,
                0.9, out error);
            GLib.assert_true (door != null && window != null);

            GLib.assert_true (graph.move_opening (door, 2.0, out error));
            GLib.assert_true (doubles_close (2.0, door.offset));

            GLib.assert_false (graph.move_opening (door, 3.0, out error));
            GLib.assert_true (error != null);
            GLib.assert_true (doubles_close (2.0, door.offset));

            error = null;
            GLib.assert_false (graph.move_opening (door, 4.0, out error));
            GLib.assert_true (error != null);

            GLib.assert_true (graph.resize_opening (window, 1.2, 1.4, 0.8, out error));
            GLib.assert_true (doubles_close (1.2, window.width));
            GLib.assert_true (doubles_close (1.4, window.height));
            GLib.assert_true (doubles_close (0.8, window.sill));
            GLib.assert_true (doubles_close (3.2, window.offset));

            GLib.assert_false (graph.resize_opening (window, 5.0, 1.0, 0.9,
                out error));
            GLib.assert_true (error != null);
            GLib.assert_true (doubles_close (1.2, window.width));

            // A door ignores a requested sill.
            GLib.assert_true (graph.resize_opening (door, 0.8, 2.0, 0.4, out error));
            GLib.assert_true (doubles_close (0.0, door.sill));

            var foreign_graph = new WallGraph ();
            GLib.assert_false (graph.move_opening (
                new Opening (OpeningKind.DOOR, wall), 1.0, out error));
            GLib.assert_true (error != null);
        });

        GLib.Test.add_func ("/domain/opening_at_picks_nearest_center", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 6.0, 0.2, 2.5);
            string? error = null;
            var door = graph.add_opening (wall, OpeningKind.DOOR, 1.0, 0.8, 2.1,
                0.0, out error);
            var window = graph.add_opening (wall, OpeningKind.WINDOW, 4.0, 1.2, 1.2,
                0.9, out error);
            GLib.assert_true (door != null && window != null);

            GLib.assert_true (graph.opening_at (4.0, 0.0, 0.01) == window);
            GLib.assert_true (graph.opening_at (1.0, 0.08, 0.02) == door);
            GLib.assert_true (graph.opening_at (2.5, 0.0, 0.01) == null);
        });

        GLib.Test.add_func ("/domain/split_wall_migrates_openings", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 4.0, 0.2, 2.5);
            string? error = null;
            var door = graph.add_opening (wall, OpeningKind.DOOR, 0.8, 0.8, 2.1,
                0.0, out error);
            var window = graph.add_opening (wall, OpeningKind.WINDOW, 3.0, 1.0, 1.1,
                1.0, out error);
            GLib.assert_true (door != null && window != null);

            var split_node = graph.split_wall (wall, 0.5);
            GLib.assert_true (split_node != null);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.opening_count);

            var walls = graph.walls ();
            var first = walls[0];
            var tail = walls[1];
            GLib.assert_true (doubles_close (2.0, first.length));
            GLib.assert_true (doubles_close (2.0, tail.length));
            GLib.assert_true (door.wall == first);
            GLib.assert_true (doubles_close (0.8, door.offset));
            GLib.assert_true (window.wall == tail);
            GLib.assert_true (doubles_close (1.0, window.offset));
        });

        GLib.Test.add_func ("/domain/split_drops_opening_too_wide", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 2.0, 0.2, 2.5);
            string? error = null;
            var window = graph.add_opening (wall, OpeningKind.WINDOW, 1.0, 1.6, 1.0,
                0.9, out error);
            GLib.assert_true (window != null);

            var split_node = graph.split_wall (wall, 0.5);
            GLib.assert_true (split_node != null);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.opening_count);
        });

        GLib.Test.add_func ("/domain/removing_walls_and_nodes_drops_openings", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 4.0, 0.2, 2.5);
            string? error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.DOOR, 2.0, 0.9,
                2.1, 0.0, out error) != null);
            GLib.assert_true (graph.remove_wall (wall));
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.opening_count);

            var second_graph = new WallGraph ();
            var second_wall = make_opening_wall (second_graph, 4.0, 0.2, 2.5);
            GLib.assert_true (second_graph.add_opening (second_wall, OpeningKind.WINDOW,
                2.0, 1.0, 1.0, 0.9, out error) != null);
            GLib.assert_true (second_graph.remove_node (second_wall.start));
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, second_graph.wall_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                second_graph.opening_count);
        });

        GLib.Test.add_func ("/domain/normalize_fits_openings_to_shortened_wall", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 2.0, 0.2, 2.5);
            string? error = null;
            var window = graph.add_opening (wall, OpeningKind.WINDOW, 1.0, 0.8, 1.0,
                0.9, out error);
            GLib.assert_true (window != null);

            wall.end.move_to (1.2, 0.0);
            graph.normalize (0.01);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.opening_count);
            GLib.assert_true (doubles_close (0.8, window.offset));

            wall.end.move_to (0.6, 0.0);
            graph.normalize (0.01);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.opening_count);
        });

        GLib.Test.add_func ("/domain/split_drops_opening_crossing_split_line", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 4.0, 0.2, 2.5);
            string? error = null;
            var first = graph.add_opening (wall, OpeningKind.WINDOW, 1.0, 0.8, 1.0,
                0.9, out error);
            var second = graph.add_opening (wall, OpeningKind.WINDOW, 1.85, 0.9, 1.0,
                0.9, out error);
            GLib.assert_true (first != null && second != null);

            var split_node = graph.split_wall (wall, 0.5);
            GLib.assert_true (split_node != null);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.opening_count);
            var kept = graph.openings ()[0];
            GLib.assert_cmpuint (first.id, GLib.CompareOperator.EQ, kept.id);
            GLib.assert_true (kept.wall == graph.walls ()[0]);
        });

        GLib.Test.add_func ("/domain/wall_shortening_keeps_openings_non_overlapping", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 4.0, 0.2, 2.5);
            string? error = null;
            var first = graph.add_opening (wall, OpeningKind.WINDOW, 3.2, 0.4, 1.0,
                0.9, out error);
            var second = graph.add_opening (wall, OpeningKind.WINDOW, 3.7, 0.4, 1.0,
                0.9, out error);
            GLib.assert_true (first != null && second != null);

            wall.end.move_to (2.6, 0.0);
            graph.normalize (0.01);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.opening_count);
            var kept = graph.openings ()[0];
            GLib.assert_cmpuint (first.id, GLib.CompareOperator.EQ, kept.id);
            GLib.assert_true (doubles_close (2.4, kept.offset));
            GLib.assert_true (kept.end_offset <= 2.6 + 1e-6);
        });

        GLib.Test.add_func ("/domain/state_round_trip_openings", () => {
            var graph = new WallGraph ();
            var wall = make_opening_wall (graph, 4.0, 0.2, 2.5);
            string? error = null;
            var door = graph.add_opening (wall, OpeningKind.DOOR, 1.0, 0.9, 2.1,
                0.0, out error);
            var window = graph.add_opening (wall, OpeningKind.WINDOW, 3.0, 1.2, 1.2,
                0.9, out error);
            GLib.assert_true (door != null && window != null);

            var state = graph.capture_state ();
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, state.openings.length);
            GLib.assert_true (state.equals (graph.capture_state ()));

            graph.clear ();
            graph.restore_state (state);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.opening_count);
            var restored = graph.openings ();
            GLib.assert_cmpuint (door.id, GLib.CompareOperator.EQ, restored[0].id);
            GLib.assert_cmpuint (window.id, GLib.CompareOperator.EQ, restored[1].id);
            GLib.assert_true (restored[0].is_door);
            GLib.assert_true (restored[0].wall == graph.walls ()[0]);
            GLib.assert_true (doubles_close (3.0, restored[1].offset));
            GLib.assert_true (doubles_close (0.9, restored[1].sill));

            var next = graph.add_opening (graph.walls ()[0], OpeningKind.DOOR, 2.0,
                0.4, 2.0, 0.0, out error);
            GLib.assert_true (next != null);
            GLib.assert_cmpuint (state.next_opening_id, GLib.CompareOperator.EQ,
                next.id);
        });
    }
}
