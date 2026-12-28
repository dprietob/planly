using Planly.Geometry;

namespace PlanlyTests {

    bool floats_close_f(float first, float second, float epsilon = 0.001f)
    {
        return Math.fabsf(first - second) < epsilon;
    }

    void assert_vec3_close(Vec3 expected, Vec3 actual, float epsilon = 0.001f)
    {
        GLib.assert_true(floats_close_f(expected.x, actual.x, epsilon));
        GLib.assert_true(floats_close_f(expected.y, actual.y, epsilon));
        GLib.assert_true(floats_close_f(expected.z, actual.z, epsilon));
    }

    public void add_geometry_tests()
    {
        GLib.Test.add_func("/geometry/mat4_identity", () => {
            var identity = Mat4.identity();
            assert_vec3_close(Vec3(2.0f, -3.0f, 4.0f),
                identity.transform_point(Vec3(2.0f, -3.0f, 4.0f)));
        });

        GLib.Test.add_func("/geometry/mat4_translation_and_scaling", () => {
            var transform = Mat4.translation(Vec3(1.0f, 2.0f, 3.0f))
                .multiply(Mat4.scaling(Vec3(2.0f, 2.0f, 2.0f)));
            assert_vec3_close(Vec3(3.0f, 4.0f, 5.0f),
                transform.transform_point(Vec3(1.0f, 1.0f, 1.0f)));
        });

        GLib.Test.add_func("/geometry/mat4_rotation_y", () => {
            // A quarter turn around Y sends +X to -Z (right-handed, Y up).
            var rotation = Mat4.rotation_y((float) (Math.PI / 2.0));
            assert_vec3_close(Vec3(0.0f, 0.0f, -1.0f),
                rotation.transform_direction(Vec3(1.0f, 0.0f, 0.0f)));
        });

        GLib.Test.add_func("/geometry/mat4_look_at", () => {
            var view = Mat4.look_at(Vec3(0.0f, 0.0f, 5.0f), Vec3.zero(), Vec3.up());
            assert_vec3_close(Vec3(0.0f, 0.0f, -5.0f), view.transform_point(Vec3.zero()));
        });

        GLib.Test.add_func("/geometry/mat4_perspective_depth_range", () => {
            var projection = Mat4.perspective(0.9f, 1.5f, 0.1f, 100.0f);
            var near_point = projection.transform_point(Vec3(0.0f, 0.0f, -0.1f));
            var far_point = projection.transform_point(Vec3(0.0f, 0.0f, -100.0f));
            GLib.assert_true(floats_close_f(near_point.z, -1.0f));
            GLib.assert_true(floats_close_f(far_point.z, 1.0f));
        });

        GLib.Test.add_func("/geometry/mat4_inverse", () => {
            var transform = Mat4.translation(Vec3(3.0f, -2.0f, 7.0f))
                .multiply(Mat4.rotation_y(0.7f))
                .multiply(Mat4.scaling(Vec3(2.0f, 3.0f, 4.0f)));
            var product = transform.multiply(transform.inverse());
            for (int row = 0; row < 4; row++) {
                for (int column = 0; column < 4; column++) {
                    float expected = row == column ? 1.0f : 0.0f;
                    GLib.assert_true(floats_close_f(expected, product.m[column * 4 + row]));
                }
            }
        });

        GLib.Test.add_func("/geometry/ray_horizontal_plane", () => {
            var ray = new Ray(Vec3(0.0f, 1.0f, 0.0f), Vec3(0.0f, -1.0f, 0.0f));
            GLib.assert_true(floats_close_f(1.0f, ray.intersect_horizontal_plane(0.0f)));
            assert_vec3_close(Vec3.zero(), ray.point_at(1.0f));

            var parallel = new Ray(Vec3(0.0f, 1.0f, 0.0f), Vec3(1.0f, 0.0f, 0.0f));
            GLib.assert_true(parallel.intersect_horizontal_plane(0.0f) < 0.0f);
        });

        GLib.Test.add_func("/geometry/ray_vertical_plane", () => {
            var wall_origin = Vec3(0.0f, 0.0f, 0.0f);
            var wall_normal = Vec3(0.0f, 0.0f, 1.0f);
            var ray = new Ray(Vec3(3.0f, 2.0f, -4.0f), Vec3(0.0f, 0.0f, 1.0f));
            float distance = ray.intersect_plane(wall_origin, wall_normal);
            GLib.assert_true(floats_close_f(4.0f, distance));
            assert_vec3_close(Vec3(3.0f, 2.0f, 0.0f), ray.point_at(distance));

            var parallel = new Ray(Vec3(3.0f, 2.0f, 1.0f), Vec3(1.0f, 0.0f, 0.0f));
            GLib.assert_true(parallel.intersect_plane(wall_origin, wall_normal) < 0.0f);

            var behind = new Ray(Vec3(3.0f, 2.0f, 1.0f), Vec3(0.0f, 0.0f, 1.0f));
            GLib.assert_true(behind.intersect_plane(wall_origin, wall_normal) < 0.0f);
        });

        GLib.Test.add_func("/geometry/box_counts", () => {
            var box = BoxBuilder.create_box(Vec3(0.0f, 0.0f, 0.0f), Vec3(1.0f, 2.0f, 3.0f));
            GLib.assert_cmpint(24, GLib.CompareOperator.EQ, box.vertex_count);
            GLib.assert_cmpint(12, GLib.CompareOperator.EQ, box.triangle_count);
        });

        GLib.Test.add_func("/geometry/box_bounds", () => {
            var box = BoxBuilder.create_box(Vec3(-1.0f, 0.5f, 2.0f), Vec3(3.0f, 4.0f, 5.0f));
            Vec3 minimum;
            Vec3 maximum;
            box.bounds(out minimum, out maximum);
            assert_vec3_close(Vec3(-1.0f, 0.5f, 2.0f), minimum);
            assert_vec3_close(Vec3(3.0f, 4.0f, 5.0f), maximum);
        });

        GLib.Test.add_func("/geometry/box_normals_are_unit", () => {
            var box = BoxBuilder.create_box(Vec3(0.0f, 0.0f, 0.0f), Vec3(1.0f, 1.0f, 1.0f));
            for (int vertex = 0; vertex < box.vertex_count; vertex++) {
                GLib.assert_true(floats_close_f(1.0f, box.normal_at(vertex).length()));
            }
        });

        GLib.Test.add_func("/geometry/box_faces_wind_outwards", () => {
            var box = BoxBuilder.create_box(Vec3(0.0f, 0.0f, 0.0f), Vec3(1.0f, 1.0f, 1.0f));
            for (int triangle = 0; triangle < box.index_count; triangle += 3) {
                var a = box.position_at((int) box.index_at(triangle));
                var b = box.position_at((int) box.index_at(triangle + 1));
                var c = box.position_at((int) box.index_at(triangle + 2));
                var stored = box.normal_at((int) box.index_at(triangle));
                var computed = b.subtract(a).cross(c.subtract(a));

                GLib.assert_true(computed.dot(stored) > 0.0f);
            }
        });
    }
}
