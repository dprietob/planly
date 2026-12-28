using Planly.Domain;
using Planly.Geometry;

namespace Planly.Rendering3D {

    // What a drawable part represents, so tests and future picking can tell
    // floors, walls and placed items apart without parsing meshes.
    public enum ScenePartKind
    {
        FLOOR = 0,
        WALL = 1,
        COLUMN = 2,
        DOOR = 3,
        WINDOW = 4,
        FURNITURE = 5,
        INSTALLATION_POINT = 6,
        INSTALLATION_ROUTE = 7,
        SKIRTING = 8,
        CROWN = 9,
        SUN_PATCH = 10
    }

    // One drawable solid of the plan in world coordinates: a mesh and the
    // linear-space color the renderer applies to it. All vertices are already
    // in world space, so the renderer draws it with the identity model
    // matrix.
    public class ScenePart : Object
    {

        public ScenePartKind kind { get; construct; }
        public uint source_id { get; construct; }
        public Geometry.Vec3 color { get; construct; }
        public FinishPattern pattern { get; construct; default = FinishPattern.PLAIN; }
        public bool unlit { get; construct; default = false; }
        public Geometry.MeshData mesh { get; private set; }

        public ScenePart (ScenePartKind kind, uint source_id,
            Geometry.Vec3 color, Geometry.MeshData mesh,
            FinishPattern pattern = FinishPattern.PLAIN, bool unlit = false)
        {
            Object (kind: kind, source_id: source_id, color: color,
                pattern: pattern, unlit: unlit);
            this.mesh = mesh;
        }
    }

    // The complete CPU-side 3D scene derived from a floor plan. The builder
    // below populates it; SceneRenderer uploads its parts to the GPU when
    // they change.
    public class SceneModel : Object
    {

        private GLib.GenericArray<ScenePart> part_list =
            new GLib.GenericArray<ScenePart> ();

        public int part_count {
            get {
                return (int) part_list.length;
            }
        }

        public void add (ScenePart part)
        {
            if (part == null || part.mesh == null || part.mesh.index_count == 0) {
                return;
            }
            part_list.add (part);
        }

        public ScenePart[] parts ()
        {
            ScenePart[] copy = {};
            foreach (var part in part_list) {
                copy += part;
            }
            return copy;
        }

        public int triangle_count ()
        {
            int total = 0;
            foreach (var part in part_list) {
                total += part.mesh.triangle_count;
            }
            return total;
        }

        // World-space bounds of every part. Returns false for an empty scene.
        public bool bounds (out Geometry.Vec3 minimum,
            out Geometry.Vec3 maximum)
        {
            bool has_content = false;
            float min_x = float.MAX;
            float min_y = float.MAX;
            float min_z = float.MAX;
            float max_x = -float.MAX;
            float max_y = -float.MAX;
            float max_z = -float.MAX;

            foreach (var part in part_list) {
                if (part.mesh.vertex_count == 0
                    || part.kind == ScenePartKind.SUN_PATCH) {
                    continue;
                }
                Geometry.Vec3 part_min;
                Geometry.Vec3 part_max;
                part.mesh.bounds (out part_min, out part_max);
                min_x = Math.fminf (min_x, part_min.x);
                min_y = Math.fminf (min_y, part_min.y);
                min_z = Math.fminf (min_z, part_min.z);
                max_x = Math.fmaxf (max_x, part_max.x);
                max_y = Math.fmaxf (max_y, part_max.y);
                max_z = Math.fmaxf (max_z, part_max.z);
                has_content = true;
            }

            if (!has_content) {
                minimum = Geometry.Vec3.zero ();
                maximum = Geometry.Vec3.zero ();
                return false;
            }
            minimum = Geometry.Vec3 (min_x, min_y, min_z);
            maximum = Geometry.Vec3 (max_x, max_y, max_z);
            return true;
        }
    }

    // Converts the domain plan into the 3D scene: room floor slabs, walls
    // with door/window openings and simple panels filling them, columns, and
    // the plan's 2D furniture shapes extruded into simple solids.
    //
    // This class is deliberately GL-free so its output can be unit tested;
    // the renderer only uploads the resulting meshes.
    public class SceneBuilder : Object
    {

        public const float FLOOR_THICKNESS = 0.04f;
        public const float FURNITURE_RECTANGLE_HEIGHT = 0.75f;
        public const float FURNITURE_POLYGON_HEIGHT = 0.85f;
        public const float FURNITURE_PAINTING_HEIGHT = 0.60f;
        public const float FURNITURE_PAINTING_ELEVATION = 1.10f;
        public const float FURNITURE_SHELF_HEIGHT = 1.60f;
        public const float OPENING_PANEL_THICKNESS = 0.05f;
        public const float TRIM_THICKNESS = 0.018f;
        public const float FLOOR_PATCH_HEIGHT = 0.004f;

        public static SceneModel build (FloorPlan plan)
        {
            var model = new SceneModel ();
            if (plan == null) {
                return model;
            }

            foreach (var room in plan.rooms ()) {
                if (room.point_count < 3) {
                    continue;
                }
                var mesh = PolygonMesh.extrude (room.polygon (),
                    -FLOOR_THICKNESS, 0.0f);
                var floor_finish = plan.floor_material;
                model.add (new ScenePart (ScenePartKind.FLOOR, 0,
                    finish_color (floor_finish), mesh,
                    floor_finish.pattern));
            }

            var wall_finish = plan.wall_material;
            foreach (var wall in plan.walls.walls ()) {
                var openings = plan.walls.openings_on (wall);
                var mesh = WallGeometry.wall_mesh (wall, openings);
                model.add (new ScenePart (ScenePartKind.WALL, wall.id,
                    finish_color (wall_finish), mesh, wall_finish.pattern));

                if (plan.skirting_enabled) {
                    var skirting = trim_mesh (wall, plan.skirting_height,
                        true, plan.walls.openings_on (wall));
                    model.add (new ScenePart (ScenePartKind.SKIRTING, wall.id,
                        finish_color (plan.skirting_material), skirting,
                        plan.skirting_material.pattern));
                }
                if (plan.crown_enabled) {
                    var crown = trim_mesh (wall, plan.crown_height,
                        false, new Opening[0]);
                    model.add (new ScenePart (ScenePartKind.CROWN, wall.id,
                        finish_color (plan.crown_material), crown,
                        plan.crown_material.pattern));
                }
            }

            foreach (var opening in plan.walls.openings ()) {
                bool is_door = opening.kind == OpeningKind.DOOR;
                var model_kind = is_door ? ScenePartKind.DOOR
                    : ScenePartKind.WINDOW;
                var fallback_color = is_door
                    ? linear_color (0.55f, 0.35f, 0.22f)
                    : linear_color (0.55f, 0.72f, 0.84f);
                var imported = plan.model_for_opening (opening);
                bool rendered_model = false;
                if (imported != null
                    && imported.category == ModelDefinition.category_for_opening (
                        opening.kind)) {
                    rendered_model = add_model_parts (model, model_kind,
                        opening.id, imported, opening_model_mesh (opening,
                            imported), false);
                }
                if (!rendered_model) {
                    model.add (new ScenePart (model_kind, opening.id,
                        fallback_color, opening_panel_mesh (opening)));
                }
            }

            var sun = SolarLighting.for_plan (plan);
            if (!sun.is_night && sun.intensity > 0.05f && sun.direction.y > 0.01f) {
                float glow = 0.35f + 0.65f * sun.intensity;
                var warm = linear_color (sun.light_color.x, sun.light_color.y,
                    sun.light_color.z);
                var patch_color = new Geometry.Vec3 (
                    warm.x * glow, warm.y * glow, warm.z * glow);
                foreach (var opening in plan.walls.openings ()) {
                    var patch = sun_patch_mesh (opening, sun);
                    if (patch.index_count > 0) {
                        model.add (new ScenePart (ScenePartKind.SUN_PATCH,
                            opening.id, patch_color, patch,
                            FinishPattern.PLAIN, true));
                    }
                }
            }

            foreach (var column in plan.columns ()) {
                var mesh = WallGeometry.column_mesh (column);
                model.add (new ScenePart (ScenePartKind.COLUMN, column.id,
                    linear_color (0.77f, 0.76f, 0.73f), mesh));
            }

            var outside_ids = new GLib.HashTable<uint, bool> (
                direct_hash, direct_equal);
            foreach (var warning in PlanValidator.validate (plan)) {
                if (warning.kind == PlanWarningKind.OUTSIDE_ROOM) {
                    outside_ids.insert (warning.furniture_id, true);
                }
            }
            foreach (var item in plan.furniture ()) {
                bool outside = outside_ids.contains (item.id);
                var imported = plan.model_for_furniture (item);
                if (imported != null) {
                    string? model_error = null;
                    var parsed = imported.parse_model (out model_error);
                    if (parsed != null && !parsed.is_empty) {
                        foreach (var part in parsed.parts) {
                            var mesh = model_mesh (part.mesh, item, imported);
                            if (mesh.index_count == 0) {
                                continue;
                            }
                            var part_color = outside
                                ? warning_furniture_color ()
                                : model_part_color (part.diffuse_color);
                            model.add (new ScenePart (ScenePartKind.FURNITURE,
                                item.id, part_color, mesh));
                        }
                        continue;
                    }
                }
                var mesh = furniture_mesh (item);
                var color = outside ? warning_furniture_color ()
                    : furniture_color (item.kind);
                model.add (new ScenePart (ScenePartKind.FURNITURE, item.id,
                    color, mesh));
            }

            foreach (var point in plan.installation_points ()) {
                var imported = plan.model_for_installation_point (point);
                bool rendered_model = false;
                if (imported != null
                    && ModelDefinition.point_accepts_model (point.kind,
                        imported.category)) {
                    rendered_model = add_model_parts (model,
                        ScenePartKind.INSTALLATION_POINT, point.id, imported,
                        point_model_mesh (plan, point, imported), false);
                }
                if (!rendered_model) {
                    var mesh = installation_point_mesh (point);
                    model.add (new ScenePart (
                        ScenePartKind.INSTALLATION_POINT, point.id,
                        installation_point_color (point.kind), mesh));
                }
            }

            foreach (var route in plan.installation_routes ()) {
                var mesh = installation_route_mesh (route);
                model.add (new ScenePart (ScenePartKind.INSTALLATION_ROUTE,
                    route.id, route_color (route.system), mesh));
            }

            return model;
        }

        // Returns a render scene combining the plan with a temporary preview
        // of the conduit or pipe being drawn. The preview is kept out of the
        // plan scene used for picking and photo renders, so it never blocks
        // clicks or leaks into exported images.
        public static SceneModel with_route_draft (SceneModel? base_scene,
            InstallationVertex[] vertices, InstallationSystem system)
        {
            var model = new SceneModel ();
            if (base_scene != null) {
                foreach (var part in base_scene.parts ()) {
                    model.add (part);
                }
            }
            if (vertices.length == 0) {
                return model;
            }

            float radius = (float) InstallationRoute.default_radius (system);
            var mesh = new MeshData ();
            if (vertices.length >= 2) {
                mesh.append (route_mesh (vertices, radius));
            }
            // A small bead at every waypoint keeps single-vertex drafts and
            // sharp bends visible before the route is committed.
            float marker = Math.fmaxf (radius * 2.0f, 0.025f);
            foreach (var vertex in vertices) {
                var center = Geometry.Vec3 ((float) vertex.x,
                    (float) vertex.height, (float) vertex.y);
                mesh.append (BoxBuilder.create_box (
                    Geometry.Vec3 (center.x - marker,
                        center.y - marker, center.z - marker),
                    Geometry.Vec3 (center.x + marker,
                        center.y + marker, center.z + marker)));
            }
            if (mesh.index_count > 0) {
                model.add (new ScenePart (ScenePartKind.INSTALLATION_ROUTE,
                    0, route_color (system), mesh, FinishPattern.PLAIN, true));
            }
            return model;
        }

        // Floor patch of sunlight entering through an opening. Each corner
        // of the opening rectangle is projected along the sunlight travel
        // direction (opposite to the direction towards the sun) until it
        // reaches the floor.
        private static MeshData sun_patch_mesh (Opening opening,
            SunPosition sun)
        {
            var mesh = new MeshData ();
            if (opening.wall == null || sun.direction.y <= 0.01f) {
                return mesh;
            }
            var wall = opening.wall;
            double length = wall.length;
            if (length <= 1e-6 || opening.width <= 1e-6
                || opening.height <= 1e-6) {
                return mesh;
            }
            double unit_x = (wall.end.x - wall.start.x) / length;
            double unit_y = (wall.end.y - wall.start.y) / length;
            double half_width = opening.width / 2.0;
            var center = opening.center ();
            double start_x = center.x - unit_x * half_width;
            double start_y = center.y - unit_y * half_width;
            double end_x = center.x + unit_x * half_width;
            double end_y = center.y + unit_y * half_width;
            double bottom = opening.sill;
            double top = opening.sill + opening.height;

            // Project a point on the opening plane to the floor. sun.direction
            // points towards the sun, so light travels along its negation.
            double scale_bottom = bottom / sun.direction.y;
            double scale_top = top / sun.direction.y;
            double offset_x_bottom = -sun.direction.x * scale_bottom;
            double offset_z_bottom = -sun.direction.z * scale_bottom;
            double offset_x_top = -sun.direction.x * scale_top;
            double offset_z_top = -sun.direction.z * scale_top;

            var bottom_a = new Vec3 ((float) (start_x + offset_x_bottom),
                FLOOR_PATCH_HEIGHT, (float) (start_y + offset_z_bottom));
            var bottom_b = new Vec3 ((float) (end_x + offset_x_bottom),
                FLOOR_PATCH_HEIGHT, (float) (end_y + offset_z_bottom));
            var top_a = new Vec3 ((float) (start_x + offset_x_top),
                FLOOR_PATCH_HEIGHT, (float) (start_y + offset_z_top));
            var top_b = new Vec3 ((float) (end_x + offset_x_top),
                FLOOR_PATCH_HEIGHT, (float) (end_y + offset_z_top));

            // Skip degenerate patches from a sun almost at the horizon.
            var edge_a = top_a.subtract (bottom_a);
            var edge_b = bottom_b.subtract (bottom_a);
            if (edge_a.cross (edge_b).length () < 1e-6f) {
                return mesh;
            }

            var quad = new Vec3[] { bottom_a, top_a, top_b, bottom_b };
            var normal_probe = quad[1].subtract (quad[0])
                .cross (quad[3].subtract (quad[0]));
            if (normal_probe.y < 0.0f) {
                var swapped = quad[1];
                quad[1] = quad[3];
                quad[3] = swapped;
            }
            uint a = mesh.add_vertex (quad[0], Vec3.up (), 0.0f, 0.0f);
            uint b = mesh.add_vertex (quad[1], Vec3.up (), 0.0f, 1.0f);
            uint c = mesh.add_vertex (quad[2], Vec3.up (), 1.0f, 1.0f);
            uint d = mesh.add_vertex (quad[3], Vec3.up (), 1.0f, 0.0f);
            mesh.add_quad (a, b, c, d);
            return mesh;
        }

        // Skirting or crown run along both wall faces as thin strips. The
        // skirting is broken at door openings; the crown uses the full
        // wall length. Openings passed for the crown are empty.
        private static MeshData trim_mesh (WallSegment wall, double height,
            bool cut_doors, Opening[] openings)
        {
            var mesh = new MeshData ();
            double length = wall.length;
            if (length <= 1e-6 || height <= 1e-6) {
                return mesh;
            }
            double unit_x = (wall.end.x - wall.start.x) / length;
            double unit_y = (wall.end.y - wall.start.y) / length;
            double left_x = -unit_y;
            double left_y = unit_x;

            double[] spans_start = {};
            double[] spans_end = {};
            if (cut_doors) {
                double cursor = 0.0;
                foreach (var opening in openings) {
                    if (opening.kind != OpeningKind.DOOR) {
                        continue;
                    }
                    double start = opening.start_offset.clamp (0.0, length);
                    double end = opening.end_offset.clamp (0.0, length);
                    if (start > cursor + 1e-6) {
                        spans_start += cursor;
                        spans_end += start;
                    }
                    cursor = Math.fmax (cursor, end);
                }
                if (cursor < length - 1e-6) {
                    spans_start += cursor;
                    spans_end += length;
                }
            } else {
                spans_start += 0.0;
                spans_end += length;
            }

            for (int span = 0; span < spans_start.length; span++) {
                double span_start = spans_start[span];
                double span_end = spans_end[span];
                double span_length = span_end - span_start;
                if (span_length <= 1e-6) {
                    continue;
                }
                double along = (span_start + span_end) / 2.0;
                double bottom = cut_doors ? 0.0 : wall.height - height;
                double center_y = bottom + height / 2.0;
                for (int side = -1; side <= 1; side += 2) {
                    double lateral = side * (wall.thickness / 2.0
                        + TRIM_THICKNESS / 2.0);
                    double center_x = wall.start.x + unit_x * along
                        + left_x * lateral;
                    double center_y_plan = wall.start.y + unit_y * along
                        + left_y * lateral;
                    var box = new SolidBox (
                        Geometry.Vec3 ((float) center_x, (float) center_y,
                            (float) center_y_plan),
                        Geometry.Vec3 ((float) unit_x, 0.0f, (float) unit_y),
                        Geometry.Vec3 ((float) left_x, 0.0f, (float) left_y),
                        Geometry.Vec3 ((float) (span_length / 2.0),
                            (float) (height / 2.0),
                            TRIM_THICKNESS / 2.0f));
                    mesh.append (WallGeometry.box_mesh (box));
                }
            }
            return mesh;
        }

        private static Geometry.Vec3 finish_color (FinishMaterial material)
        {
            return linear_color (material.red, material.green, material.blue);
        }

        // Small oriented-solid marker for an installation point, centered on
        // its plan position and mounting height. Sizes are chosen so sockets
        // and switches read as visible plates from several meters away while
        // panels and lamps keep their real relative proportions.
        private static MeshData installation_point_mesh (InstallationPoint point)
        {
            float width = 0.10f;
            float height = 0.10f;
            float depth = 0.05f;
            switch (point.kind) {
            case InstallationPointKind.PANEL:
                width = 0.35f;
                height = 0.45f;
                depth = 0.08f;
                break;
            case InstallationPointKind.CEILING_LAMP:
                width = 0.28f;
                height = 0.07f;
                depth = 0.28f;
                break;
            case InstallationPointKind.SOCKET:
            case InstallationPointKind.SWITCH:
            case InstallationPointKind.NETWORK_OUTLET:
                width = 0.08f;
                height = 0.08f;
                depth = 0.04f;
                break;
            case InstallationPointKind.JUNCTION_BOX:
                width = 0.14f;
                height = 0.14f;
                depth = 0.07f;
                break;
            case InstallationPointKind.WATER_INLET:
            case InstallationPointKind.VALVE:
                width = 0.10f;
                height = 0.10f;
                depth = 0.10f;
                break;
            case InstallationPointKind.FAUCET:
                width = 0.12f;
                height = 0.12f;
                depth = 0.14f;
                break;
            case InstallationPointKind.DRAIN:
                width = 0.14f;
                height = 0.03f;
                depth = 0.14f;
                break;
            case InstallationPointKind.PLUMBING_FIXTURE:
                width = 0.45f;
                height = 0.35f;
                depth = 0.45f;
                break;
            default:
                break;
            }
            float half_width = width / 2.0f;
            float half_height = height / 2.0f;
            float half_depth = depth / 2.0f;
            var center = Geometry.Vec3 ((float) point.x,
                (float) point.height, (float) point.y);
            return BoxBuilder.create_box (
                Geometry.Vec3 (center.x - half_width,
                    center.y - half_height, center.z - half_depth),
                Geometry.Vec3 (center.x + half_width,
                    center.y + half_height, center.z + half_depth));
        }

        private static MeshData installation_route_mesh (InstallationRoute route)
        {
            return route_mesh (route.vertices (), (float) route.radius);
        }

        private static MeshData route_mesh (InstallationVertex[] vertices,
            float radius)
        {
            var mesh = new MeshData ();
            for (int index = 1; index < vertices.length; index++) {
                var previous = vertices[index - 1];
                var current = vertices[index];
                var start = Geometry.Vec3 ((float) previous.x,
                    (float) previous.height, (float) previous.y);
                var end = Geometry.Vec3 ((float) current.x,
                    (float) current.height, (float) current.y);
                var direction = end.subtract (start);
                float length = direction.length ();
                if (length <= 1e-6f) {
                    continue;
                }
                var axis_x = direction.scale (1.0f / length);
                var reference = Geometry.Vec3.up ();
                if (Math.fabsf (axis_x.dot (reference)) > 0.999f) {
                    reference = Geometry.Vec3 (1.0f, 0.0f, 0.0f);
                }
                var axis_y = reference.subtract (
                    axis_x.scale (reference.dot (axis_x))).normalized ();
                var axis_z = axis_x.cross (axis_y).normalized ();
                var center = start.add (end).scale (0.5f);
                mesh.append (oriented_box_mesh (center, axis_x, axis_y, axis_z,
                    length / 2.0f, radius, radius));
            }

            // A small cube at intermediate vertices closes the elbows where
            // perpendicular runs meet.
            for (int index = 1; index + 1 < vertices.length; index++) {
                var vertex = vertices[index];
                var center = Geometry.Vec3 ((float) vertex.x,
                    (float) vertex.height, (float) vertex.y);
                mesh.append (BoxBuilder.create_box (
                    Geometry.Vec3 (center.x - radius, center.y - radius,
                        center.z - radius),
                    Geometry.Vec3 (center.x + radius, center.y + radius,
                        center.z + radius)));
            }
            return mesh;
        }

        // Box built on an arbitrary right-handed basis (axis_x x axis_y =
        // axis_z). WallGeometry only rotates around the vertical axis, which
        // is not enough for vertical pipe runs or sloping routes.
        private static MeshData oriented_box_mesh (Geometry.Vec3 center,
            Geometry.Vec3 axis_x, Geometry.Vec3 axis_y, Geometry.Vec3 axis_z,
            float half_x, float half_y, float half_z)
        {
            var mesh = new MeshData ();
            var ex = axis_x.scale (half_x);
            var ey = axis_y.scale (half_y);
            var ez = axis_z.scale (half_z);
            var ux = ex.scale (2.0f);
            var uy = ey.scale (2.0f);
            var uz = ez.scale (2.0f);

            // +Y and -Y
            BoxBuilder.add_face (mesh,
                center.subtract (ex).add (ey).subtract (ez), uz, ux, axis_y);
            BoxBuilder.add_face (mesh,
                center.subtract (ex).subtract (ey).subtract (ez), ux, uz,
                axis_y.scale (-1.0f));
            // +X and -X
            BoxBuilder.add_face (mesh,
                center.add (ex).subtract (ey).subtract (ez), uy, uz, axis_x);
            BoxBuilder.add_face (mesh,
                center.subtract (ex).subtract (ey).subtract (ez), uz, uy,
                axis_x.scale (-1.0f));
            // +Z and -Z
            BoxBuilder.add_face (mesh,
                center.subtract (ex).subtract (ey).add (ez), ux, uy, axis_z);
            BoxBuilder.add_face (mesh,
                center.subtract (ex).subtract (ey).subtract (ez), uy, ux,
                axis_z.scale (-1.0f));
            return mesh;
        }

        private static Geometry.Vec3 installation_point_color (
            InstallationPointKind kind)
        {
            switch (kind) {
            case InstallationPointKind.PANEL:
                return linear_color (0.32f, 0.34f, 0.37f);
            case InstallationPointKind.CEILING_LAMP:
                return linear_color (0.98f, 0.87f, 0.48f);
            case InstallationPointKind.SOCKET:
                return linear_color (0.93f, 0.93f, 0.90f);
            case InstallationPointKind.SWITCH:
                return linear_color (0.88f, 0.88f, 0.84f);
            case InstallationPointKind.JUNCTION_BOX:
                return linear_color (0.91f, 0.55f, 0.22f);
            case InstallationPointKind.NETWORK_OUTLET:
                return linear_color (0.27f, 0.56f, 0.86f);
            case InstallationPointKind.WATER_INLET:
            case InstallationPointKind.VALVE:
                return linear_color (0.80f, 0.28f, 0.24f);
            case InstallationPointKind.FAUCET:
                return linear_color (0.78f, 0.82f, 0.86f);
            case InstallationPointKind.DRAIN:
                return linear_color (0.42f, 0.45f, 0.48f);
            case InstallationPointKind.PLUMBING_FIXTURE:
                return linear_color (0.93f, 0.94f, 0.95f);
            default:
                return linear_color (0.8f, 0.8f, 0.8f);
            }
        }

        private static Geometry.Vec3 route_color (InstallationSystem system)
        {
            switch (system) {
            case InstallationSystem.NETWORK:
                return linear_color (0.24f, 0.53f, 0.86f);
            case InstallationSystem.PLUMBING:
                return linear_color (0.80f, 0.29f, 0.24f);
            case InstallationSystem.DRAINAGE:
                return linear_color (0.44f, 0.46f, 0.48f);
            default:
                return linear_color (0.91f, 0.52f, 0.16f);
            }
        }

        // A flush panel filling most of the opening so doors and windows are
        // visible in 3D while the wall still keeps its cut-out frame.
        private static MeshData opening_panel_mesh (Opening opening)
        {
            var mesh = new MeshData ();
            var wall = opening.wall;
            if (wall == null || wall.length <= 1e-6) {
                return mesh;
            }
            double wall_length = wall.length;
            double unit_x = (wall.end.x - wall.start.x) / wall_length;
            double unit_y = (wall.end.y - wall.start.y) / wall_length;

            double inset = opening.kind == OpeningKind.DOOR ? 0.02 : 0.03;
            double width = Math.fmax (0.02, opening.width - inset * 2.0);
            double available_height = Math.fmax (0.0, wall.height - opening.sill);
            double height = Math.fmin (
                Math.fmax (0.02, opening.height - inset * 2.0),
                available_height);
            if (height <= 1e-6) {
                return mesh;
            }

            double center_x = wall.start.x + unit_x * opening.offset;
            double center_y = wall.start.y + unit_y * opening.offset;
            double center_height = opening.sill + height / 2.0;
            double panel_thickness = Math.fmin (OPENING_PANEL_THICKNESS,
                Math.fmax (0.01, wall.thickness * 0.5));

            var box = new SolidBox (
                Geometry.Vec3 ((float) center_x, (float) center_height,
                    (float) center_y),
                Geometry.Vec3 ((float) unit_x, 0.0f, (float) unit_y),
                Geometry.Vec3 ((float) (-unit_y), 0.0f, (float) unit_x),
                Geometry.Vec3 ((float) (width / 2.0), (float) (height / 2.0),
                    (float) (panel_thickness / 2.0)));
            return WallGeometry.box_mesh (box);
        }

        private static Geometry.Vec3 warning_furniture_color ()
        {
            return linear_color (0.88f, 0.16f, 0.12f);
        }

        // OBJ/MTL diffuse colours are authored in sRGB like the rest of the
        // application palette, so they go through the same conversion.
        private static Geometry.Vec3 model_part_color (Geometry.Vec3 diffuse)
        {
            float red = diffuse.x < 0.0f ? 0.0f : (diffuse.x > 1.0f ? 1.0f : diffuse.x);
            float green = diffuse.y < 0.0f ? 0.0f : (diffuse.y > 1.0f ? 1.0f : diffuse.y);
            float blue = diffuse.z < 0.0f ? 0.0f : (diffuse.z > 1.0f ? 1.0f : diffuse.z);
            return linear_color (red, green, blue);
        }

        // Adds every mesh part of a parsed model, returning false when the
        // model has no usable geometry so the caller can keep its fallback.
        private static bool add_model_parts (SceneModel scene,
            ScenePartKind kind, uint source_id, ModelDefinition definition,
            ModelTransform transform, bool warning)
        {
            string? parse_error = null;
            var parsed = definition.parse_model (out parse_error);
            if (parsed == null || parsed.is_empty || transform == null) {
                return false;
            }
            bool added = false;
            foreach (var part in parsed.parts) {
                var mesh = transform.apply (part.mesh);
                if (mesh.index_count == 0) {
                    continue;
                }
                var color = warning
                    ? warning_furniture_color ()
                    : model_part_color (part.diffuse_color);
                scene.add (new ScenePart (kind, source_id, color, mesh));
                added = true;
            }
            return added;
        }

        private class ModelTransform : Object
        {
            public Geometry.Vec3 origin;
            public Geometry.Vec3 axis_x;
            public Geometry.Vec3 axis_y;
            public Geometry.Vec3 axis_z;
            public float scale_x = 1.0f;
            public float scale_y = 1.0f;
            public float scale_z = 1.0f;
            public ModelDefinition definition;

            public MeshData apply (MeshData source)
            {
                var mesh = new MeshData ();
                if (source == null || source.vertex_count == 0
                    || definition == null) {
                    return mesh;
                }
                double center_x = (definition.model_min.x
                    + definition.model_max.x) * 0.5;
                double center_z = (definition.model_min.z
                    + definition.model_max.z) * 0.5;
                double base_y = definition.model_min.y;
                for (int vertex = 0; vertex < source.vertex_count; vertex++) {
                    var position = source.position_at (vertex);
                    var normal = source.normal_at (vertex);
                    var uv = source.texture_coordinate_at (vertex);
                    float local_x = (float) ((position.x - center_x)
                        * scale_x);
                    float local_y = (float) ((position.y - base_y)
                        * scale_y);
                    float local_z = (float) ((position.z - center_z)
                        * scale_z);
                    float world_x = origin.x + axis_x.x * local_x
                        + axis_y.x * local_y + axis_z.x * local_z;
                    float world_y = origin.y + axis_x.y * local_x
                        + axis_y.y * local_y + axis_z.y * local_z;
                    float world_z = origin.z + axis_x.z * local_x
                        + axis_y.z * local_y + axis_z.z * local_z;
                    // Inverse-transpose of the basis+scale matrix preserves
                    // normals under non-uniform scaling.
                    float nx = normal.x / (float) Math.fmax (scale_x, 1e-6f);
                    float ny = normal.y / (float) Math.fmax (scale_y, 1e-6f);
                    float nz = normal.z / (float) Math.fmax (scale_z, 1e-6f);
                    float normal_world_x = axis_x.x * nx + axis_y.x * ny
                        + axis_z.x * nz;
                    float normal_world_y = axis_x.y * nx + axis_y.y * ny
                        + axis_z.y * nz;
                    float normal_world_z = axis_x.z * nx + axis_y.z * ny
                        + axis_z.z * nz;
                    var transformed = Geometry.Vec3 (normal_world_x,
                        normal_world_y, normal_world_z).normalized ();
                    mesh.add_vertex (Geometry.Vec3 (world_x, world_y, world_z),
                        transformed, uv.u, uv.v);
                }
                for (int index = 0; index < source.index_count; index++) {
                    mesh.add_index (source.index_at (index));
                }
                return mesh;
            }
        }

        private static ModelTransform? opening_model_mesh (Opening opening,
            ModelDefinition definition)
        {
            var wall = opening.wall;
            if (wall == null || wall.length <= 1e-6
                || definition.width <= 1e-6 || definition.height <= 1e-6) {
                return null;
            }
            double length = wall.length;
            double dir_x = (wall.end.x - wall.start.x) / length;
            double dir_y = (wall.end.y - wall.start.y) / length;
            var center = opening.center ();
            var transform = new ModelTransform ();
            transform.definition = definition;
            transform.origin = Geometry.Vec3 ((float) center.x,
                (float) opening.sill, (float) center.y);
            transform.axis_x = Geometry.Vec3 ((float) dir_x, 0.0f,
                (float) dir_y);
            transform.axis_y = Geometry.Vec3.up ();
            transform.axis_z = transform.axis_x.cross (transform.axis_y)
                .normalized ();
            float scale_x = (float) (opening.width / definition.width);
            float scale_y = (float) (opening.height / definition.height);
            transform.scale_x = scale_x;
            transform.scale_y = scale_y;
            transform.scale_z = (scale_x + scale_y) * 0.5f;
            return transform;
        }

        private static ModelTransform? point_model_mesh (FloorPlan plan,
            InstallationPoint point, ModelDefinition definition)
        {
            if (definition.width <= 1e-6 || definition.height <= 1e-6) {
                return null;
            }
            var transform = new ModelTransform ();
            transform.definition = definition;
            var axis_x = Geometry.Vec3 (1.0f, 0.0f, 0.0f);
            if (point.mount == InstallationMount.WALL) {
                var wall = plan.walls.wall_at (point.x, point.y, 0.35);
                if (wall != null && wall.length > 1e-6) {
                    double dir_x = (wall.end.x - wall.start.x) / wall.length;
                    double dir_y = (wall.end.y - wall.start.y) / wall.length;
                    axis_x = Geometry.Vec3 ((float) dir_x, 0.0f,
                        (float) dir_y);
                }
            }
            var axis_y = Geometry.Vec3.up ();
            transform.axis_x = axis_x;
            transform.axis_y = axis_y;
            transform.axis_z = axis_x.cross (axis_y).normalized ();
            // Center the model on the mounting point so wall-mounted plates
            // and fixtures sit at the configured height.
            transform.origin = Geometry.Vec3 ((float) point.x,
                (float) (point.height - definition.height * 0.5),
                (float) point.y);
            return transform;
        }

        // Maps a model mesh into the plan's world coordinates: centered on
        // the furniture footprint, scaled to its editable width/depth (height
        // scales with the mean footprint scale to keep proportions sane),
        // rotated and translated to the piece position.
        private static MeshData model_mesh (MeshData source, Furniture item,
            ModelDefinition model)
        {
            var mesh = new MeshData ();
            if (source == null || source.vertex_count == 0) {
                return mesh;
            }
            double source_width = model.width;
            double source_depth = model.depth;
            double source_height = model.height;
            double scale_x = source_width > 1e-6 ? item.width / source_width : 1.0;
            double scale_z = source_depth > 1e-6 ? item.depth / source_depth : 1.0;
            double scale_y = (scale_x + scale_z) * 0.5;
            double center_x = (model.model_min.x + model.model_max.x) * 0.5;
            double center_z = (model.model_min.z + model.model_max.z) * 0.5;
            double base_y = model.model_min.y;
            double radians = item.rotation_degrees * Math.PI / 180.0;
            float cosine = (float) Math.cos (radians);
            float sine = (float) Math.sin (radians);

            for (int vertex = 0; vertex < source.vertex_count; vertex++) {
                var position = source.position_at (vertex);
                var normal = source.normal_at (vertex);
                var uv = source.texture_coordinate_at (vertex);
                float local_x = (float) ((position.x - center_x) * scale_x);
                float local_y = (float) ((position.y - base_y) * scale_y);
                float local_z = (float) ((position.z - center_z) * scale_z);
                float world_x = (float) item.x + local_x * cosine
                    - local_z * sine;
                float world_z = (float) item.y + local_x * sine
                    + local_z * cosine;
                float normal_x = source_width > 1e-6
                    ? normal.x / (float) scale_x : normal.x;
                float normal_y = source_height > 1e-6
                    ? normal.y / (float) scale_y : normal.y;
                float normal_z = source_depth > 1e-6
                    ? normal.z / (float) scale_z : normal.z;
                float rotated_x = normal_x * cosine - normal_z * sine;
                float rotated_z = normal_x * sine + normal_z * cosine;
                var transformed_normal = Geometry.Vec3 (rotated_x, normal_y,
                    rotated_z).normalized ();
                mesh.add_vertex (Geometry.Vec3 (world_x, local_y, world_z),
                    transformed_normal, uv.u, uv.v);
            }
            for (int index = 0; index < source.index_count; index++) {
                mesh.add_index (source.index_at (index));
            }
            return mesh;
        }

        private static MeshData furniture_mesh (Furniture item)
        {
            float bottom = 0.0f;
            float height = FURNITURE_RECTANGLE_HEIGHT;
            switch (item.kind) {
            case FurnitureKind.POLYGON:
                height = FURNITURE_POLYGON_HEIGHT;
                break;
            case FurnitureKind.PAINTING:
                bottom = FURNITURE_PAINTING_ELEVATION;
                height = FURNITURE_PAINTING_HEIGHT;
                break;
            case FurnitureKind.SHELF:
                height = FURNITURE_SHELF_HEIGHT;
                break;
            default:
                height = FURNITURE_RECTANGLE_HEIGHT;
                break;
            }
            return PolygonMesh.extrude (item.outline (), bottom, bottom + height);
        }

        private static Geometry.Vec3 furniture_color (FurnitureKind kind)
        {
            switch (kind) {
            case FurnitureKind.POLYGON:
                return linear_color (0.50f, 0.45f, 0.60f);
            case FurnitureKind.PAINTING:
                return linear_color (0.78f, 0.61f, 0.36f);
            case FurnitureKind.SHELF:
                return linear_color (0.58f, 0.42f, 0.28f);
            default:
                return linear_color (0.43f, 0.53f, 0.64f);
            }
        }

        // sRGB to linear, so the shader's lighting and final gamma pass work
        // on the values they expect.
        private static Geometry.Vec3 linear_color (float red, float green,
            float blue)
        {
            return Geometry.Vec3 (Math.powf (red, 2.2f),
                Math.powf (green, 2.2f), Math.powf (blue, 2.2f));
        }
    }
}
