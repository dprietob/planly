using Planly.Geometry;

namespace Planly.Rendering3D {

    // Resolves a pointer ray against the selectable solids of the 3D scene.
    // Floors, trims, ceiling patches and lights are not selectable targets;
    // a click on them is treated as a click on empty space.
    public class ScenePicker : Object
    {

        public static bool is_selectable (ScenePartKind kind)
        {
            switch (kind) {
            case ScenePartKind.WALL:
            case ScenePartKind.COLUMN:
            case ScenePartKind.DOOR:
            case ScenePartKind.WINDOW:
            case ScenePartKind.FURNITURE:
            case ScenePartKind.INSTALLATION_POINT:
            case ScenePartKind.INSTALLATION_ROUTE:
                return true;
            default:
                return false;
            }
        }

        public static bool pick (SceneModel? scene, Ray ray,
            out ScenePartKind kind, out uint source_id)
        {
            kind = ScenePartKind.FLOOR;
            source_id = 0;
            if (scene == null || ray == null) {
                return false;
            }

            float best_distance = float.MAX;
            bool found = false;
            foreach (var part in scene.parts ()) {
                if (!is_selectable (part.kind)) {
                    continue;
                }
                Vec3 point;
                if (!ray.intersect_mesh (part.mesh, out point)) {
                    continue;
                }
                float distance = point.subtract (ray.origin).length ();
                if (distance < best_distance) {
                    best_distance = distance;
                    kind = part.kind;
                    source_id = part.source_id;
                    found = true;
                }
            }
            return found;
        }
    }
}
