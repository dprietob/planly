using Planly.Domain;

namespace PlanlyTests {

    public void add_cost_estimator_tests ()
    {
        GLib.Test.add_func ("/domain/cost_empty_plan", () => {
            var plan = new FloorPlan ();
            var estimate = CostEstimator.estimate (plan);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                estimate.furniture_count);
            GLib.assert_true (doubles_close (0.0, estimate.total));
            GLib.assert_true (doubles_close (0.0, estimate.floor_area));
            GLib.assert_true (doubles_close (0.0, estimate.wall_area));
        });

        GLib.Test.add_func ("/domain/cost_estimate_items_and_areas", () => {
            var plan = new FloorPlan ();
            var first = plan.walls.add_node (0.0, 0.0);
            var second = plan.walls.add_node (4.0, 0.0);
            var third = plan.walls.add_node (4.0, 3.0);
            var fourth = plan.walls.add_node (0.0, 3.0);
            string? error = null;
            var bottom = plan.walls.add_wall (first, second, 0.12, 2.5,
                out error)[0];
            plan.walls.add_wall (second, third, 0.12, 2.5, out error);
            plan.walls.add_wall (third, fourth, 0.12, 2.5, out error);
            plan.walls.add_wall (fourth, first, 0.12, 2.5, out error);
            GLib.assert_true (plan.walls.add_opening (bottom, OpeningKind.DOOR,
                2.0, 0.9, 2.1, 0.0, out error) != null);

            var first_item = plan.add_furniture (FurnitureKind.RECTANGLE, 1.0, 1.0);
            plan.set_furniture_price (first_item, 100.0);
            var second_item = plan.add_furniture (FurnitureKind.PAINTING, 2.0, 0.0);
            plan.set_furniture_price (second_item, 50.0);

            plan.floor_price_per_square_meter = 20.0;
            plan.wall_price_per_square_meter = 10.0;

            var estimate = CostEstimator.estimate (plan);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                estimate.furniture_count);
            GLib.assert_true (doubles_close (150.0, estimate.furniture_total));
            GLib.assert_true (doubles_close (12.0, estimate.floor_area));
            GLib.assert_true (doubles_close (240.0, estimate.floor_total));

            // Both wall faces: 2 * 14 m * 2.5 m = 70 m², minus the door
            // opening on both faces: 2 * 0.9 * 2.1 = 3.78 m².
            GLib.assert_true (doubles_close (66.22, estimate.wall_area));
            GLib.assert_true (doubles_close (662.2, estimate.wall_total));
            GLib.assert_true (doubles_close (1052.2, estimate.total));
        });
    }
}
