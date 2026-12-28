using Planly.Domain;
using Planly.Geometry;
using Planly.Rendering3D;

namespace PlanlyTests {

    private double scene_mesh_surface_area (MeshData mesh)
    {
        double total = 0.0;
        for (int index = 0; index + 2 < mesh.index_count; index += 3) {
            var a = mesh.position_at ((int) mesh.index_at (index));
            var b = mesh.position_at ((int) mesh.index_at (index + 1));
            var c = mesh.position_at ((int) mesh.index_at (index + 2));
            total += b.subtract (a).cross (c.subtract (a)).length () * 0.5;
        }
        return total;
    }

    private void scene_assert_mesh_winds_outwards (MeshData mesh)
    {
        GLib.assert_cmpint (mesh.index_count % 3, GLib.CompareOperator.EQ, 0);
        for (int index = 0; index + 2 < mesh.index_count; index += 3) {
            uint first = mesh.index_at (index);
            uint second = mesh.index_at (index + 1);
            uint third = mesh.index_at (index + 2);
            var a = mesh.position_at ((int) first);
            var b = mesh.position_at ((int) second);
            var c = mesh.position_at ((int) third);
            var computed = b.subtract (a).cross (c.subtract (a));
            var stored = mesh.normal_at ((int) first);
            if (computed.length () <= 1e-6f) {
                continue;
            }
            GLib.assert_true (floats_close_f (1.0f, stored.length ()));
            GLib.assert_true (computed.dot (stored) > 0.0f);
        }
    }

    private ScenePart? scene_part_for (SceneModel model, ScenePartKind kind,
        uint source_id)
    {
        foreach (var part in model.parts ()) {
            if (part.kind == kind && part.source_id == source_id) {
                return part;
            }
        }
        return null;
    }

    private int scene_part_count (SceneModel model, ScenePartKind kind)
    {
        int count = 0;
        foreach (var part in model.parts ()) {
            if (part.kind == kind) {
                count++;
            }
        }
        return count;
    }

    public void add_scene_builder_tests ()
    {
        GLib.Test.add_func ("/geometry/polygon_mesh_square_prism", () => {
            PlanPoint[] square = {
                { 0.0, 0.0 },
                { 2.0, 0.0 },
                { 2.0, 2.0 },
                { 0.0, 2.0 }
            };
            var mesh = PolygonMesh.extrude (square, 0.0f, 2.0f);
            GLib.assert_cmpint (24, GLib.CompareOperator.EQ,
                mesh.vertex_count);
            GLib.assert_cmpint (12, GLib.CompareOperator.EQ,
                mesh.triangle_count);
            Vec3 minimum;
            Vec3 maximum;
            mesh.bounds (out minimum, out maximum);
            assert_vec3_close (Vec3 (0.0f, 0.0f, 0.0f), minimum);
            assert_vec3_close (Vec3 (2.0f, 2.0f, 2.0f), maximum);
            GLib.assert_true (floats_close_f (24.0f,
                (float) scene_mesh_surface_area (mesh), 1e-3f));
            scene_assert_mesh_winds_outwards (mesh);
        });

        GLib.Test.add_func ("/geometry/polygon_mesh_concave_l_shape", () => {
            PlanPoint[] polygon = {
                { -1.0, -1.0 },
                { 1.0, -1.0 },
                { 1.0, 0.0 },
                { 0.0, 0.0 },
                { 0.0, 1.0 },
                { -1.0, 1.0 }
            };
            var mesh = PolygonMesh.extrude (polygon, 0.0f, 1.0f);
            // 6 vertices -> 4 cap triangles per side and 12 side triangles.
            GLib.assert_cmpint (20, GLib.CompareOperator.EQ,
                mesh.triangle_count);
            Vec3 minimum;
            Vec3 maximum;
            mesh.bounds (out minimum, out maximum);
            assert_vec3_close (Vec3 (-1.0f, 0.0f, -1.0f), minimum);
            assert_vec3_close (Vec3 (1.0f, 1.0f, 1.0f), maximum);
            // Caps cover 2 * 3 m^2 and the 8 m perimeter adds 8 m^2 of walls.
            GLib.assert_true (floats_close_f (14.0f,
                (float) scene_mesh_surface_area (mesh), 1e-3f));
            scene_assert_mesh_winds_outwards (mesh);
        });

        GLib.Test.add_func ("/geometry/polygon_mesh_clockwise_and_degenerate", () => {
            PlanPoint[] clockwise = {
                { 0.0, 2.0 },
                { 0.0, 0.0 },
                { 1.0, 0.0 },
                { 2.0, 0.0 },
                { 2.0, 2.0 }
            };
            var mesh = PolygonMesh.extrude (clockwise, 0.0f, 1.0f);
            GLib.assert_cmpint (12, GLib.CompareOperator.EQ,
                mesh.triangle_count);
            scene_assert_mesh_winds_outwards (mesh);

            var empty = PolygonMesh.extrude (new PlanPoint[0], 0.0f, 1.0f);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                empty.triangle_count);
            PlanPoint[] line = { { 0.0, 0.0 }, { 1.0, 0.0 }, { 2.0, 0.0 } };
            var flat = PolygonMesh.extrude (line, 0.0f, 1.0f);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                flat.triangle_count);
            var zero_height = PolygonMesh.extrude (clockwise, 0.0f, 0.0f);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                zero_height.triangle_count);
        });

        GLib.Test.add_func ("/scene/empty_plan", () => {
            var model = SceneBuilder.build (new FloorPlan ());
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, model.part_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                model.triangle_count ());
            Vec3 minimum;
            Vec3 maximum;
            GLib.assert_false (model.bounds (out minimum, out maximum));
        });

        GLib.Test.add_func ("/scene/room_walls_openings_column_furniture", () => {
            var plan = new FloorPlan ();
            string? error = null;
            var graph = plan.walls;
            var n0 = graph.add_node (0.0, 0.0);
            var n1 = graph.add_node (4.0, 0.0);
            var n2 = graph.add_node (4.0, 3.0);
            var n3 = graph.add_node (0.0, 3.0);
            var bottom = graph.add_wall (n0, n1, 0.2, 2.5, out error);
            GLib.assert_true (error == null);
            var right = graph.add_wall (n1, n2, 0.2, 2.5, out error);
            GLib.assert_true (error == null);
            var top = graph.add_wall (n2, n3, 0.2, 2.5, out error);
            GLib.assert_true (error == null);
            var left = graph.add_wall (n3, n0, 0.2, 2.5, out error);
            GLib.assert_true (error == null);
            var door = graph.add_opening (bottom[0], OpeningKind.DOOR, 2.0,
                0.9, 2.1, 0.0, out error);
            GLib.assert_true (door != null);
            var window = graph.add_opening (right[0], OpeningKind.WINDOW, 1.5,
                1.2, 1.2, 0.9, out error);
            GLib.assert_true (window != null);
            var column = plan.add_column (1.0, 1.0, 0.3, 0.3, 2.5);
            var rectangle = plan.add_furniture_with_dimensions (
                FurnitureKind.RECTANGLE, 2.0, 1.5, 1.2, 0.6);
            var polygon = plan.add_furniture_with_dimensions (
                FurnitureKind.POLYGON, 3.0, 2.0, 1.0, 0.8);
            var painting = plan.add_furniture_with_dimensions (
                FurnitureKind.PAINTING, 2.0, 0.15, 0.8, 0.04);
            var shelf = plan.add_furniture_with_dimensions (
                FurnitureKind.SHELF, 0.8, 1.5, 0.9, 0.25);

            var model = SceneBuilder.build (plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                scene_part_count (model, ScenePartKind.FLOOR));
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ,
                scene_part_count (model, ScenePartKind.WALL));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                scene_part_count (model, ScenePartKind.DOOR));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                scene_part_count (model, ScenePartKind.WINDOW));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                scene_part_count (model, ScenePartKind.COLUMN));
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ,
                scene_part_count (model, ScenePartKind.FURNITURE));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                scene_part_count (model, ScenePartKind.SUN_PATCH));
            GLib.assert_cmpint (13, GLib.CompareOperator.EQ, model.part_count);
            GLib.assert_true (model.triangle_count () > 100);
            foreach (var part in model.parts ()) {
                scene_assert_mesh_winds_outwards (part.mesh);
            }

            var floor = scene_part_for (model, ScenePartKind.FLOOR, 0);
            GLib.assert_true (floor != null);
            if (floor != null) {
                Vec3 minimum;
                Vec3 maximum;
                floor.mesh.bounds (out minimum, out maximum);
                assert_vec3_close (
                    Vec3 (0.0f, -SceneBuilder.FLOOR_THICKNESS, 0.0f), minimum);
                assert_vec3_close (Vec3 (4.0f, 0.0f, 3.0f), maximum);
                GLib.assert_cmpint (12, GLib.CompareOperator.EQ,
                    floor.mesh.triangle_count);
            }

            var bottom_wall = scene_part_for (model, ScenePartKind.WALL,
                bottom[0].id);
            GLib.assert_true (bottom_wall != null);
            if (bottom_wall != null) {
                // The doorway splits the wall into two piers plus a lintel.
                GLib.assert_cmpint (36, GLib.CompareOperator.EQ,
                    bottom_wall.mesh.triangle_count);
            }
            var right_wall = scene_part_for (model, ScenePartKind.WALL,
                right[0].id);
            GLib.assert_true (right_wall != null);
            if (right_wall != null) {
                // The window adds a sill and a lintel around the opening.
                GLib.assert_cmpint (48, GLib.CompareOperator.EQ,
                    right_wall.mesh.triangle_count);
            }
            var top_wall = scene_part_for (model, ScenePartKind.WALL, top[0].id);
            GLib.assert_true (top_wall != null);
            if (top_wall != null) {
                GLib.assert_cmpint (12, GLib.CompareOperator.EQ,
                    top_wall.mesh.triangle_count);
            }
            var left_wall = scene_part_for (model, ScenePartKind.WALL,
                left[0].id);
            GLib.assert_true (left_wall != null);

            var door_part = scene_part_for (model, ScenePartKind.DOOR, door.id);
            GLib.assert_true (door_part != null);
            if (door_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                door_part.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (minimum.y >= -1e-4f);
                GLib.assert_true (maximum.y <= 2.1f);
                GLib.assert_true (maximum.y > 2.0f);
                GLib.assert_true (Math.fabsf (minimum.x - 1.55f) < 0.05f);
                GLib.assert_true (Math.fabsf (maximum.x - 2.45f) < 0.05f);
            }
            var window_part = scene_part_for (model, ScenePartKind.WINDOW,
                window.id);
            GLib.assert_true (window_part != null);
            if (window_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                window_part.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (Math.fabsf (minimum.y - 0.9f) < 0.01f);
                GLib.assert_true (Math.fabsf (maximum.y - 2.04f) < 0.02f);
            }

            var column_part = scene_part_for (model, ScenePartKind.COLUMN,
                column.id);
            GLib.assert_true (column_part != null);
            if (column_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                column_part.mesh.bounds (out minimum, out maximum);
                assert_vec3_close (Vec3 (0.85f, 0.0f, 0.85f), minimum);
                assert_vec3_close (Vec3 (1.15f, 2.5f, 1.15f), maximum);
            }

            scene_assert_furniture_bounds (model, rectangle.id, 0.0f, 0.75f);
            scene_assert_furniture_bounds (model, polygon.id, 0.0f, 0.85f);
            scene_assert_furniture_bounds (model, painting.id, 1.10f, 1.70f);
            scene_assert_furniture_bounds (model, shelf.id, 0.0f, 1.60f);

            Vec3 minimum;
            Vec3 maximum;
            GLib.assert_true (model.bounds (out minimum, out maximum));
            assert_vec3_close (Vec3 (-0.1f, -SceneBuilder.FLOOR_THICKNESS, -0.1f),
                minimum);
            assert_vec3_close (Vec3 (4.1f, 2.5f, 3.1f), maximum);
        });

        GLib.Test.add_func ("/scene/part_picker_selects_nearest_object", () => {
            var plan = new FloorPlan ();
            string? error = null;
            var graph = plan.walls;
            var n0 = graph.add_node (0.0, 0.0);
            var n1 = graph.add_node (4.0, 0.0);
            var n2 = graph.add_node (4.0, 3.0);
            var n3 = graph.add_node (0.0, 3.0);
            var bottom = graph.add_wall (n0, n1, 0.2, 2.5, out error);
            graph.add_wall (n1, n2, 0.2, 2.5, out error);
            graph.add_wall (n2, n3, 0.2, 2.5, out error);
            graph.add_wall (n3, n0, 0.2, 2.5, out error);
            var door = graph.add_opening (bottom[0], OpeningKind.DOOR, 2.0,
                0.9, 2.1, 0.0, out error);
            GLib.assert_true (door != null);
            var item = plan.add_furniture_with_dimensions (
                FurnitureKind.RECTANGLE, 2.0, 1.5, 1.2, 0.6);
            plan.skirting_enabled = true;
            var model = SceneBuilder.build (plan);

            ScenePartKind kind;
            uint source_id;
            // Straight down over the piece selects its top face, ignoring
            // the floor and any skirting or ceiling sun patches.
            var floor_ray = new Ray (Vec3 (2.0f, 5.0f, 1.5f),
                Vec3 (0.0f, -1.0f, 0.0f));
            GLib.assert_true (ScenePicker.pick (model, floor_ray, out kind,
                out source_id));
            GLib.assert_true (kind == ScenePartKind.FURNITURE);
            GLib.assert_cmpuint (item.id, GLib.CompareOperator.EQ, source_id);

            // Through the doorway the door panel is in front of the wall.
            var door_ray = new Ray (Vec3 (2.0f, 1.0f, -5.0f),
                Vec3 (0.0f, 0.0f, 1.0f));
            GLib.assert_true (ScenePicker.pick (model, door_ray, out kind,
                out source_id));
            GLib.assert_true (kind == ScenePartKind.DOOR);
            if (door != null) {
                GLib.assert_cmpuint (door.id, GLib.CompareOperator.EQ,
                    source_id);
            }

            // A solid part of the bottom wall selects the wall itself.
            var wall_ray = new Ray (Vec3 (0.5f, 1.0f, -5.0f),
                Vec3 (0.0f, 0.0f, 1.0f));
            GLib.assert_true (ScenePicker.pick (model, wall_ray, out kind,
                out source_id));
            GLib.assert_true (kind == ScenePartKind.WALL);
            GLib.assert_cmpuint (bottom[0].id, GLib.CompareOperator.EQ,
                source_id);

            // Rays that only meet the floor select nothing.
            var empty_ray = new Ray (Vec3 (3.5f, 5.0f, 2.5f),
                Vec3 (0.0f, -1.0f, 0.0f));
            GLib.assert_false (ScenePicker.pick (model, empty_ray, out kind,
                out source_id));

            // Trims and sunlight patches are not selectable objects.
            GLib.assert_false (ScenePicker.is_selectable (
                ScenePartKind.SKIRTING));
            GLib.assert_false (ScenePicker.is_selectable (
                ScenePartKind.SUN_PATCH));
            GLib.assert_true (ScenePicker.is_selectable (
                ScenePartKind.WINDOW));
            GLib.assert_true (plan.wall_by_id (bottom[0].id) == bottom[0]);
            GLib.assert_true (plan.opening_by_id (door.id) == door);
            var column = plan.add_column (1.0, 1.0, 0.3, 0.3, 2.5);
            GLib.assert_true (plan.column_by_id (column.id) == column);
            GLib.assert_true (plan.column_by_id (column.id + 100) == null);
        });

        GLib.Test.add_func ("/scene/route_draft_preview_overlay", () => {
            var plan = new FloorPlan ();
            string? error = null;
            var graph = plan.walls;
            var n0 = graph.add_node (0.0, 0.0);
            var n1 = graph.add_node (4.0, 0.0);
            graph.add_wall (n0, n1, 0.2, 2.5, out error);
            var base_model = SceneBuilder.build (plan);
            int base_parts = base_model.part_count;
            var base_bounds_min = Vec3.zero ();
            var base_bounds_max = Vec3.zero ();
            GLib.assert_true (base_model.bounds (out base_bounds_min,
                out base_bounds_max));

            InstallationVertex[] single = {
                InstallationVertex () { x = 1.0, y = 2.0, height = 2.5 }
            };
            var one_model = SceneBuilder.with_route_draft (base_model, single,
                InstallationSystem.ELECTRICAL);
            GLib.assert_cmpint (base_parts + 1, GLib.CompareOperator.EQ,
                one_model.part_count);
            var marker = scene_part_for (one_model,
                ScenePartKind.INSTALLATION_ROUTE, 0);
            GLib.assert_true (marker != null);
            if (marker != null) {
                GLib.assert_true (marker.unlit);
                Vec3 minimum;
                Vec3 maximum;
                marker.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (minimum.x < 1.0f && maximum.x > 1.0f);
                GLib.assert_true (minimum.y < 2.5f && maximum.y > 2.5f);
                GLib.assert_true (minimum.z < 2.0f && maximum.z > 2.0f);
            }

            InstallationVertex[] route = {
                InstallationVertex () { x = 1.0, y = 1.0, height = 1.0 },
                InstallationVertex () { x = 3.0, y = 1.0, height = 1.0 },
                InstallationVertex () { x = 3.0, y = 2.0, height = 2.0 }
            };
            var draft_model = SceneBuilder.with_route_draft (base_model, route,
                InstallationSystem.PLUMBING);
            var draft = scene_part_for (draft_model,
                ScenePartKind.INSTALLATION_ROUTE, 0);
            GLib.assert_true (draft != null);
            if (draft != null) {
                Vec3 minimum;
                Vec3 maximum;
                draft.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (minimum.x <= 1.0f && maximum.x >= 3.0f);
                GLib.assert_true (minimum.y <= 1.0f && maximum.y >= 2.0f);
                GLib.assert_true (minimum.z <= 1.0f && maximum.z >= 2.0f);
                GLib.assert_true (draft.mesh.triangle_count > 0);
            }

            var cleared = SceneBuilder.with_route_draft (base_model,
                new InstallationVertex[0], InstallationSystem.ELECTRICAL);
            GLib.assert_cmpint (base_parts, GLib.CompareOperator.EQ,
                cleared.part_count);
            GLib.assert_true (scene_part_for (cleared,
                ScenePartKind.INSTALLATION_ROUTE, 0) == null);
        });

        GLib.Test.add_func ("/scene/rotated_furniture_footprint", () => {
            var plan = new FloorPlan ();
            var item = plan.add_furniture_with_dimensions (
                FurnitureKind.RECTANGLE, 0.0, 0.0, 2.0, 1.0);
            plan.rotate_furniture (item, 90.0);
            var model = SceneBuilder.build (plan);
            var part = scene_part_for (model, ScenePartKind.FURNITURE, item.id);
            GLib.assert_true (part != null);
            if (part != null) {
                Vec3 minimum;
                Vec3 maximum;
                part.mesh.bounds (out minimum, out maximum);
                // A quarter turn swaps width and depth in the plan.
                GLib.assert_true (Math.fabsf (minimum.x + 0.5f) < 0.01f);
                GLib.assert_true (Math.fabsf (maximum.x - 0.5f) < 0.01f);
                GLib.assert_true (Math.fabsf (minimum.z + 1.0f) < 0.01f);
                GLib.assert_true (Math.fabsf (maximum.z - 1.0f) < 0.01f);
                GLib.assert_true (Math.fabsf (maximum.y - 0.75f) < 0.01f);
            }
        });
    }

    private void scene_assert_furniture_bounds (SceneModel model,
        uint furniture_id, float minimum_y, float maximum_y)
    {
        var part = scene_part_for (model, ScenePartKind.FURNITURE, furniture_id);
        GLib.assert_true (part != null);
        if (part == null) {
            return;
        }
        Vec3 minimum;
        Vec3 maximum;
        part.mesh.bounds (out minimum, out maximum);
        GLib.assert_true (floats_close_f (minimum_y, minimum.y, 0.01f));
        GLib.assert_true (floats_close_f (maximum_y, maximum.y, 0.01f));
    }
}
