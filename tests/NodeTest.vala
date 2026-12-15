using Planly.Domain;

namespace PlanlyTests {

    // Shared comparison used by every domain test: geometry is stored in
    // meters as doubles, so exact equality is never assumed.
    bool doubles_close (double first, double second, double epsilon = 1e-6)
    {
        return Math.fabs (first - second) < epsilon;
    }

    public void add_node_tests ()
    {
        GLib.Test.add_func ("/domain/node_distance", () => {
            var first = new Planly.Domain.Node (0.0, 0.0);
            var second = new Planly.Domain.Node (3.0, 4.0);
            GLib.assert_true (doubles_close (5.0, first.distance_to (second)));
            GLib.assert_true (doubles_close (5.0, second.distance_to (first)));
        });

        GLib.Test.add_func ("/domain/node_near", () => {
            var node = new Planly.Domain.Node (2.0, -1.0);
            GLib.assert_true (node.is_near (2.05, -1.0, 0.1));
            GLib.assert_true (!node.is_near (2.2, -1.0, 0.1));
        });

        GLib.Test.add_func ("/domain/node_move", () => {
            var node = new Planly.Domain.Node (2.0, -1.0);
            node.move_to (-3.5, 0.25);
            GLib.assert_true (doubles_close (-3.5, node.x));
            GLib.assert_true (doubles_close (0.25, node.y));
        });
    }
}
