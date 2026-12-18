using Planly.Editor;

namespace PlanlyTests {

    public void add_plan_camera_tests ()
    {
        GLib.Test.add_func ("/camera/default_conversion", () => {
            var camera = new PlanCamera ();
            GLib.assert_true (doubles_close (100.0, camera.pixels_per_meter));
            GLib.assert_true (doubles_close (250.0, camera.to_screen_x (2.5)));
            GLib.assert_true (doubles_close (2.5, camera.to_world_x (250.0)));
            GLib.assert_true (doubles_close (0.01, camera.meters_per_pixel ()));
        });

        GLib.Test.add_func ("/camera/pan_round_trip", () => {
            var camera = new PlanCamera ();
            camera.pan_by (35.0, -12.0);
            camera.set_zoom (2.0);
            double screen_x = camera.to_screen_x (1.25);
            double screen_y = camera.to_screen_y (-0.75);
            GLib.assert_true (doubles_close (1.25, camera.to_world_x (screen_x)));
            GLib.assert_true (doubles_close (-0.75, camera.to_world_y (screen_y)));
        });

        GLib.Test.add_func ("/camera/zoom_keeps_focus_point", () => {
            var camera = new PlanCamera ();
            camera.pan_by (40.0, 30.0);
            double world_x = camera.to_world_x (320.0);
            double world_y = camera.to_world_y (210.0);
            camera.zoom_at (320.0, 210.0, 2.5);
            GLib.assert_true (doubles_close (world_x, camera.to_world_x (320.0)));
            GLib.assert_true (doubles_close (world_y, camera.to_world_y (210.0)));
            GLib.assert_true (doubles_close (2.5, camera.zoom));
        });

        GLib.Test.add_func ("/camera/zoom_limits", () => {
            var camera = new PlanCamera ();
            camera.set_zoom (1000.0);
            GLib.assert_true (doubles_close (PlanCamera.MAXIMUM_ZOOM, camera.zoom));
            camera.set_zoom (0.0);
            GLib.assert_true (doubles_close (PlanCamera.MINIMUM_ZOOM, camera.zoom));
        });

        GLib.Test.add_func ("/camera/fit_centers_bounds", () => {
            var camera = new PlanCamera ();
            camera.fit (0.0, 0.0, 10.0, 10.0, 800, 600, 50.0);
            GLib.assert_true (doubles_close (5.0, camera.to_world_x (400.0), 0.001));
            GLib.assert_true (doubles_close (5.0, camera.to_world_y (300.0), 0.001));
            GLib.assert_true (doubles_close (50.0, camera.pixels_per_meter, 0.001));
        });

        GLib.Test.add_func ("/camera/fit_empty_plan", () => {
            var camera = new PlanCamera ();
            camera.fit (0.0, 0.0, 0.0, 0.0, 800, 600);
            GLib.assert_true (camera.zoom > 0.0);
            GLib.assert_true (doubles_close (0.0, camera.to_world_x (400.0), 0.001));
            GLib.assert_true (doubles_close (0.0, camera.to_world_y (300.0), 0.001));
        });

        GLib.Test.add_func ("/camera/grid_spacing_adapts", () => {
            var camera = new PlanCamera ();
            GLib.assert_true (doubles_close (0.5, camera.grid_spacing ()));
            camera.set_zoom (10.0);
            GLib.assert_true (camera.grid_spacing () < 0.5);
            GLib.assert_true (camera.grid_spacing () > 0.0);
            camera.set_zoom (0.1);
            GLib.assert_true (camera.grid_spacing () > 0.5);
        });

        GLib.Test.add_func ("/camera/plan_scale_is_clamped", () => {
            var camera = new PlanCamera ();
            camera.set_plan_scale (1.0);
            GLib.assert_true (doubles_close (Planly.Domain.FloorPlan.MINIMUM_PIXELS_PER_METER,
                camera.plan_scale));
            camera.set_plan_scale (100000.0);
            GLib.assert_true (doubles_close (Planly.Domain.FloorPlan.MAXIMUM_PIXELS_PER_METER,
                camera.plan_scale));
        });
    }
}
