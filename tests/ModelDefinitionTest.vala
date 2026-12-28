using Planly.AssetImport;
using Planly.Domain;
using Planly.Geometry;
using Planly.Editor;
using Planly.Project;
using Planly.Rendering3D;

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


        GLib.Test.add_func ("/models/plan_furniture_opening_point_and_undo", () => {
            string? error;
            var model = model_definition_from_test (ModelCategory.FURNITURE,
                42.5, out error);
            GLib.assert_true (model != null);
            if (model == null) {
                return;
            }
            var controller = new EditorController ();
            controller.auto_fit_furniture = false;
            GLib.assert_true (controller.add_imported_model (model));
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.project_assets ().length);
            controller.furniture_model_id = model.hash;
            var item = controller.add_furniture_at (FurnitureKind.RECTANGLE,
                1.0, 1.0);
            GLib.assert_true (item != null);
            if (item == null) {
                return;
            }
            GLib.assert_true (item.model_id == model.hash);
            GLib.assert_true (item.has_model);
            GLib.assert_true (doubles_close (item.width, 2.0, 1e-4));
            GLib.assert_true (doubles_close (item.depth, 2.0, 1e-4));
            GLib.assert_true (doubles_close (item.price, 42.5));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.project_assets ().length);
            GLib.assert_true (controller.project_assets ()[0].hash
                == model.hash);

            // Clearing the model keeps the furniture as a plain shape and
            // undo restores the model reference.
            GLib.assert_true (controller.set_furniture_model (item, ""));
            GLib.assert_false (item.has_model);
            controller.undo ();
            var restored = controller.furniture_by_id (item.id);
            GLib.assert_true (restored != null);
            if (restored != null) {
                GLib.assert_true (restored.model_id == model.hash);
            }

            // Built-in models render and serialize without being embedded.
            var plan = new FloorPlan ();
            var builtin_item = plan.add_model_furniture (
                ModelDefinition.BUILTIN_STOOL_ID,
                ModelDefinition.from_builtin (ModelDefinition.BUILTIN_STOOL_ID,
                    out error), 0.5, 0.5);
            GLib.assert_true (builtin_item != null);
            GLib.assert_true (builtin_item.has_model);
            if (builtin_item != null) {
                GLib.assert_true (builtin_item.model_footprint.length >= 3);
            }
        });

        GLib.Test.add_func ("/models/opening_and_point_models", () => {
            string? error;
            var door_model = model_definition_from_test (ModelCategory.DOOR,
                120.0, out error);
            var socket_model = model_definition_from_test (ModelCategory.SOCKET,
                18.0, out error);
            GLib.assert_true (door_model != null);
            GLib.assert_true (socket_model != null);
            if (door_model == null || socket_model == null) {
                return;
            }
            var controller = new EditorController ();
            var wall = controller.plan.walls.add_wall (
                controller.plan.walls.add_node (0.0, 1.0),
                controller.plan.walls.add_node (4.0, 1.0), 0.2, 2.8, out error);
            GLib.assert_true (wall.length == 1);
            controller.add_imported_model (door_model);
            controller.add_imported_model (socket_model);
            var opening = controller.plan.walls.add_opening (wall[0],
                OpeningKind.DOOR, 2.0, 0.9, 2.1, 0.0, out error);
            GLib.assert_true (opening != null);
            if (opening != null) {
                GLib.assert_true (controller.set_opening_model (opening,
                    door_model.hash));
                GLib.assert_true (opening.model_id == door_model.hash);
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                    controller.project_assets ().length);
                GLib.assert_true (controller.project_assets ()[0].hash
                    == door_model.hash);
                // A socket model cannot be used by a door.
                GLib.assert_false (controller.set_opening_model (opening,
                    socket_model.hash));
                GLib.assert_true (controller.set_opening_model (opening, ""));
                GLib.assert_true (opening.model_id.length == 0);
            }
            var point = controller.plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                1.0, 1.0, 0.3);
            GLib.assert_true (controller.set_installation_point_model (point,
                socket_model.hash));
            GLib.assert_true (point.model_id == socket_model.hash);
            GLib.assert_true (doubles_close (point.price, 18.0));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                controller.project_assets ().length);
            GLib.assert_false (controller.set_installation_point_model (point,
                door_model.hash));
            GLib.assert_true (controller.set_installation_point_model (point,
                ""));
            GLib.assert_true (point.model_id.length == 0);
        });

        GLib.Test.add_func ("/models/serializer_assets_and_scene_rendering", () => {
            string? error = null;
            var furniture_model = model_definition_from_test (
                ModelCategory.FURNITURE, 50.0, out error);
            var opening_model = model_definition_from_test (
                ModelCategory.WINDOW, 150.0, out error);
            var switch_model = model_definition_from_test (
                ModelCategory.SWITCH, 9.0, out error);
            GLib.assert_true (furniture_model != null);
            GLib.assert_true (opening_model != null);
            GLib.assert_true (switch_model != null);
            if (furniture_model == null || opening_model == null
                || switch_model == null) {
                return;
            }
            var plan = new FloorPlan ();
            var graph = plan.walls;
            var n0 = graph.add_node (0.0, 0.0);
            var n1 = graph.add_node (4.0, 0.0);
            var n2 = graph.add_node (4.0, 3.0);
            var n3 = graph.add_node (0.0, 3.0);
            var wall = graph.add_wall (n0, n1, 0.2, 2.8, out error);
            GLib.assert_true (error == null);
            graph.add_wall (n1, n2, 0.2, 2.8, out error);
            graph.add_wall (n2, n3, 0.2, 2.8, out error);
            graph.add_wall (n3, n0, 0.2, 2.8, out error);
            var opening = graph.add_opening (wall[0], OpeningKind.WINDOW,
                2.0, 1.0, 1.2, 0.9, out error);
            GLib.assert_true (opening != null);
            plan.register_model (opening_model.hash, opening_model);
            plan.register_model (switch_model.hash, switch_model);
            plan.register_model (furniture_model.hash, furniture_model);
            if (opening != null) {
                GLib.assert_true (plan.set_opening_model (opening,
                    opening_model.hash, opening_model));
            }
            var point = plan.add_installation_point (
                InstallationPointKind.SWITCH, InstallationMount.WALL,
                2.0, 0.0, 1.1);
            GLib.assert_true (plan.set_installation_point_model (point,
                switch_model.hash, switch_model));
            var item = plan.add_model_furniture (furniture_model.hash,
                furniture_model, 2.0, 1.5);
            GLib.assert_true (item != null);
            if (item != null) {
                item.width = 1.0;
                item.depth = 1.0;
            }

            var scene = SceneBuilder.build (plan);
            ScenePart? furniture_part = null;
            ScenePart? window_part = null;
            ScenePart? point_part = null;
            foreach (var part in scene.parts ()) {
                if (part.kind == ScenePartKind.FURNITURE
                    && item != null && part.source_id == item.id) {
                    furniture_part = part;
                } else if (part.kind == ScenePartKind.WINDOW
                    && opening != null && part.source_id == opening.id) {
                    window_part = part;
                } else if (part.kind == ScenePartKind.INSTALLATION_POINT
                    && part.source_id == point.id) {
                    point_part = part;
                }
            }
            GLib.assert_true (furniture_part != null);
            GLib.assert_true (window_part != null);
            GLib.assert_true (point_part != null);
            if (furniture_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                furniture_part.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (doubles_close (minimum.x, 1.5, 0.01));
                GLib.assert_true (doubles_close (maximum.x, 2.5, 0.01));
                GLib.assert_true (doubles_close (minimum.z, 1.0, 0.01));
                GLib.assert_true (doubles_close (maximum.z, 2.0, 0.01));
                GLib.assert_true (doubles_close (maximum.y, 0.5, 0.01));
                // MTL red colour, converted to linear space.
                GLib.assert_true (floats_close_f (furniture_part.color.x, 1.0f));
                GLib.assert_true (floats_close_f (furniture_part.color.y, 0.0f));
            }
            if (window_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                window_part.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (doubles_close (minimum.x, 1.5, 0.01));
                GLib.assert_true (doubles_close (maximum.x, 2.5, 0.01));
                GLib.assert_true (doubles_close (minimum.y, 0.9, 0.01));
                GLib.assert_true (doubles_close (maximum.y, 2.1, 0.01));
            }
            if (point_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                point_part.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (doubles_close (minimum.x, 1.0, 0.01));
                GLib.assert_true (doubles_close (maximum.x, 3.0, 0.01));
                GLib.assert_true (doubles_close (minimum.y, 0.6, 0.01));
                GLib.assert_true (doubles_close (maximum.y, 1.6, 0.01));
            }

            // Warning colour replaces the model colour when furniture sticks
            // out of the room.
            item.x = 4.5;
            var warned = SceneBuilder.build (plan);
            bool found_warning = false;
            foreach (var part in warned.parts ()) {
                if (part.kind == ScenePartKind.FURNITURE
                    && part.source_id == item.id) {
                    found_warning = true;
                    GLib.assert_true (part.color.x > part.color.y);
                    GLib.assert_true (part.color.x > part.color.z);
                }
            }
            GLib.assert_true (found_warning);

            // Serializer embeds and validates every model reference.
            ProjectAsset[] asset_list = {
                new ProjectAsset ("furniture.model",
                    furniture_model.to_payload ()),
                new ProjectAsset ("opening.model",
                    opening_model.to_payload ()),
                new ProjectAsset ("switch.model", switch_model.to_payload ())
            };
            string manifest = ProjectSerializer.serialize (plan, asset_list);
            FloorPlan? loaded = null;
            ProjectAssetRef[] refs = {};
            GLib.assert_true (ProjectSerializer.deserialize (manifest,
                out loaded, out refs, out error));
            GLib.assert_true (loaded != null);
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, refs.length);
            if (loaded != null) {
                var loaded_furniture = loaded.furniture ();
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                    loaded_furniture.length);
                if (loaded_furniture.length == 1) {
                    GLib.assert_true (loaded_furniture[0].model_id
                        == furniture_model.hash);
                }
                var loaded_openings = loaded.walls.openings ();
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                    loaded_openings.length);
                if (loaded_openings.length == 1) {
                    GLib.assert_true (loaded_openings[0].model_id
                        == opening_model.hash);
                }
                var loaded_points = loaded.installation_points ();
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                    loaded_points.length);
                if (loaded_points.length == 1) {
                    GLib.assert_true (loaded_points[0].model_id
                        == switch_model.hash);
                }
            }
            // Dropping an embedded model from the manifest is rejected.
            string broken = manifest.replace (
                "\"model_id\" : \"" + opening_model.hash + "\"",
                "\"model_id\" : \"\"");
            GLib.assert_true (broken != manifest);
            // References were blanked consistently, so build a dangling
            // variant instead by removing the asset entry for the opening.
            string without_asset = manifest.replace (
                "\"hash\" : \"" + opening_model.hash + "\"",
                "\"hash\" : \"x\"");
            GLib.assert_true (without_asset != manifest);
            GLib.assert_false (ProjectSerializer.deserialize (without_asset,
                out loaded, out refs, out error));
        });

        GLib.Test.add_func ("/models/project_load_installs_missing_assets", () => {
            string? error = null;
            var model = model_definition_from_test (ModelCategory.FURNITURE,
                25.0, out error);
            GLib.assert_true (model != null);
            if (model == null || error != null) {
                return;
            }
            string directory = "";
            try {
                directory = DirUtils.make_tmp ("planly-model-project-XXXXXX");
            } catch (FileError file_error) {
                GLib.assert_true (false);
                return;
            }
            string path = Path.build_filename (directory, "room.planly");
            var plan = new FloorPlan ();
            var wall = plan.walls.add_wall (plan.walls.add_node (0.0, 0.0),
                plan.walls.add_node (4.0, 0.0), 0.2, 2.8, out error);
            GLib.assert_true (wall.length == 1);
            var item = plan.add_model_furniture (model.hash, model, 1.0, 1.0);
            GLib.assert_true (item != null);
            var store_a = new ProjectStore (Path.build_filename (directory,
                "library-a"));
            ProjectAsset[] assets = {
                new ProjectAsset ("unit.model", model.to_payload ())
            };
            GLib.assert_true (store_a.save (path, plan, assets, out error));
            string library_b = Path.build_filename (directory, "library-b");
            var store_b = new ProjectStore (library_b);
            FloorPlan? loaded = null;
            ProjectAsset[] loaded_assets = {};
            GLib.assert_true (store_b.load (path, out loaded, out loaded_assets,
                out error));
            GLib.assert_true (loaded != null);
            if (loaded != null) {
                var found = loaded.furniture ();
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ, found.length);
                if (found.length == 1) {
                    GLib.assert_true (found[0].model_id == model.hash);
                    GLib.assert_true (found[0].has_model);
                }
            }
            GLib.assert_true (FileUtils.test (Path.build_filename (library_b,
                model.hash), FileTest.EXISTS));
            GLib.assert_true (store_b.library_model (model.hash) != null);

            // A manifest referencing a model that is not embedded fails.
            string manifest = ProjectSerializer.serialize (plan, {});
            ProjectAssetRef[] refs = {};
            GLib.assert_false (ProjectSerializer.deserialize (manifest,
                out loaded, out refs, out error));
            project_remove_tree (directory);
        });

        GLib.Test.add_func ("/models/library_models_selectable", () => {
            string directory = "";
            try {
                directory = DirUtils.make_tmp ("planly-model-select-XXXXXX");
            } catch (FileError file_error) {
                GLib.assert_true (false);
            }
            if (directory.length == 0) {
                return;
            }
            string model_path = Path.build_filename (directory, "unit.obj");
            string? error;
            ModelDefinition? imported = null;
            try {
                FileUtils.set_contents (model_path, MODEL_TEST_OBJ);
                FileUtils.set_contents (Path.build_filename (directory,
                    "sample.mtl"), MODEL_TEST_MTL);
                var store = new ProjectStore (Path.build_filename (directory,
                    "library"));
                GLib.assert_true (store.import_model (model_path, "Sofa",
                    ModelCategory.FURNITURE, 350.0, out imported, out error));
                if (imported != null) {
                    var controller = new EditorController ();
                    GLib.assert_true (controller.add_imported_model (imported));
                    var model = controller.plan.model_lookup (imported.hash);
                    GLib.assert_true (model != null);
                    controller.furniture_model_id = imported.hash;
                    controller.auto_fit_furniture = false;
                    var item = controller.add_furniture_at (
                        FurnitureKind.RECTANGLE, 2.0, 2.0);
                    GLib.assert_true (item != null);
                    if (item != null) {
                        GLib.assert_true (item.model_id == imported.hash);
                    }
                }
            } catch (FileError file_error) {
                GLib.assert_true (false);
            }
            project_remove_tree (directory);
        });


        GLib.Test.add_func ("/models/library_registration_and_categories", () => {
            string? error = null;
            var furniture = model_definition_from_test (
                ModelCategory.FURNITURE, 30.0, out error);
            var door = model_definition_from_test (ModelCategory.DOOR, 90.0,
                out error);
            GLib.assert_true (furniture != null);
            GLib.assert_true (door != null);
            if (furniture == null || door == null) {
                return;
            }
            var finish = FinishDefinition.from_values ("Custom tile",
                FinishCategory.FLOOR, 0.2f, 0.3f, 0.4f, FinishPattern.TILES,
                12.5, out error);
            GLib.assert_true (finish != null);
            if (finish == null) {
                return;
            }
            var controller = new EditorController ();
            ModelDefinition[] models = { furniture, door };
            FinishDefinition[] finishes = { finish };
            controller.register_library_assets (models, finishes);
            GLib.assert_false (controller.modified);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.project_assets ().length);

            var furniture_models = controller.plan.models_for_category (
                ModelCategory.FURNITURE);
            var builtin = ModelDefinition.from_builtin (
                ModelDefinition.BUILTIN_STOOL_ID, out error);
            GLib.assert_true (builtin != null);
            bool found_furniture = false;
            bool found_builtin = false;
            foreach (var model in furniture_models) {
                if (model.hash == furniture.hash) {
                    found_furniture = true;
                }
                if (builtin != null && model.hash == builtin.hash) {
                    found_builtin = true;
                }
            }
            GLib.assert_true (found_furniture);
            GLib.assert_true (found_builtin);
            var door_models = controller.plan.models_for_category (
                ModelCategory.DOOR);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                door_models.length);
            if (door_models.length == 1) {
                GLib.assert_true (door_models[0].hash == door.hash);
            }
            var floor_finishes = controller.plan.finishes_for_category (
                FinishCategory.FLOOR);
            bool found_finish = false;
            foreach (var material in floor_finishes) {
                if (material.id == finish.hash) {
                    found_finish = true;
                    GLib.assert_true (material.label == "Custom tile");
                }
            }
            GLib.assert_true (found_finish);
        });
    }
}
