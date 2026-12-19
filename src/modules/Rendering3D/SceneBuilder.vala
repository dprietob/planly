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
        FURNITURE = 5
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
        public Geometry.MeshData mesh { get; private set; }

        public ScenePart (ScenePartKind kind, uint source_id,
            Geometry.Vec3 color, Geometry.MeshData mesh)
        {
            Object (kind: kind, source_id: source_id, color: color);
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
                if (part.mesh.vertex_count == 0) {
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
                model.add (new ScenePart (ScenePartKind.FLOOR, 0,
                    linear_color (0.74f, 0.64f, 0.51f), mesh));
            }

            foreach (var wall in plan.walls.walls ()) {
                var openings = plan.walls.openings_on (wall);
                var mesh = WallGeometry.wall_mesh (wall, openings);
                model.add (new ScenePart (ScenePartKind.WALL, wall.id,
                    linear_color (0.87f, 0.85f, 0.81f), mesh));
            }

            foreach (var opening in plan.walls.openings ()) {
                var mesh = opening_panel_mesh (opening);
                bool is_door = opening.kind == OpeningKind.DOOR;
                model.add (new ScenePart (
                    is_door ? ScenePartKind.DOOR : ScenePartKind.WINDOW,
                    opening.id,
                    is_door
                        ? linear_color (0.55f, 0.35f, 0.22f)
                        : linear_color (0.55f, 0.72f, 0.84f),
                    mesh));
            }

            foreach (var column in plan.columns ()) {
                var mesh = WallGeometry.column_mesh (column);
                model.add (new ScenePart (ScenePartKind.COLUMN, column.id,
                    linear_color (0.77f, 0.76f, 0.73f), mesh));
            }

            foreach (var item in plan.furniture ()) {
                var mesh = furniture_mesh (item);
                model.add (new ScenePart (ScenePartKind.FURNITURE, item.id,
                    furniture_color (item.kind), mesh));
            }

            return model;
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
