using Planly.Domain;
using Planly.Editor;
using Planly.Project;
using Planly.Rendering3D;

namespace PlanlyTests {

    private FinishDefinition? finish_definition_for_test (
        FinishCategory category = FinishCategory.FLOOR,
        out string? error, string name = "Terracotta", float red = 0.72f,
        float green = 0.38f, float blue = 0.22f,
        FinishPattern pattern = FinishPattern.TILES, double price = 31.5)
    {
        return FinishDefinition.from_values (name, category, red, green, blue,
            pattern, price, out error);
    }

    private string finish_definition_json (FinishCategory category =
        FinishCategory.WALL)
    {
        return "{\"format\":\"planly-finish\",\"format_version\":1,"
            + "\"name\":\"Linen 2\",\"category\":\"%s\",\"pattern\":\"weave\","
            .printf (FinishDefinition.category_key (category))
            + "\"color\":[0.7,0.6,0.5],\"price_per_unit\":14.25}";
    }

    public void add_finish_definition_tests ()
    {
        GLib.Test.add_func ("/finishes/definition_payload_and_library", () => {
            string? error = null;
            var finish = finish_definition_for_test (FinishCategory.FLOOR,
                out error);
            GLib.assert_true (finish != null);
            GLib.assert_true (error == null);
            if (finish == null) {
                return;
            }
            GLib.assert_true (ProjectAsset.is_valid_hash (finish.hash));
            GLib.assert_true (finish.name == "Terracotta");
            GLib.assert_true (finish.category == FinishCategory.FLOOR);
            GLib.assert_true (finish.pattern == FinishPattern.TILES);
            GLib.assert_true (doubles_close (31.5, finish.price_per_unit));
            uint8[] payload = finish.to_payload ();
            GLib.assert_true (ProjectHash.sha256_hex (payload) == finish.hash);
            var decoded = FinishDefinition.from_payload (payload, out error);
            GLib.assert_true (decoded != null);
            GLib.assert_true (error == null);
            if (decoded != null) {
                GLib.assert_true (decoded.hash == finish.hash);
                GLib.assert_true (decoded.name == finish.name);
                GLib.assert_true (decoded.category == finish.category);
                GLib.assert_true (decoded.pattern == finish.pattern);
                GLib.assert_true (doubles_close (decoded.red, finish.red, 1e-5));
                var material = decoded.to_material ();
                GLib.assert_true (material.id == finish.hash);
                GLib.assert_true (material.label == "Terracotta");
                GLib.assert_true (material.priced_per_area);
            }

            var text_definition = FinishDefinition.from_text (
                finish_definition_json (), out error);
            GLib.assert_true (text_definition != null);
            if (text_definition != null) {
                GLib.assert_true (text_definition.category
                    == FinishCategory.WALL);
                GLib.assert_true (text_definition.pattern
                    == FinishPattern.WEAVE);
                GLib.assert_true (doubles_close (14.25,
                    text_definition.price_per_unit));
            }

            string directory = DirUtils.make_tmp ("planly-finish-XXXXXX");
            string library = Path.build_filename (directory, "library");
            string finish_path = Path.build_filename (directory, "linen.finish");
            var store = new ProjectStore (library);
            FinishDefinition? imported = null;
            try {
                FileUtils.set_contents (finish_path, finish_definition_json ());
                GLib.assert_true (store.import_finish (finish_path,
                    out imported, out error));
            } catch (FileError file_error) {
                GLib.assert_true (false);
            }
            GLib.assert_true (imported != null);
            if (imported != null) {
                GLib.assert_true (FileUtils.test (
                    Path.build_filename (library, imported.hash),
                    FileTest.EXISTS));
                var listed = store.library_finishes ();
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ, listed.length);
                if (listed.length == 1) {
                    GLib.assert_true (listed[0].hash == imported.hash);
                    GLib.assert_true (listed[0].name == "Linen 2");
                }
                var loaded = store.library_finish (imported.hash);
                GLib.assert_true (loaded != null);
                // Model listing must ignore finish payloads.
                GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                    store.library_models ().length);
            }
            FinishDefinition? rejected;
            GLib.assert_false (store.import_finish (
                Path.build_filename (directory, "missing.finish"),
                out rejected, out error));
            GLib.assert_true (rejected == null);
            GLib.assert_true (error.length > 0);
            project_remove_tree (directory);
        });

        GLib.Test.add_func ("/finishes/definition_validation", () => {
            string? error = null;
            GLib.assert_true (finish_definition_for_test (
                FinishCategory.FLOOR, out error, "") == null);
            GLib.assert_true (finish_definition_for_test (
                FinishCategory.FLOOR, out error, "Bad", 1.2f) == null);
            GLib.assert_true (finish_definition_for_test (
                FinishCategory.FLOOR, out error, "Bad", 0.5f, 0.5f, 0.5f,
                FinishPattern.PLAIN, -1.0) == null);
            GLib.assert_true (finish_definition_for_test (
                (FinishCategory) 99, out error) == null);
            GLib.assert_true (FinishDefinition.from_text (
                "{\"format\":\"planly-finish\",\"format_version\":1,"
                + "\"name\":\"Bad\",\"category\":\"floor\",\"pattern\":\"weave\","
                + "\"color\":[2.0,0.0,0.0],\"price_per_unit\":1.0}",
                out error) == null);
            GLib.assert_true (FinishDefinition.from_text (
                "{\"format\":\"other\",\"format_version\":1}",
                out error) == null);
        });

        GLib.Test.add_func ("/finishes/plan_and_serializer_round_trip", () => {
            string? error = null;
            var finish = finish_definition_for_test (FinishCategory.WALL,
                out error, "Custom Sage", 0.40f, 0.55f, 0.38f,
                FinishPattern.STRIPES, 19.5);
            GLib.assert_true (finish != null);
            if (finish == null) {
                return;
            }
            var plan = new FloorPlan ();
            var graph = plan.walls;
            var n0 = graph.add_node (0.0, 0.0);
            var n1 = graph.add_node (3.0, 0.0);
            string? wall_error = null;
            graph.add_wall (n0, n1, 0.2, 2.5, out wall_error);
            GLib.assert_true (wall_error == null);
            plan.register_custom_finish (finish.to_material ());
            plan.wall_material_id = finish.hash;
            GLib.assert_true (plan.wall_material_id == finish.hash);
            GLib.assert_true (plan.wall_material.pattern
                == FinishPattern.STRIPES);
            GLib.assert_true (plan.is_finish_valid (finish.hash,
                FinishCategory.WALL));
            GLib.assert_false (plan.is_finish_valid (finish.hash,
                FinishCategory.FLOOR));
            plan.floor_material_id = finish.hash;
            GLib.assert_true (plan.floor_material_id == "oak");
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                plan.finishes_for_category (FinishCategory.WALL).length - 6);

            var item_asset = new ProjectAsset ("custom.finish",
                finish.to_payload ());
            string manifest = ProjectSerializer.serialize (plan,
                new ProjectAsset[] { item_asset });
            FloorPlan? loaded;
            ProjectAssetRef[] refs;
            GLib.assert_true (ProjectSerializer.deserialize (manifest,
                out loaded, out refs, out error));
            GLib.assert_true (loaded != null);
            GLib.assert_true (error.length == 0);
            if (loaded != null) {
                GLib.assert_true (loaded.wall_material_id == finish.hash);
                GLib.assert_true (loaded.wall_material.label == "Custom Sage");
                GLib.assert_true (loaded.wall_material.pattern
                    == FinishPattern.STRIPES);
                GLib.assert_true (doubles_close (19.5,
                    loaded.wall_material.price_per_unit));
                GLib.assert_true (loaded.is_finish_valid (finish.hash,
                    FinishCategory.WALL));
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                    refs.length);
            }

            // A manifest that uses a custom material id without defining it
            // must be rejected as dangling.
            string broken = manifest.replace (
                "\"wall_material_id\" : \"" + finish.hash + "\"",
                "\"wall_material_id\" : \"" + string.nfill (64, 'e') + "\"");
            GLib.assert_false (ProjectSerializer.deserialize (broken,
                out loaded, out refs, out error));

            // The scene resolves the custom material colour and pattern.
            var scene = SceneBuilder.build (plan);
            ScenePart? wall_part = null;
            foreach (var part in scene.parts ()) {
                if (part.kind == ScenePartKind.WALL) {
                    wall_part = part;
                    break;
                }
            }
            GLib.assert_true (wall_part != null);
            if (wall_part != null) {
                GLib.assert_true (wall_part.pattern == FinishPattern.STRIPES);
                GLib.assert_true (Math.fabsf (wall_part.color.x
                    - Math.powf (0.40f, 2.2f)) < 1e-4f);
            }
        });

        GLib.Test.add_func ("/finishes/controller_import_sets_material", () => {
            string? error = null;
            var finish = finish_definition_for_test (FinishCategory.FLOOR,
                out error, "Custom Floor", 0.5f, 0.4f, 0.3f,
                FinishPattern.PLAIN, 22.0);
            GLib.assert_true (finish != null);
            if (finish == null) {
                return;
            }
            var controller = new EditorController ();
            GLib.assert_true (controller.add_imported_finish (finish));
            GLib.assert_true (controller.modified);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.project_assets ().length);
            GLib.assert_true (controller.project_assets ()[0].hash
                == finish.hash);
            GLib.assert_true (controller.set_floor_material (finish.hash));
            GLib.assert_true (controller.plan.floor_material_id == finish.hash);
            GLib.assert_true (doubles_close (22.0,
                controller.plan.floor_price_per_square_meter));
            GLib.assert_false (controller.set_wall_material (finish.hash));

            // Controller loading the project registers the finish payload
            // from its embedded asset even if the catalogue is empty.
            var reloaded = new EditorController ();
            reloaded.load_plan (controller.plan, controller.project_assets ());
            GLib.assert_true (reloaded.plan.floor_material_id == finish.hash);
            GLib.assert_true (reloaded.plan.floor_material.label
                == "Custom Floor");
        });
    }
}
