using Planly.Domain;
using Planly.Rendering3D;

namespace PlanlyTests {

    private FloorPlan solar_plan_with_window ()
    {
        var plan = new FloorPlan ();
        var graph = plan.walls;
        var n0 = graph.add_node (0.0, 0.0);
        var n1 = graph.add_node (4.0, 0.0);
        var n2 = graph.add_node (4.0, 3.0);
        var n3 = graph.add_node (0.0, 3.0);
        string? error = null;
        var bottom = graph.add_wall (n0, n1, 0.2, 2.5, out error);
        GLib.assert_true (error == null);
        graph.add_wall (n1, n2, 0.2, 2.5, out error);
        GLib.assert_true (error == null);
        graph.add_wall (n2, n3, 0.2, 2.5, out error);
        GLib.assert_true (error == null);
        graph.add_wall (n3, n0, 0.2, 2.5, out error);
        GLib.assert_true (error == null);
        graph.add_opening (bottom[0], OpeningKind.WINDOW, 2.0, 1.2, 1.2,
            0.9, out error);
        GLib.assert_true (error == null);
        return plan;
    }

    private int count_scene_parts (SceneModel model, ScenePartKind kind)
    {
        int count = 0;
        foreach (var part in model.parts ()) {
            if (part.kind == kind) {
                count++;
            }
        }
        return count;
    }

    public void add_solar_lighting_tests ()
    {
        GLib.Test.add_func ("/solar/noon_and_night", () => {
            var noon = SolarLighting.compute (12.0, 0.0);
            GLib.assert_false (noon.is_night);
            GLib.assert_true (noon.direction.y > 0.85f);
            GLib.assert_true (noon.intensity > 0.85f);
            GLib.assert_true (doubles_close (1.0, noon.daylight, 0.01));
            GLib.assert_true (doubles_close (180.0, noon.azimuth_degrees, 0.01));
            GLib.assert_true (doubles_close (
                SolarLighting.MAX_ALTITUDE_DEGREES, noon.elevation_degrees,
                0.01));
            GLib.assert_true (Math.fabsf (noon.direction.x) < 1e-4f);
            GLib.assert_true (noon.direction.z > 0.3f);

            var night = SolarLighting.compute (3.0, 0.0);
            GLib.assert_true (night.is_night);
            GLib.assert_true (night.intensity == 0.0f);
            GLib.assert_true (night.daylight == 0.0f);

            var sunrise = SolarLighting.compute (6.0, 0.0);
            GLib.assert_true (sunrise.is_night);
            var sunset = SolarLighting.compute (18.0, 0.0);
            GLib.assert_true (sunset.is_night);
        });

        GLib.Test.add_func ("/solar/orientation_rotates_world_direction", () => {
            var north_up = SolarLighting.compute (12.0, 0.0);
            GLib.assert_true (north_up.direction.z > 0.3f);
            GLib.assert_true (Math.fabsf (north_up.direction.x) < 1e-4f);

            var east_up = SolarLighting.compute (12.0, 90.0);
            GLib.assert_true (east_up.direction.x > 0.3f);
            GLib.assert_true (Math.fabsf (east_up.direction.z) < 1e-4f);

            var west_up = SolarLighting.compute (12.0, 270.0);
            GLib.assert_true (west_up.direction.x < -0.3f);
            GLib.assert_true (Math.fabsf (west_up.direction.z) < 1e-4f);

            var south_up = SolarLighting.compute (12.0, 180.0);
            GLib.assert_true (south_up.direction.z < -0.3f);
            GLib.assert_true (Math.fabsf (south_up.direction.x) < 1e-4f);
        });

        GLib.Test.add_func ("/solar/morning_east_evening_west", () => {
            var morning = SolarLighting.compute (7.0, 0.0);
            var noon = SolarLighting.compute (12.0, 0.0);
            var evening = SolarLighting.compute (17.0, 0.0);
            GLib.assert_true (morning.direction.x > 0.0f);
            GLib.assert_true (evening.direction.x < 0.0f);
            GLib.assert_true (morning.direction.y < noon.direction.y);
            GLib.assert_true (evening.direction.y < noon.direction.y);
            GLib.assert_true (morning.intensity < noon.intensity);
            GLib.assert_true (evening.daylight < noon.daylight);
            float morning_length = morning.direction.length ();
            GLib.assert_true (Math.fabsf (morning_length - 1.0f) < 1e-4f);
        });

        GLib.Test.add_func ("/solar/plan_builds_sun_patches_by_hour", () => {
            var plan = solar_plan_with_window ();
            plan.orientation_degrees = 0.0;
            plan.sun_hour = 12.0;
            var model = SceneBuilder.build (plan);
            int noon_patches = count_scene_parts (model, ScenePartKind.SUN_PATCH);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, noon_patches);
            foreach (var part in model.parts ()) {
                if (part.kind == ScenePartKind.SUN_PATCH) {
                    GLib.assert_true (part.unlit);
                    Planly.Geometry.Vec3 minimum;
                    Planly.Geometry.Vec3 maximum;
                    part.mesh.bounds (out minimum, out maximum);
                    GLib.assert_true (minimum.y > 0.0f);
                    GLib.assert_true (maximum.y < 0.01f);
                }
            }

            plan.sun_hour = 2.0;
            model = SceneBuilder.build (plan);
            int night_patches = count_scene_parts (model, ScenePartKind.SUN_PATCH);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, night_patches);

            plan.sun_hour = 9.0;
            plan.orientation_degrees = 90.0;
            var east = SolarLighting.for_plan (plan);
            GLib.assert_true (east.direction.x > 0.0f);
        });

        GLib.Test.add_func ("/solar/shader_supports_unlit_parts", () => {
            GLib.assert_true (Shaders.SURFACE_FRAGMENT.contains ("u_unlit"));
        });
    }
}
