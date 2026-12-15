using Planly.Domain;

namespace PlanlyTests {

    private WallSegment[] connect_wall (WallGraph graph, Planly.Domain.Node first, Planly.Domain.Node second,
        double thickness = WallGraph.DEFAULT_THICKNESS,
        double height = WallGraph.DEFAULT_HEIGHT)
    {
        string? error;
        var walls = graph.add_wall (first, second, thickness, height, out error);
        GLib.assert_true (error == null);
        return walls;
    }

    public void add_wall_graph_tests ()
    {
        GLib.Test.add_func ("/domain/graph_add_node", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (1.0, 2.0);
            var second = graph.add_node (-1.0, 0.5);

            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.node_count);
            GLib.assert_true (first.id != second.id);
            GLib.assert_true (first.id > 0);
            GLib.assert_true (second.id > 0);
        });

        GLib.Test.add_func ("/domain/graph_node_at", () => {
            var graph = new WallGraph ();
            var node = graph.add_node (1.0, 2.0);
            graph.add_node (5.0, 5.0);

            GLib.assert_true (graph.node_at (1.02, 2.01, 0.05) == node);
            GLib.assert_true (graph.node_at (1.2, 2.0, 0.05) == null);
            GLib.assert_true (graph.node_at (5.0, 5.0, 0.0) != null);
        });

        GLib.Test.add_func ("/domain/graph_wall_at_includes_thickness", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            var created = connect_wall (graph, first, second, 0.2);

            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, created.length);
            GLib.assert_true (graph.wall_at (1.0, 0.09, 0.01) == created[0]);
            GLib.assert_true (graph.wall_at (1.0, 0.3, 0.01) == null);
            GLib.assert_true (graph.wall_at (2.5, 0.0, 0.01) == null);
        });

        GLib.Test.add_func ("/domain/graph_connect", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            var created = connect_wall (graph, first, second, 0.3, 3.0);

            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, created.length);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_true (doubles_close (2.0, created[0].length));
            GLib.assert_true (doubles_close (0.3, created[0].thickness));
            GLib.assert_true (doubles_close (3.0, created[0].height));
            GLib.assert_true (created[0].id > 0);
        });

        GLib.Test.add_func ("/domain/graph_connect_rejects_invalid", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            string? error;

            graph.add_wall (first, first, 0.12, 2.5, out error);
            GLib.assert_true (error != null);

            graph.add_wall (first, second, 0.001, 2.5, out error);
            GLib.assert_true (error != null);

            graph.add_wall (first, second, 0.12, 0.01, out error);
            GLib.assert_true (error != null);

            graph.add_wall (new Planly.Domain.Node (4.0, 4.0), second, 0.12, 2.5, out error);
            GLib.assert_true (error != null);

            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.wall_count);
        });

        GLib.Test.add_func ("/domain/graph_connect_rejects_duplicate", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            connect_wall (graph, first, second);

            string? error;
            var created = graph.add_wall (second, first, 0.12, 2.5, out error);
            GLib.assert_true (error != null);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, created.length);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.wall_count);
        });

        GLib.Test.add_func ("/domain/graph_acquire_existing_node", () => {
            var graph = new WallGraph ();
            var node = graph.add_node (1.0, 1.0);
            var acquired = graph.acquire_node (1.01, 1.0, 0.05);

            GLib.assert_true (acquired == node);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.node_count);
        });

        GLib.Test.add_func ("/domain/graph_acquire_empty_space", () => {
            var graph = new WallGraph ();
            var node = graph.acquire_node (3.0, 4.0, 0.05);

            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.node_count);
            GLib.assert_true (doubles_close (3.0, node.x));
            GLib.assert_true (doubles_close (4.0, node.y));
        });

        GLib.Test.add_func ("/domain/graph_acquire_splits_wall", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            var created = connect_wall (graph, first, second, 0.3, 3.0);
            var original = created[0];

            var split = graph.acquire_node (1.0, 0.02, 0.05);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, graph.node_count);
            GLib.assert_true (doubles_close (1.0, split.x));
            GLib.assert_true (doubles_close (0.0, split.y));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.degree (split));

            // The first half keeps the original wall object and id, so the
            // selection and the thickness survive the split.
            GLib.assert_true (original.start == first);
            GLib.assert_true (original.end == split);
            GLib.assert_true (doubles_close (0.3, original.thickness));
            GLib.assert_true (doubles_close (3.0, original.height));

            var halves = graph.walls_at (split);
            double total = 0.0;
            foreach (var half in halves) {
                total += half.length;
            }
            GLib.assert_true (doubles_close (2.0, total));
        });

        GLib.Test.add_func ("/domain/graph_acquire_near_end_reuses_node", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            connect_wall (graph, first, second);

            var acquired = graph.acquire_node (0.01, 0.0, 0.05);
            GLib.assert_true (acquired == first);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.wall_count);
        });

        GLib.Test.add_func ("/domain/graph_split_wall", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            var wall = connect_wall (graph, first, second)[0];

            var middle = graph.split_wall (wall, 0.25);
            GLib.assert_true (middle != null);
            GLib.assert_true (doubles_close (0.5, middle.x));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.wall_count);

            // Splitting at an end returns that end instead of a sliver.
            var end = graph.split_wall (wall, 0.0);
            GLib.assert_true (end == first);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.wall_count);
        });

        GLib.Test.add_func ("/domain/graph_t_junction", () => {
            var graph = new WallGraph ();
            var left = graph.add_node (0.0, 0.0);
            var right = graph.add_node (2.0, 0.0);
            connect_wall (graph, left, right);

            var middle = graph.acquire_node (1.0, 0.0, 0.05);
            var branch_end = graph.add_node (1.0, 1.0);
            connect_wall (graph, middle, branch_end);

            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, graph.degree (middle));
        });

        GLib.Test.add_func ("/domain/graph_crossing_splits_both", () => {
            var graph = new WallGraph ();
            var left = graph.add_node (0.0, 0.0);
            var right = graph.add_node (2.0, 0.0);
            connect_wall (graph, left, right);

            var bottom = graph.add_node (1.0, -1.0);
            var top = graph.add_node (1.0, 1.0);
            var created = connect_wall (graph, bottom, top);

            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, created.length);
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (5, GLib.CompareOperator.EQ, graph.node_count);

            var crossing = graph.node_at (1.0, 0.0, 0.001);
            GLib.assert_true (crossing != null);
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, graph.degree (crossing));

            double total = 0.0;
            foreach (var wall in graph.walls ()) {
                total += wall.length;
            }
            GLib.assert_true (doubles_close (4.0, total));
        });

        GLib.Test.add_func ("/domain/graph_connect_endpoint_on_wall_splits_it", () => {
            var graph = new WallGraph ();
            var left = graph.add_node (0.0, 0.0);
            var right = graph.add_node (2.0, 0.0);
            connect_wall (graph, left, right);

            // A node created directly on top of an existing wall must still
            // make the graph planar when a wall is connected to it.
            var middle = graph.add_node (1.0, 0.0);
            var branch_end = graph.add_node (1.0, 1.0);
            connect_wall (graph, middle, branch_end);

            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, graph.degree (middle));
        });

        GLib.Test.add_func ("/domain/graph_crossing_at_endpoint", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var corner = graph.add_node (2.0, 0.0);
            var third = graph.add_node (2.0, 2.0);
            connect_wall (graph, first, corner);
            connect_wall (graph, corner, third);

            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.degree (corner));
        });

        GLib.Test.add_func ("/domain/graph_remove_wall", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            var wall = connect_wall (graph, first, second)[0];

            GLib.assert_true (graph.remove_wall (wall));
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.node_count);
            GLib.assert_true (!graph.remove_wall (wall));
        });

        GLib.Test.add_func ("/domain/graph_remove_wall_keeps_shared_node", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (1.0, 0.0);
            var third = graph.add_node (1.0, 1.0);
            connect_wall (graph, first, second);
            var second_wall = connect_wall (graph, second, third)[0];

            graph.remove_wall (second_wall);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.node_count);
        });

        GLib.Test.add_func ("/domain/graph_remove_node", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (1.0, 0.0);
            var third = graph.add_node (1.0, 1.0);
            connect_wall (graph, first, second);
            connect_wall (graph, second, third);

            GLib.assert_true (graph.remove_node (second));
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.node_count);
        });

        GLib.Test.add_func ("/domain/graph_move_node_moves_shared_walls", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var corner = graph.add_node (1.0, 0.0);
            var third = graph.add_node (1.0, 1.0);
            var horizontal = connect_wall (graph, first, corner)[0];
            var vertical = connect_wall (graph, corner, third)[0];

            corner.move_to (2.0, 0.0);
            GLib.assert_true (doubles_close (2.0, horizontal.length));
            GLib.assert_true (doubles_close (Math.sqrt (2.0), vertical.length));
        });

        GLib.Test.add_func ("/domain/graph_weld_merges_nodes", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (1.0, 0.0);
            var third = graph.add_node (1.05, 0.0);
            var fourth = graph.add_node (2.0, 0.0);
            connect_wall (graph, first, second);
            connect_wall (graph, third, fourth);

            graph.weld (0.1);
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, graph.node_count);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.wall_count);
        });

        GLib.Test.add_func ("/domain/graph_weld_removes_duplicates", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (1.0, 0.0);
            var duplicate = graph.add_node (1.0, 0.01);
            connect_wall (graph, first, second);
            connect_wall (graph, first, duplicate);

            graph.weld (0.05);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.node_count);
        });

        GLib.Test.add_func ("/domain/graph_bounds", () => {
            var graph = new WallGraph ();
            graph.add_node (0.0, 1.0);
            graph.add_node (2.0, -1.0);
            graph.add_node (1.0, 3.0);

            double minimum_x;
            double minimum_y;
            double maximum_x;
            double maximum_y;
            graph.bounds (out minimum_x, out minimum_y, out maximum_x, out maximum_y);
            GLib.assert_true (doubles_close (0.0, minimum_x));
            GLib.assert_true (doubles_close (-1.0, minimum_y));
            GLib.assert_true (doubles_close (2.0, maximum_x));
            GLib.assert_true (doubles_close (3.0, maximum_y));
        });

        GLib.Test.add_func ("/domain/graph_clear", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (1.0, 0.0);
            connect_wall (graph, first, second);

            graph.clear ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.wall_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.node_count);
        });
    }
}
