using Planly.Domain;
using Planly.Geometry;
using Planly.Editor;
using Planly.Rendering3D;
using Planly.Project;

namespace PlanlyTests {

    private FloorPlan material_square_plan ()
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
        graph.add_opening (bottom[0], OpeningKind.DOOR, 2.0, 0.9, 2.1,
            0.0, out error);
        GLib.assert_true (error == null);
        return plan;
    }

    private ScenePart? material_scene_part (SceneModel model,
        ScenePartKind kind, uint source_id)
    {
        foreach (var part in model.parts ()) {
            if (part.kind == kind && part.source_id == source_id) {
                return part;
            }
        }
        return null;
    }

    public void add_material_tests ()
    {
        GLib.Test.add_func ("/materials/catalog_categories_and_defaults", () => {
            foreach (var category in new FinishCategory[] {
                FinishCategory.FLOOR, FinishCategory.WALL,
                FinishCategory.SKIRTING, FinishCategory.CROWN }) {
                var materials = FinishCatalog.for_category (category);
                GLib.assert_true (materials.length >= 2);
                foreach (var material in materials) {
                    GLib.assert_true (material.category == category);
                    GLib.assert_true (material.id.length > 0);
                    GLib.assert_true (material.price_per_unit >= 0.0);
                }
                string default_id = FinishCatalog.default_id (category);
                GLib.assert_true (FinishCatalog.is_valid_for (default_id,
                    category));
                GLib.assert_true (FinishCatalog.is_valid_for ("paint_white",
                    FinishCategory.FLOOR) == false);
                GLib.assert_true (FinishCatalog.lookup ("nope") == null);
            }
            GLib.assert_true (FinishCatalog.material_or_default ("",
                FinishCategory.FLOOR).id == "oak");
            GLib.assert_true (new FloorPlan ().floor_material_id == "oak");
            GLib.assert_true (new FloorPlan ().wall_material_id == "paint_white");
        });

        GLib.Test.add_func ("/materials/floor_plan_clamps_and_validates", () => {
            var plan = new FloorPlan ();
            plan.floor_material_id = "marble";
            GLib.assert_true (plan.floor_material_id == "marble");
            GLib.assert_true (plan.floor_material.id == "marble");
            plan.floor_material_id = "paint_white";
            GLib.assert_true (plan.floor_material_id == "marble");
            plan.skirting_material_id = "skirting_oak";
            GLib.assert_true (plan.skirting_material.id == "skirting_oak");
            plan.skirting_material_id = "oak";
            GLib.assert_true (plan.skirting_material_id == "skirting_oak");
            plan.skirting_height = 99.0;
            GLib.assert_true (doubles_close (0.5, plan.skirting_height));
            plan.crown_height = 0.001;
            GLib.assert_true (doubles_close (0.02, plan.crown_height));
            plan.skirting_price_per_meter = -4.0;
            GLib.assert_true (doubles_close (0.0, plan.skirting_price_per_meter));
            plan.sun_hour = -1.0;
            GLib.assert_true (doubles_close (0.0, plan.sun_hour));
            plan.sun_hour = 99.0;
            GLib.assert_true (doubles_close (24.0, plan.sun_hour));
        });

        GLib.Test.add_func ("/materials/cost_estimator_trims", () => {
            var plan = material_square_plan ();
            GLib.assert_true (doubles_close (26.2,
                CostEstimator.skirting_length (plan)));
            GLib.assert_true (doubles_close (28.0,
                CostEstimator.crown_length (plan)));
            plan.skirting_enabled = true;
            plan.skirting_price_per_meter = 7.5;
            plan.crown_enabled = true;
            plan.crown_price_per_meter = 4.0;
            var estimate = CostEstimator.estimate (plan);
            GLib.assert_true (doubles_close (26.2, estimate.skirting_length));
            GLib.assert_true (doubles_close (196.5, estimate.skirting_total));
            GLib.assert_true (doubles_close (28.0, estimate.crown_length));
            GLib.assert_true (doubles_close (112.0, estimate.crown_total));
            GLib.assert_true (doubles_close (308.5, estimate.total));

            plan.skirting_enabled = false;
            plan.crown_enabled = false;
            estimate = CostEstimator.estimate (plan);
            GLib.assert_true (doubles_close (0.0, estimate.skirting_total));
            GLib.assert_true (doubles_close (0.0, estimate.crown_total));
            GLib.assert_true (doubles_close (0.0, estimate.total));
        });

        GLib.Test.add_func ("/materials/controller_changes_materials_and_trims", () => {
            var controller = new EditorController ();
            GLib.assert_true (controller.set_floor_material ("marble"));
            GLib.assert_true (controller.plan.floor_material_id == "marble");
            GLib.assert_true (doubles_close (65.0,
                controller.plan.floor_price_per_square_meter));
            GLib.assert_false (controller.set_floor_material ("paint_white"));
            GLib.assert_true (controller.set_wall_material ("paint_sage"));
            GLib.assert_true (doubles_close (7.0,
                controller.plan.wall_price_per_square_meter));
            GLib.assert_true (controller.set_skirting_enabled (true));
            GLib.assert_true (controller.plan.skirting_enabled);
            GLib.assert_true (doubles_close (6.0,
                controller.plan.skirting_price_per_meter));
            GLib.assert_true (controller.set_skirting_material ("skirting_oak"));
            GLib.assert_true (doubles_close (9.0,
                controller.plan.skirting_price_per_meter));
            controller.set_skirting_height (0.12);
            GLib.assert_true (doubles_close (0.12,
                controller.plan.skirting_height));
            GLib.assert_true (controller.set_crown_enabled (true));
            GLib.assert_true (doubles_close (5.0,
                controller.plan.crown_price_per_meter));
            GLib.assert_true (controller.set_crown_material ("crown_oak"));
            controller.set_crown_height (0.08);
            controller.set_sun_hour (17.5);
            GLib.assert_true (doubles_close (17.5, controller.plan.sun_hour));
            GLib.assert_true (controller.modified);
        });

        GLib.Test.add_func ("/materials/scene_uses_finish_and_trims", () => {
            var plan = material_square_plan ();
            plan.floor_material_id = "marble";
            plan.wall_material_id = "wallpaper_stripes";
            var model = SceneBuilder.build (plan);
            var floor = material_scene_part (model, ScenePartKind.FLOOR, 0);
            GLib.assert_true (floor != null);
            if (floor != null) {
                GLib.assert_true (floor.pattern == FinishPattern.MARBLE);
                GLib.assert_true (Math.fabsf (floor.color.x
                    - Math.powf (0.88f, 2.2f)) < 1e-4f);
            }
            var wall = material_scene_part (model, ScenePartKind.WALL, 1);
            GLib.assert_true (wall != null);
            if (wall != null) {
                GLib.assert_true (wall.pattern == FinishPattern.STRIPES);
            }
            foreach (var part in model.parts ()) {
                GLib.assert_true (part.kind != ScenePartKind.SKIRTING);
                GLib.assert_true (part.kind != ScenePartKind.CROWN);
            }

            plan.skirting_enabled = true;
            plan.crown_enabled = true;
            model = SceneBuilder.build (plan);
            int skirting_count = 0;
            int crown_count = 0;
            foreach (var part in model.parts ()) {
                if (part.kind == ScenePartKind.SKIRTING) {
                    skirting_count++;
                } else if (part.kind == ScenePartKind.CROWN) {
                    crown_count++;
                }
            }
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, skirting_count);
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, crown_count);
            var skirting = material_scene_part (model,
                ScenePartKind.SKIRTING, 2);
            GLib.assert_true (skirting != null);
            if (skirting != null) {
                Vec3 minimum;
                Vec3 maximum;
                skirting.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (minimum.y >= -1e-4f);
                GLib.assert_true (Math.fabsf (maximum.y - 0.08f) < 0.01f);
            }
            var crown = material_scene_part (model, ScenePartKind.CROWN, 2);
            GLib.assert_true (crown != null);
            if (crown != null) {
                Vec3 minimum;
                Vec3 maximum;
                crown.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (Math.fabsf (minimum.y - 2.44f) < 0.01f);
                GLib.assert_true (Math.fabsf (maximum.y - 2.5f) < 0.01f);
            }
        });

        GLib.Test.add_func ("/materials/serializer_round_trip", () => {
            var plan = material_square_plan ();
            plan.floor_material_id = "walnut";
            plan.floor_price_per_square_meter = 43.0;
            plan.wall_material_id = "wallpaper_linen";
            plan.wall_price_per_square_meter = 17.0;
            plan.skirting_enabled = true;
            plan.skirting_material_id = "skirting_oak";
            plan.skirting_height = 0.11;
            plan.skirting_price_per_meter = 9.5;
            plan.crown_enabled = true;
            plan.crown_material_id = "crown_oak";
            plan.crown_height = 0.07;
            plan.crown_price_per_meter = 8.5;
            plan.sun_hour = 16.25;
            string manifest = ProjectSerializer.serialize (plan, {});
            FloorPlan? loaded = null;
            ProjectAssetRef[] refs = {};
            string error = "";
            GLib.assert_true (ProjectSerializer.deserialize (manifest,
                out loaded, out refs, out error));
            GLib.assert_true (loaded != null);
            if (loaded != null) {
                GLib.assert_true (loaded.floor_material_id == "walnut");
                GLib.assert_true (loaded.wall_material_id
                    == "wallpaper_linen");
                GLib.assert_true (loaded.skirting_enabled);
                GLib.assert_true (loaded.skirting_material_id
                    == "skirting_oak");
                GLib.assert_true (doubles_close (0.11,
                    loaded.skirting_height));
                GLib.assert_true (doubles_close (9.5,
                    loaded.skirting_price_per_meter));
                GLib.assert_true (loaded.crown_enabled);
                GLib.assert_true (loaded.crown_material_id == "crown_oak");
                GLib.assert_true (doubles_close (0.07, loaded.crown_height));
                GLib.assert_true (doubles_close (8.5,
                    loaded.crown_price_per_meter));
                GLib.assert_true (doubles_close (16.25, loaded.sun_hour));
            }

            string bad = manifest.replace ("\"floor_material_id\" : \"walnut\"",
                "\"floor_material_id\" : \"nope\"");
            GLib.assert_true (bad != manifest);
            GLib.assert_false (ProjectSerializer.deserialize (bad,
                out loaded, out refs, out error));
            GLib.assert_true (error.length > 0);
        });

        GLib.Test.add_func ("/materials/units_price_per_length_format", () => {
            var metric = new Units (UnitSystem.METRIC);
            GLib.assert_true (metric.format_price_per_length (9.5)
                == "9.50 €/m");
            var imperial = new Units (UnitSystem.IMPERIAL);
            GLib.assert_true (imperial.format_price_per_length (9.5)
                .contains ("€/ft"));
        });
    }
}
