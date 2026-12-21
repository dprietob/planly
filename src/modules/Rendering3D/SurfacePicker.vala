using Planly.Domain;
using Planly.Geometry;

namespace Planly.Rendering3D {

    // Resolves a pointer ray against the 3D scene model so installations can
    // be placed by clicking the visible walls, floors and ceiling. It works
    // on the CPU scene and stays GL-free so the mapping from a ray to plan
    // coordinates and mounting surface is unit tested.
    public class SurfacePicker : Object
    {

        public const float FLOOR_TOLERANCE = 0.04f;
        public const float CEILING_DIRECTION_EPSILON = 1e-5f;

        public static bool pick (SceneModel? scene, Ray ray,
            float ceiling_height, out double x, out double y,
            out double height, out InstallationMount mount)
        {
            x = 0.0;
            y = 0.0;
            height = 0.0;
            mount = InstallationMount.FLOOR;
            if (ray == null) {
                return false;
            }

            float best_distance = float.MAX;
            bool found = false;
            Vec3 best_point = Vec3.zero ();
            ScenePartKind best_kind = ScenePartKind.FLOOR;

            if (scene != null) {
                foreach (var part in scene.parts ()) {
                    if (part.kind == ScenePartKind.SUN_PATCH) {
                        continue;
                    }
                    Vec3 point;
                    if (!ray.intersect_mesh (part.mesh, out point)) {
                        continue;
                    }
                    float distance = point.subtract (ray.origin).length ();
                    if (distance < best_distance) {
                        best_distance = distance;
                        best_point = point;
                        best_kind = part.kind;
                        found = true;
                    }
                }
            }

            // The scene has no ceiling slab, so upward rays are resolved
            // against the horizontal ceiling plane at the tallest wall.
            if (ceiling_height > CEILING_DIRECTION_EPSILON
                && ray.direction.y > CEILING_DIRECTION_EPSILON) {
                float ceiling_distance = ray.intersect_horizontal_plane (
                    ceiling_height);
                if (ceiling_distance >= 0.0f) {
                    var ceiling_point = ray.point_at (ceiling_distance);
                    float distance = ceiling_point.subtract (ray.origin).length ();
                    if (!found || distance < best_distance) {
                        x = ceiling_point.x;
                        y = ceiling_point.z;
                        height = ceiling_height;
                        mount = InstallationMount.CEILING;
                        return true;
                    }
                }
            }

            if (found) {
                x = best_point.x;
                y = best_point.z;
                height = best_point.y.clamp (0.0f,
                    (float) InstallationPoint.MAXIMUM_HEIGHT);
                mount = best_kind == ScenePartKind.FLOOR
                    || best_point.y <= FLOOR_TOLERANCE
                    ? InstallationMount.FLOOR : InstallationMount.WALL;
                return true;
            }

            float floor_distance = ray.intersect_horizontal_plane (0.0f);
            if (floor_distance < 0.0f) {
                return false;
            }
            var floor_point = ray.point_at (floor_distance);
            x = floor_point.x;
            y = floor_point.z;
            height = 0.0;
            mount = InstallationMount.FLOOR;
            return true;
        }
    }
}
