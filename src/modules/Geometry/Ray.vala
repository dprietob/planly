namespace Planly.Geometry {

    // A half-line in world space, used to resolve what the pointer is over
    // and to find where a click lands on the floor.
    public class Ray : Object
    {

        public Vec3 origin;
        public Vec3 direction;

        public Ray (Vec3 origin, Vec3 direction)
        {
            this.origin = origin;
            this.direction = direction;
        }

        public Vec3 point_at (float distance)
        {
            return origin.add (direction.scale (distance));
        }

        // Distance along the ray to the horizontal plane at height y, or a
        // negative value when the ray is parallel to the plane or the plane
        // lies behind the origin.
        public float intersect_horizontal_plane (float y)
        {
            if (Math.fabsf (direction.y) < 1e-6f) {
                return -1.0f;
            }
            float distance = (y - origin.y) / direction.y;
            return distance >= 0.0f ? distance : -1.0f;
        }

        // Distance along the ray to an arbitrary plane defined by a point
        // and a normal, or a negative value when parallel or behind it.
        public float intersect_plane (Vec3 plane_point, Vec3 plane_normal)
        {
            float denominator = direction.dot (plane_normal);
            if (Math.fabsf (denominator) < 1e-6f) {
                return -1.0f;
            }
            float distance = plane_point.subtract (origin).dot (plane_normal)
                / denominator;
            return distance >= 0.0f ? distance : -1.0f;
        }

        // Two-sided Moller-Trumbore intersection with one triangle. Returns
        // true and the ray parameter when the ray hits the triangle in front
        // of the origin.
        public bool intersect_triangle (Vec3 a, Vec3 b, Vec3 c,
            out float distance)
        {
            distance = 0.0f;
            var edge_1 = b.subtract (a);
            var edge_2 = c.subtract (a);
            var p_vector = direction.cross (edge_2);
            float determinant = edge_1.dot (p_vector);
            if (Math.fabsf (determinant) < 1e-7f) {
                return false;
            }
            float inverse = 1.0f / determinant;
            var t_vector = origin.subtract (a);
            float u = t_vector.dot (p_vector) * inverse;
            if (u < 0.0f || u > 1.0f) {
                return false;
            }
            var q_vector = t_vector.cross (edge_1);
            float v = direction.dot (q_vector) * inverse;
            if (v < 0.0f || u + v > 1.0f) {
                return false;
            }
            float hit = edge_2.dot (q_vector) * inverse;
            if (hit < 1e-5f) {
                return false;
            }
            distance = hit;
            return true;
        }

        // Nearest triangle of a mesh hit by the ray.
        public bool intersect_mesh (MeshData mesh, out Vec3 point)
        {
            point = Vec3.zero ();
            if (mesh == null || mesh.triangle_count == 0) {
                return false;
            }
            float best = float.MAX;
            bool found = false;
            for (int triangle = 0; triangle < mesh.triangle_count; triangle++) {
                int start = triangle * 3;
                var a = mesh.position_at ((int) mesh.index_at (start));
                var b = mesh.position_at ((int) mesh.index_at (start + 1));
                var c = mesh.position_at ((int) mesh.index_at (start + 2));
                float distance;
                if (!intersect_triangle (a, b, c, out distance)) {
                    continue;
                }
                if (distance < best) {
                    best = distance;
                    found = true;
                }
            }
            if (!found) {
                return false;
            }
            point = origin.add (direction.scale (best));
            return true;
        }
    }
}
