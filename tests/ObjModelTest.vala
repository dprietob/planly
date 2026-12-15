using Planly.AssetImport;
using Planly.Geometry;

namespace PlanlyTests {

    private const string QUAD_WITH_NORMALS = """
        # A unit square facing +Z, with an explicit normal.
        v 0 0 0
        v 1 0 0
        v 1 1 0
        v 0 1 0
        vn 0 0 1
        f 1//1 2//1 3//1 4//1
        """;

    private const string QUAD_WITHOUT_NORMALS = """
        v 0 0 0
        v 1 0 0
        v 1 0 1
        v 0 0 1
        f 1 2 3 4
        """;

    public void add_obj_model_tests()
    {
        GLib.Test.add_func("/asset_import/obj_quad_with_normals", () => {
            string? error;
            var model = ObjModel.parse(QUAD_WITH_NORMALS, null, out error);
            GLib.assert_true(model != null);
            GLib.assert_true(error == null);
            GLib.assert_cmpuint(1, GLib.CompareOperator.EQ, model.parts.length);
            GLib.assert_cmpint(2, GLib.CompareOperator.EQ, model.triangle_count);
            GLib.assert_cmpint(4, GLib.CompareOperator.EQ, model.parts[0].mesh.vertex_count);

            var mesh = model.parts[0].mesh;
            for (int vertex = 0; vertex < mesh.vertex_count; vertex++) {
                assert_vec3_close(Vec3(0.0f, 0.0f, 1.0f), mesh.normal_at(vertex));
            }
        });

        GLib.Test.add_func("/asset_import/obj_generates_normals", () => {
            string? error;
            var model = ObjModel.parse(QUAD_WITHOUT_NORMALS, null, out error);
            GLib.assert_true(model != null);
            var mesh = model.parts[0].mesh;
            for (int vertex = 0; vertex < mesh.vertex_count; vertex++) {
                var normal = mesh.normal_at(vertex);
                GLib.assert_true(floats_close_f(1.0f, normal.length()));
                // The square lies in the XZ plane, so its normal is vertical.
                GLib.assert_true(Math.fabsf(normal.y) > 0.99f);
            }
        });

        GLib.Test.add_func("/asset_import/obj_negative_indices", () => {
            const string triangle = """
                v 0 0 0
                v 1 0 0
                v 0 1 0
                f -3 -2 -1
                """;
            string? error;
            var model = ObjModel.parse(triangle, null, out error);
            GLib.assert_true(model != null);
            GLib.assert_cmpint(1, GLib.CompareOperator.EQ, model.triangle_count);
            GLib.assert_cmpint(3, GLib.CompareOperator.EQ, model.parts[0].mesh.vertex_count);
        });

        GLib.Test.add_func("/asset_import/obj_material_color", () => {
            string directory = "";
            try {
                directory = DirUtils.make_tmp("planly-obj-XXXXXX");
                FileUtils.set_contents(Path.build_filename(directory, "materials.mtl"),
                    "newmtl Red\nKd 1.0 0.0 0.0\n");
            } catch (FileError error) {
                GLib.assert_true(false);
                return;
            }

            const string contents = """
                mtllib materials.mtl
                usemtl Red
                v 0 0 0
                v 1 0 0
                v 0 1 0
                f 1 2 3
                """;
            string? parse_error;
            var model = ObjModel.parse(contents, directory, out parse_error);
            GLib.assert_true(model != null);
            assert_vec3_close(Vec3(1.0f, 0.0f, 0.0f), model.parts[0].diffuse_color);

            DirUtils.remove(directory);
        });

        GLib.Test.add_func("/asset_import/obj_load_file", () => {
            string directory = "";
            try {
                directory = DirUtils.make_tmp("planly-obj-XXXXXX");
                FileUtils.set_contents(Path.build_filename(directory, "square.obj"), QUAD_WITH_NORMALS);
            } catch (FileError error) {
                GLib.assert_true(false);
                return;
            }

            string? error;
            var model = ObjModel.load_file(Path.build_filename(directory, "square.obj"), out error);
            GLib.assert_true(model != null);
            GLib.assert_cmpint(2, GLib.CompareOperator.EQ, model.triangle_count);

            DirUtils.remove(directory);
        });

        GLib.Test.add_func("/asset_import/obj_rejects_empty", () => {
            string? error;
            var model = ObjModel.parse("# nothing here\n", null, out error);
            GLib.assert_true(model == null);
            GLib.assert_true(error != null);
        });

        GLib.Test.add_func("/asset_import/obj_bounds", () => {
            string? error;
            var model = ObjModel.parse(QUAD_WITH_NORMALS, null, out error);
            GLib.assert_true(model != null);
            Vec3 minimum;
            Vec3 maximum;
            model.bounds(out minimum, out maximum);
            assert_vec3_close(Vec3(0.0f, 0.0f, 0.0f), minimum);
            assert_vec3_close(Vec3(1.0f, 1.0f, 0.0f), maximum);
        });
    }
}
