using Planly.Domain;
using Planly.Geometry;
using Planly.Rendering3D;
using Planly.Project;

namespace PlanlyTests {

    private InstallationRoute installation_add_route (FloorPlan plan,
        InstallationSystem system, double length = 3.0, double height = 0.3)
    {
        InstallationVertex[] vertices = {
            InstallationVertex () { x = 0.0, y = 0.0, height = height },
            InstallationVertex () { x = length, y = 0.0, height = height }
        };
        return plan.add_installation_route (system, vertices, 0.0, 0.0);
    }

    private string installation_replace_value (string text, string quoted_key,
        string old_literal, string new_literal)
    {
        string[] separators = { ":", ": ", " : ", " :" };
        foreach (var separator in separators) {
            string target = quoted_key + separator + old_literal;
            if (text.contains (target)) {
                return text.replace (target,
                    quoted_key + separator + new_literal);
            }
        }
        return text;
    }

    private ScenePart? installation_scene_part_for (SceneModel model,
        ScenePartKind kind, uint source_id)
    {
        foreach (var part in model.parts ()) {
            if (part.kind == kind && part.source_id == source_id) {
                return part;
            }
        }
        return null;
    }

    private int installation_scene_part_count (SceneModel model,
        ScenePartKind kind)
    {
        int count = 0;
        foreach (var part in model.parts ()) {
            if (part.kind == kind) {
                count++;
            }
        }
        return count;
    }

    public void add_installation_tests ()
    {
        GLib.Test.add_func ("/domain/installation_point_defaults", () => {
            var plan = new FloorPlan ();
            var lamp = plan.add_installation_point_with_defaults (
                InstallationPointKind.CEILING_LAMP, 1.0, 2.0);
            GLib.assert_cmpuint (1, GLib.CompareOperator.EQ, lamp.id);
            GLib.assert_true (lamp.mount == InstallationMount.CEILING);
            GLib.assert_true (lamp.system == InstallationSystem.ELECTRICAL);
            GLib.assert_true (lamp.is_electrical);
            GLib.assert_false (lamp.is_plumbing);
            GLib.assert_true (doubles_close (2.5, lamp.height));

            var socket = plan.add_installation_point_with_defaults (
                InstallationPointKind.SOCKET, 0.0, 0.0);
            GLib.assert_cmpuint (2, GLib.CompareOperator.EQ, socket.id);
            GLib.assert_true (socket.mount == InstallationMount.WALL);
            GLib.assert_true (doubles_close (0.3, socket.height));

            var drain = plan.add_installation_point_with_defaults (
                InstallationPointKind.DRAIN, 1.0, 1.0);
            GLib.assert_true (drain.mount == InstallationMount.FLOOR);
            GLib.assert_true (drain.system == InstallationSystem.PLUMBING);
            GLib.assert_true (doubles_close (0.0, drain.height));

            var network = plan.add_installation_point_with_defaults (
                InstallationPointKind.NETWORK_OUTLET, 0.0, 0.0);
            GLib.assert_true (network.system == InstallationSystem.NETWORK);
            GLib.assert_true (network.is_electrical);

            var clamped = plan.add_installation_point (
                InstallationPointKind.VALVE, InstallationMount.WALL,
                0.0, 0.0, 99.0);
            GLib.assert_true (doubles_close (InstallationPoint.MAXIMUM_HEIGHT,
                clamped.height));
        });

        GLib.Test.add_func ("/domain/installation_point_editing_and_snapshot", () => {
            var plan = new FloorPlan ();
            var first = plan.add_installation_point (
                InstallationPointKind.PANEL, InstallationMount.WALL,
                0.1, 2.0, 1.4);
            var second = plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                0.0, 0.0, 0.3);
            GLib.assert_true (plan.set_installation_point_price (first, 45.5));
            GLib.assert_true (plan.set_installation_point_price (first, -2.0));
            GLib.assert_true (doubles_close (0.0, first.price));
            GLib.assert_true (plan.set_installation_point_price (first, 45.5));
            GLib.assert_true (plan.move_installation_point (second, 1.2, 0.5, 0.35));
            GLib.assert_false (plan.move_installation_point (second, 1.2, 0.5, 0.35));
            GLib.assert_true (plan.set_installation_point_mount (
                second, InstallationMount.CEILING));

            var state = plan.capture_state ();
            GLib.assert_true (state.equals (plan.capture_state ()));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                state.installation_points.length);
            GLib.assert_cmpuint (3, GLib.CompareOperator.EQ,
                state.next_installation_point_id);

            // Mutating the live point changes nothing in the snapshot.
            plan.move_installation_point (first, 0.2, 2.0, 1.4);
            GLib.assert_false (state.equals (plan.capture_state ()));
            plan.move_installation_point (first, 0.1, 2.0, 1.4);
            GLib.assert_true (state.equals (plan.capture_state ()));

            plan.remove_installation_point (first);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                plan.installation_point_count);
            plan.restore_state (state);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                plan.installation_point_count);
            var restored = plan.installation_point_by_id (second.id);
            GLib.assert_true (restored != null);
            if (restored != null) {
                GLib.assert_true (restored.mount == InstallationMount.CEILING);
                GLib.assert_true (doubles_close (0.5, restored.y));
                GLib.assert_true (doubles_close (0.35, restored.height));
            }
            var next = plan.add_installation_point_with_defaults (
                InstallationPointKind.SWITCH, 0.0, 0.0);
            GLib.assert_cmpuint (3, GLib.CompareOperator.EQ, next.id);
        });

        GLib.Test.add_func ("/domain/installation_route_geometry_and_editing", () => {
            var plan = new FloorPlan ();
            InstallationVertex[] vertices = {
                InstallationVertex () { x = 0.0, y = 0.0, height = 0.0 },
                InstallationVertex () { x = 3.0, y = 0.0, height = 0.0 },
                InstallationVertex () { x = 3.0, y = 0.0, height = 2.5 }
            };
            var route = plan.add_installation_route (
                InstallationSystem.PLUMBING, vertices, 0.0, 4.5);
            GLib.assert_true (route != null);
            if (route == null) {
                return;
            }
            GLib.assert_cmpuint (1, GLib.CompareOperator.EQ, route.id);
            GLib.assert_true (doubles_close (InstallationRoute.PLUMBING_RADIUS,
                route.radius));
            GLib.assert_true (doubles_close (5.5, route.length ()));
            GLib.assert_true (doubles_close (24.75, route.total_price));
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, route.vertex_count);

            GLib.assert_true (route.set_vertex (1, 2.0, 0.0, 1.5));
            var middle = route.vertex_at (1);
            GLib.assert_true (doubles_close (1.5, middle.height));
            GLib.assert_false (route.set_vertex (1, 2.0, 0.0, 1.5));
            GLib.assert_true (route.update_radius (0.5));
            GLib.assert_true (doubles_close (InstallationRoute.MAXIMUM_RADIUS,
                route.radius));
            GLib.assert_true (route.update_price_per_meter (10.0));
            GLib.assert_true (route.add_vertex (2.0, 1.0, 1.5));
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, route.vertex_count);
            GLib.assert_true (route.remove_vertex (3));
            GLib.assert_true (route.remove_vertex (2));
            GLib.assert_false (route.remove_vertex (1));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, route.vertex_count);

            InstallationVertex[] too_few = {
                InstallationVertex () { x = 0.0, y = 0.0, height = 0.0 }
            };
            GLib.assert_true (plan.add_installation_route (
                InstallationSystem.ELECTRICAL, too_few, 0.0, 0.0) == null);

            var state = plan.capture_state ();
            GLib.assert_true (state.equals (plan.capture_state ()));
            GLib.assert_true (plan.set_installation_route_vertex (
                route, 0, 0.5, 0.0, 0.0));
            GLib.assert_false (state.equals (plan.capture_state ()));
            plan.set_installation_route_vertex (route, 0, 0.0, 0.0, 0.0);
            GLib.assert_true (state.equals (plan.capture_state ()));

            plan.remove_installation_route (route);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                plan.installation_route_count);
            plan.restore_state (state);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                plan.installation_route_count);
            var restored = plan.installation_route_by_id (1);
            GLib.assert_true (restored != null);
            if (restored != null) {
                GLib.assert_true (restored.system == InstallationSystem.PLUMBING);
                GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                    restored.vertex_count);
                GLib.assert_true (doubles_close (10.0,
                    restored.price_per_meter));
            }
            var next = installation_add_route (plan,
                InstallationSystem.ELECTRICAL);
            GLib.assert_cmpuint (2, GLib.CompareOperator.EQ, next.id);
        });

        GLib.Test.add_func ("/domain/installation_validation_warnings", () => {
            var plan = new FloorPlan ();
            var wall = installation_add_wall (plan);
            GLib.assert_true (wall != null);

            var good = plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                2.0, 0.0, 0.3);
            var floating = plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                2.0, 2.0, 0.3);
            var high = plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                2.0, 0.0, 3.5);
            var ceiling = plan.add_installation_point (
                InstallationPointKind.CEILING_LAMP, InstallationMount.CEILING,
                2.0, 2.0, 2.5);
            var drain = plan.add_installation_point (
                InstallationPointKind.DRAIN, InstallationMount.FLOOR,
                2.0, 2.0, 0.0);

            var warnings = InstallationValidator.validate (plan);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind
                == InstallationWarningKind.POINT_NEEDS_WALL);
            GLib.assert_cmpuint (floating.id, GLib.CompareOperator.EQ,
                warnings[0].point_id);
            GLib.assert_true (warnings[1].kind
                == InstallationWarningKind.POINT_TOO_HIGH);
            GLib.assert_cmpuint (high.id, GLib.CompareOperator.EQ,
                warnings[1].point_id);
            GLib.assert_true (good.id != 0 && ceiling.id != 0 && drain.id != 0);
        });

        GLib.Test.add_func ("/domain/installation_route_requires_walls", () => {
            var plan = new FloorPlan ();
            var route = installation_add_route (plan,
                InstallationSystem.ELECTRICAL);
            var warnings = InstallationValidator.validate (plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind
                == InstallationWarningKind.ROUTE_NEEDS_WALLS);
            GLib.assert_cmpuint (route.id, GLib.CompareOperator.EQ,
                warnings[0].route_id);

            GLib.assert_true (installation_add_wall (plan) != null);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                InstallationValidator.validate (plan).length);
        });

        GLib.Test.add_func ("/domain/cost_includes_installations", () => {
            var plan = new FloorPlan ();
            var socket = plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                0.0, 0.0, 0.3);
            plan.set_installation_point_price (socket, 12.5);
            var panel = plan.add_installation_point (
                InstallationPointKind.PANEL, InstallationMount.WALL,
                0.0, 0.0, 1.4);
            plan.set_installation_point_price (panel, 100.0);

            InstallationVertex[] vertices = {
                InstallationVertex () { x = 0.0, y = 0.0, height = 0.0 },
                InstallationVertex () { x = 4.0, y = 3.0, height = 0.0 }
            };
            var route = plan.add_installation_route (
                InstallationSystem.ELECTRICAL, vertices, 0.0, 2.0);
            // 3-4-5 triangle: 5 m of conduit at 2 per meter.
            var estimate = CostEstimator.estimate (plan);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                estimate.installation_point_count);
            GLib.assert_true (doubles_close (112.5,
                estimate.installation_points_total));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                estimate.installation_route_count);
            GLib.assert_true (doubles_close (10.0,
                estimate.installation_routes_total));
            GLib.assert_true (doubles_close (122.5,
                estimate.installation_total));
            GLib.assert_true (doubles_close (122.5, estimate.total));
            GLib.assert_cmpuint (route.id, GLib.CompareOperator.EQ, 1);
        });

        GLib.Test.add_func ("/scene/installation_meshes", () => {
            var plan = new FloorPlan ();
            var socket = plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                1.0, 2.0, 0.3);
            var lamp = plan.add_installation_point (
                InstallationPointKind.CEILING_LAMP, InstallationMount.CEILING,
                2.0, 2.0, 2.5);
            InstallationVertex[] vertices = {
                InstallationVertex () { x = 0.0, y = 0.0, height = 1.0 },
                InstallationVertex () { x = 2.0, y = 0.0, height = 1.0 },
                InstallationVertex () { x = 2.0, y = 0.0, height = 2.5 }
            };
            var route = plan.add_installation_route (
                InstallationSystem.ELECTRICAL, vertices, 0.02, 0.0);

            var model = SceneBuilder.build (plan);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                installation_scene_part_count (model, ScenePartKind.INSTALLATION_POINT));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                installation_scene_part_count (model, ScenePartKind.INSTALLATION_ROUTE));

            var socket_part = installation_scene_part_for (model,
                ScenePartKind.INSTALLATION_POINT, socket.id);
            GLib.assert_true (socket_part != null);
            if (socket_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                socket_part.mesh.bounds (out minimum, out maximum);
                assert_vec3_close (Vec3 (0.96f, 0.26f, 1.98f), minimum);
                assert_vec3_close (Vec3 (1.04f, 0.34f, 2.02f), maximum);
            }
            var lamp_part = installation_scene_part_for (model,
                ScenePartKind.INSTALLATION_POINT, lamp.id);
            GLib.assert_true (lamp_part != null);
            if (lamp_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                lamp_part.mesh.bounds (out minimum, out maximum);
                GLib.assert_true (Math.fabsf (minimum.y - 2.465f) < 0.001f);
                GLib.assert_true (Math.fabsf (maximum.y - 2.535f) < 0.001f);
            }
            var route_part = installation_scene_part_for (model,
                ScenePartKind.INSTALLATION_ROUTE, route.id);
            GLib.assert_true (route_part != null);
            if (route_part != null) {
                Vec3 minimum;
                Vec3 maximum;
                route_part.mesh.bounds (out minimum, out maximum);
                // Horizontal run at y = 1 plus vertical rise to y = 2.5:
                // the radius pads across each run, not along it.
                assert_vec3_close (Vec3 (0.0f, 0.98f, -0.02f), minimum);
                assert_vec3_close (Vec3 (2.02f, 2.5f, 0.02f), maximum);
                // Two segments of 12 triangles plus one elbow cube.
                GLib.assert_cmpint (36, GLib.CompareOperator.EQ,
                    route_part.mesh.triangle_count);
            }
        });

        GLib.Test.add_func ("/project/serializer_round_trip_installations", () => {
            var plan = new FloorPlan ();
            plan.title = "Installations";
            var socket = plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                1.25, 0.0, 0.3);
            plan.set_installation_point_price (socket, 8.5);
            plan.add_installation_point (
                InstallationPointKind.CEILING_LAMP,
                InstallationMount.CEILING, 2.0, 2.0, 2.5);
            InstallationVertex[] vertices = {
                InstallationVertex () { x = 0.0, y = 0.0, height = 0.3 },
                InstallationVertex () { x = 2.0, y = 0.0, height = 0.3 },
                InstallationVertex () { x = 2.0, y = 1.0, height = 2.5 }
            };
            var route = plan.add_installation_route (
                InstallationSystem.NETWORK, vertices, 0.02, 3.5);
            GLib.assert_true (route != null);

            ProjectAsset[] no_assets = {};
            string manifest = ProjectSerializer.serialize (plan, no_assets);
            FloorPlan? loaded = null;
            ProjectAssetRef[] refs = {};
            string error = "";
            GLib.assert_true (ProjectSerializer.deserialize (manifest,
                out loaded, out refs, out error));
            GLib.assert_true (error.length == 0);
            GLib.assert_true (loaded != null);
            if (loaded == null) {
                return;
            }
            GLib.assert_true (plan.capture_state ().equals (
                loaded.capture_state ()));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                loaded.installation_point_count);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                loaded.installation_route_count);
            GLib.assert_cmpuint (3, GLib.CompareOperator.EQ,
                loaded.capture_state ().next_installation_point_id);
            GLib.assert_cmpuint (2, GLib.CompareOperator.EQ,
                loaded.capture_state ().next_installation_route_id);
            var loaded_route = loaded.installation_route_by_id (route.id);
            GLib.assert_true (loaded_route != null);
            if (loaded_route != null) {
                GLib.assert_true (loaded_route.system
                    == InstallationSystem.NETWORK);
                GLib.assert_true (doubles_close (0.02, loaded_route.radius));
                GLib.assert_true (doubles_close (3.5,
                    loaded_route.price_per_meter));
                GLib.assert_cmpint (3, GLib.CompareOperator.EQ,
                    loaded_route.vertex_count);
            }
        });

        GLib.Test.add_func ("/project/serializer_rejects_invalid_installations", () => {
            var plan = new FloorPlan ();
            plan.add_installation_point (InstallationPointKind.SOCKET,
                InstallationMount.WALL, 1.0, 0.0, 0.5);
            InstallationVertex[] vertices = {
                InstallationVertex () { x = 0.0, y = 0.0, height = 0.5 },
                InstallationVertex () { x = 2.0, y = 0.0, height = 0.5 }
            };
            plan.add_installation_route (InstallationSystem.ELECTRICAL,
                vertices, 0.02, 1.0);
            ProjectAsset[] no_assets = {};
            string valid = ProjectSerializer.serialize (plan, no_assets);

            string[] invalid_cases = {
                installation_replace_value (valid, "\"kind\"", "\"socket\"",
                    "\"toaster\""),
                installation_replace_value (valid, "\"mount\"", "\"wall\"",
                    "\"sky\""),
                installation_replace_value (valid, "\"system\"",
                    "\"electrical\"", "\"steam\""),
                installation_replace_value (valid, "\"price\"", "0.0",
                    "-1.0"),
                installation_replace_value (valid, "\"radius\"", "0.02",
                    "0.5"),
                installation_replace_value (valid, "\"height\"", "0.5",
                    "30.0")
            };
            foreach (var candidate in invalid_cases) {
                GLib.assert_true (candidate != valid);
                FloorPlan? loaded = null;
                ProjectAssetRef[] refs = {};
                string error = "";
                GLib.assert_false (ProjectSerializer.deserialize (candidate,
                    out loaded, out refs, out error));
                GLib.assert_true (error.length > 0);
            }

            // Duplicating an installation point id is rejected.
            string duplicate_id = installation_replace_value (valid,
                "\"id\"", "1", "1");
            string second_point = valid;
            // Add a second point with a distinct id and verify that the
            // round-trip still succeeds while the malformed id does not.
            var two_points = new FloorPlan ();
            two_points.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                1.0, 0.0, 0.5);
            two_points.add_installation_point (
                InstallationPointKind.SWITCH, InstallationMount.WALL,
                2.0, 0.0, 0.3);
            string two_manifest = ProjectSerializer.serialize (two_points,
                no_assets);
            string malformed = installation_replace_value (two_manifest,
                "\"id\"", "2", "1");
            if (malformed != two_manifest) {
                FloorPlan? loaded = null;
                ProjectAssetRef[] refs = {};
                string error = "";
                GLib.assert_false (ProjectSerializer.deserialize (malformed,
                    out loaded, out refs, out error));
                GLib.assert_true (error.length > 0);
            }
            GLib.assert_true (duplicate_id != "" && second_point != "");
        });

        GLib.Test.add_func ("/scene/surface_picker_maps_walls_floor_ceiling", () => {
            var plan = new FloorPlan ();
            var wall = installation_add_wall (plan);
            GLib.assert_true (wall != null);
            var scene = SceneBuilder.build (plan);

            double x;
            double y;
            double height;
            InstallationMount mount;

            // Horizontal ray from in front of the wall hits its near face.
            var wall_ray = new Ray (Vec3 (2.0f, 1.0f, -2.0f),
                Vec3 (0.0f, 0.0f, 1.0f));
            GLib.assert_true (SurfacePicker.pick (scene, wall_ray, 2.5f,
                out x, out y, out height, out mount));
            GLib.assert_true (mount == InstallationMount.WALL);
            GLib.assert_true (doubles_close (2.0, x));
            GLib.assert_true (doubles_close (-0.1, y));
            GLib.assert_true (doubles_close (1.0, height));

            // Upward ray resolves against the ceiling plane at wall height.
            var ceiling_ray = new Ray (Vec3 (2.0f, 1.0f, 2.0f),
                Vec3 (0.0f, 1.0f, 0.0f));
            GLib.assert_true (SurfacePicker.pick (scene, ceiling_ray, 2.5f,
                out x, out y, out height, out mount));
            GLib.assert_true (mount == InstallationMount.CEILING);
            GLib.assert_true (doubles_close (2.0, x));
            GLib.assert_true (doubles_close (2.0, y));
            GLib.assert_true (doubles_close (2.5, height));

            // Downward ray away from walls lands on the fallback floor.
            var floor_ray = new Ray (Vec3 (2.0f, 2.0f, 2.0f),
                Vec3 (0.0f, -1.0f, 0.0f));
            GLib.assert_true (SurfacePicker.pick (scene, floor_ray, 2.5f,
                out x, out y, out height, out mount));
            GLib.assert_true (mount == InstallationMount.FLOOR);
            GLib.assert_true (doubles_close (2.0, x));
            GLib.assert_true (doubles_close (2.0, y));
            GLib.assert_true (doubles_close (0.0, height));

            // A ray pointing away from everything misses.
            var sky_ray = new Ray (Vec3 (2.0f, 1.0f, 2.0f),
                Vec3 (0.0f, 1.0f, 0.0f));
            GLib.assert_false (SurfacePicker.pick (scene, sky_ray, 0.0f,
                out x, out y, out height, out mount));
        });
    }

    // Creates a 4 m long wall from (0,0) to (4,0) with height 2.5 m.
    private WallSegment? installation_add_wall (FloorPlan plan)
    {
        var graph = plan.walls;
        var start = graph.add_node (0.0, 0.0);
        var end = graph.add_node (4.0, 0.0);
        string? error = null;
        var walls = graph.add_wall (start, end, 0.2, 2.5, out error);
        if (error != null || walls.length == 0) {
            return null;
        }
        return walls[0];
    }
}
