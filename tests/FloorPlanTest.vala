using Planly.Domain;

namespace PlanlyTests {

    public void add_floor_plan_tests ()
    {
        GLib.Test.add_func ("/domain/floor_plan_defaults", () => {
            var plan = new FloorPlan ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, plan.walls.node_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, plan.walls.wall_count);
            GLib.assert_true (doubles_close (FloorPlan.DEFAULT_PIXELS_PER_METER,
                plan.pixels_per_meter));
            GLib.assert_true (doubles_close (0.0, plan.orientation_degrees));
            GLib.assert_true (plan.title == "");
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, plan.rooms ().length);
        });

        GLib.Test.add_func ("/domain/floor_plan_clamps_pixels_per_meter", () => {
            var plan = new FloorPlan ();
            plan.pixels_per_meter = 1.0;
            GLib.assert_true (doubles_close (FloorPlan.MINIMUM_PIXELS_PER_METER,
                plan.pixels_per_meter));
            plan.pixels_per_meter = 5000.0;
            GLib.assert_true (doubles_close (FloorPlan.MAXIMUM_PIXELS_PER_METER,
                plan.pixels_per_meter));
            plan.pixels_per_meter = 150.0;
            GLib.assert_true (doubles_close (150.0, plan.pixels_per_meter));
        });

        GLib.Test.add_func ("/domain/floor_plan_orientation_wraps", () => {
            var plan = new FloorPlan ();
            plan.orientation_degrees = 370.0;
            GLib.assert_true (doubles_close (10.0, plan.orientation_degrees));
            plan.orientation_degrees = -90.0;
            GLib.assert_true (doubles_close (270.0, plan.orientation_degrees));
            plan.orientation_degrees = 720.0;
            GLib.assert_true (doubles_close (0.0, plan.orientation_degrees));
        });

        GLib.Test.add_func ("/domain/floor_plan_derives_rooms", () => {
            var plan = new FloorPlan ();
            add_square (plan.walls, 0.0, 0.0, 3.0);

            var rooms = plan.rooms ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (9.0, rooms[0].area));
            GLib.assert_true (doubles_close (9.0, plan.total_room_area ()));
        });
    }
}
