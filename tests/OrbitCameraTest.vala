using Planly.Geometry;
using Planly.Rendering3D;

namespace PlanlyTests {

    public void add_orbit_camera_tests()
    {
        GLib.Test.add_func("/rendering3d/camera_position_distance", () => {
            var camera = new OrbitCamera();
            camera.target = Vec3(1.0f, 0.0f, 2.0f);
            camera.distance_to_target = 8.0f;
            camera.yaw_radians = 0.4f;
            camera.pitch_radians = 0.5f;
            var offset = camera.position().subtract(camera.target);
            GLib.assert_true(floats_close_f(8.0f, offset.length()));
        });

        GLib.Test.add_func("/rendering3d/camera_pitch_clamped", () => {
            var camera = new OrbitCamera();
            camera.pitch_radians = 10.0f;
            GLib.assert_true(floats_close_f(OrbitCamera.MAXIMUM_PITCH, camera.pitch_radians));
            camera.pitch_radians = -10.0f;
            GLib.assert_true(floats_close_f(-OrbitCamera.MAXIMUM_PITCH, camera.pitch_radians));
        });

        GLib.Test.add_func("/rendering3d/camera_dolly", () => {
            var camera = new OrbitCamera();
            camera.distance_to_target = 10.0f;
            camera.dolly(1.0f);
            GLib.assert_true(floats_close_f(10.0f / OrbitCamera.DOLLY_FACTOR_PER_STEP,
                camera.distance_to_target));
            camera.dolly(-1.0f);
            GLib.assert_true(floats_close_f(10.0f, camera.distance_to_target));
        });

        GLib.Test.add_func("/rendering3d/camera_center_ray_hits_target_floor", () => {
            var camera = new OrbitCamera();
            camera.target = Vec3.zero();
            camera.distance_to_target = 10.0f;
            camera.yaw_radians = 0.3f;
            camera.pitch_radians = 0.6f;
            camera.aspect_ratio = 1.5f;

            var ray = camera.screen_point_to_ray(400.0f, 300.0f, 800.0f, 600.0f);
            float distance = ray.intersect_horizontal_plane(0.0f);
            GLib.assert_true(distance > 0.0f);
            assert_vec3_close(Vec3.zero(), ray.point_at(distance), 0.01f);
        });

        GLib.Test.add_func("/rendering3d/camera_frame_sphere_contains_sphere", () => {
            var camera = new OrbitCamera();
            camera.frame_sphere(Vec3(2.0f, 1.0f, 0.0f), 3.0f);
            assert_vec3_close(Vec3(2.0f, 1.0f, 0.0f), camera.target);
            GLib.assert_true(camera.distance_to_target > 3.0f);
        });

        GLib.Test.add_func("/rendering3d/camera_look_along", () => {
            var camera = new OrbitCamera();
            camera.look_along(Vec3(0.0f, 0.0f, 1.0f));
            GLib.assert_true(floats_close_f(0.0f, camera.yaw_radians));
            GLib.assert_true(floats_close_f(0.0f, camera.pitch_radians));
        });
    }
}
