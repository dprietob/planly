using Planly.AssetImport;
using Planly.Domain;
using Planly.Project;

namespace PlanlyTests {

    private const string MODEL_TEST_OBJ = """
        mtllib sample.mtl
        v 0 0 0
        v 2 0 0
        v 2 1 0
        v 0 1 0
        v 0 0 2
        v 2 0 2
        v 2 1 2
        v 0 1 2
        usemtl Red
        f 1 2 3 4
        f 5 8 7 6
        f 1 5 6 2
        f 2 6 7 3
        f 3 7 8 4
        f 4 8 5 1
        """;

    private const string MODEL_TEST_MTL = """
        newmtl Red
        Kd 1.0 0.0 0.0
        """;

    private ModelDefinition? model_definition_from_test (
        ModelCategory category, double price, out string? error)
    {
        string obj_path;
        try {
            string directory = DirUtils.make_tmp ("planly-model-XXXXXX");
            obj_path = Path.build_filename (directory, "unit.obj");
            FileUtils.set_contents (obj_path, MODEL_TEST_OBJ);
            FileUtils.set_contents (Path.build_filename (directory,
                "sample.mtl"), MODEL_TEST_MTL);
            var model = ModelDefinition.from_file (obj_path, "Unit model",
                category, price, out error);
            project_remove_tree (directory);
            return model;
        } catch (FileError file_error) {
            error = file_error.message;
            return null;
        }
    }

    public void add_model_definition_tests ()
    {
        GLib.Test.add_func ("/asset_import/obj_parse_with_materials", () => {
            var materials = new GLib.HashTable<string, string> (
                str_hash, str_equal);
            materials.insert ("sample.mtl", MODEL_TEST_MTL);
            string? error;
            var model = ObjModel.parse_with_materials (MODEL_TEST_OBJ,
                materials, out error);
            GLib.assert_true (model != null);
            GLib.assert_true (error == null);
            GLib.assert_true (model.parts.length >= 1);
            var color = model.parts[0].diffuse_color;
            GLib.assert_true (floats_close_f (1.0f, color.x));
            GLib.assert_true (floats_close_f (0.0f, color.y));
            GLib.assert_true (floats_close_f (0.0f, color.z));
        });

        GLib.Test.add_func ("/models/definition_bounds_footprint_and_payload", () => {
            string? error;
            var model = model_definition_from_test (ModelCategory.FURNITURE,
                42.5, out error);
            GLib.assert_true (model != null);
            GLib.assert_true (error == null);
            if (model == null) {
                return;
            }
            GLib.assert_true (ProjectAsset.is_valid_hash (model.hash));
            GLib.assert_true (model.name == "Unit model");
            GLib.assert_true (model.category == ModelCategory.FURNITURE);
            GLib.assert_true (doubles_close (42.5, model.price));
            GLib.assert_true (doubles_close (2.0, model.width, 1e-4));
            GLib.assert_true (doubles_close (2.0, model.depth, 1e-4));
            GLib.assert_true (doubles_close (1.0, model.height, 1e-4));
            GLib.assert_true (model.footprint.length == 4);
            foreach (var point in model.footprint) {
                GLib.assert_true (point.x >= -0.5001);
                GLib.assert_true (point.x <= 0.5001);
                GLib.assert_true (point.y >= -0.5001);
                GLib.assert_true (point.y <= 0.5001);
            }
            GLib.assert_true (model.material_names ().length == 1);
            GLib.assert_true (model.material_names ()[0] == "sample.mtl");
            GLib.assert_true (model.material_text ("sample.mtl").contains ("Kd"));

            uint8[] payload = model.to_payload ();
            GLib.assert_true (ProjectHash.sha256_hex (payload) == model.hash);
            var decoded = ModelDefinition.from_payload (payload, out error);
            GLib.assert_true (decoded != null);
            GLib.assert_true (error == null);
            if (decoded != null) {
                GLib.assert_true (decoded.hash == model.hash);
                GLib.assert_true (decoded.name == model.name);
                GLib.assert_true (decoded.category == model.category);
                GLib.assert_true (doubles_close (decoded.price, model.price));
                GLib.assert_true (doubles_close (decoded.width, model.width,
                    1e-4));
                GLib.assert_true (doubles_close (decoded.depth, model.depth,
                    1e-4));
                GLib.assert_true (decoded.footprint.length
                    == model.footprint.length);
            }
        });

        GLib.Test.add_func ("/models/definition_categories_and_validation", () => {
            string? error;
            var socket = ModelDefinition.from_obj ("Socket", ModelCategory.SOCKET,
                12.0, MODEL_TEST_OBJ, null, out error);
            GLib.assert_true (socket != null);
            GLib.assert_true (error == null);
            if (socket != null) {
                GLib.assert_true (socket.is_installation_model);
                GLib.assert_false (socket.is_opening_model);
                GLib.assert_true (ModelDefinition.point_accepts_model (
                    InstallationPointKind.SOCKET, socket.category));
                GLib.assert_false (ModelDefinition.point_accepts_model (
                    InstallationPointKind.SWITCH, socket.category));
                GLib.assert_true (ModelDefinition.category_label (
                    socket.category) == "Socket");
            }
            var after = ModelDefinition.from_obj (" ", ModelCategory.FURNITURE,
                0.0, MODEL_TEST_OBJ, null, out error);
            GLib.assert_true (after == null);
            GLib.assert_true (error != null);
            after = ModelDefinition.from_obj ("Bad price",
                ModelCategory.FURNITURE, -1.0, MODEL_TEST_OBJ, null, out error);
            GLib.assert_true (after == null);
            after = ModelDefinition.from_obj ("Bad source",
                ModelCategory.FURNITURE, 0.0, "v 0 0 0\n", null, out error);
            GLib.assert_true (after == null);
            GLib.assert_true (error != null);
            after = ModelDefinition.from_obj ("Bad category",
                (ModelCategory) 99, 0.0, MODEL_TEST_OBJ, null, out error);
            GLib.assert_true (after == null);

            var bad_payload = ModelDefinition.from_payload (
                "not json".data, out error);
            GLib.assert_true (bad_payload == null);
            GLib.assert_true (error != null);
        });

        GLib.Test.add_func ("/models/library_import_install_and_list", () => {
            string directory = "";
            try {
                directory = DirUtils.make_tmp ("planly-library-XXXXXX");
            } catch (FileError file_error) {
                GLib.assert_true (false);
                return;
            }
            string library = Path.build_filename (directory, "library");
            string model_path = Path.build_filename (directory, "unit.obj");
            try {
                FileUtils.set_contents (model_path, MODEL_TEST_OBJ);
                FileUtils.set_contents (Path.build_filename (directory,
                    "sample.mtl"), MODEL_TEST_MTL);
            } catch (FileError file_error) {
                project_remove_tree (directory);
                GLib.assert_true (false);
                return;
            }

            var store = new ProjectStore (library);
            ModelDefinition? model;
            string error = "";
            GLib.assert_true (store.import_model (model_path, null,
                ModelCategory.DOOR, 180.0, out model, out error));
            GLib.assert_true (model != null);
            GLib.assert_true (error.length == 0);
            if (model != null) {
                string installed = Path.build_filename (library, model.hash);
                GLib.assert_true (FileUtils.test (installed, FileTest.EXISTS));
                var listed = store.library_models ();
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ, listed.length);
                if (listed.length == 1) {
                    GLib.assert_true (listed[0].hash == model.hash);
                    GLib.assert_true (listed[0].category == ModelCategory.DOOR);
                    GLib.assert_true (listed[0].name == "unit");
                    GLib.assert_true (doubles_close (180.0, listed[0].price));
                }
                var loaded = store.library_model (model.hash);
                GLib.assert_true (loaded != null);
                if (loaded != null) {
                    GLib.assert_true (loaded.hash == model.hash);
                }

                // Re-importing the same file is idempotent and keeps one
                // library entry.
                ModelDefinition? duplicate;
                GLib.assert_true (store.import_model (model_path, null,
                    ModelCategory.DOOR, 180.0, out duplicate, out error));
                GLib.assert_true (duplicate != null);
                if (duplicate != null) {
                    GLib.assert_true (duplicate.hash == model.hash);
                }
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                    store.library_models ().length);

                // Foreign and corrupted files are ignored by the listing.
                try {
                    FileUtils.set_contents (Path.build_filename (library,
                        string.nfill (64, 'a')), "garbage");
                } catch (FileError file_error) {
                    GLib.assert_true (false);
                }
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                    store.library_models ().length);
                GLib.assert_true (store.library_model ("not-a-hash") == null);
            }

            ModelDefinition? rejected;
            GLib.assert_true (store.import_model (
                Path.build_filename (directory, "missing.obj"), null,
                ModelCategory.FURNITURE, 10.0, out rejected, out error) == false);
            GLib.assert_true (rejected == null);
            GLib.assert_true (error.length > 0);
            project_remove_tree (directory);
        });
    }
}
