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
    }
}
