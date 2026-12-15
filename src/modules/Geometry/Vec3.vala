namespace Planly.Geometry {

    // A point or direction in 3D space, in meters. The world is right-handed
    // with X pointing east, Y up and Z pointing south: the 2D floor plan is
    // the XY plane with Y growing towards the bottom of the screen, so a
    // plan point (x, y) becomes the world point (x, 0, y).
    public struct Vec3
    {
        public float x;
        public float y;
        public float z;

        public Vec3 (float x, float y, float z)
        {
            this.x = x;
            this.y = y;
            this.z = z;
        }

        public static Vec3 zero ()
        {
            return Vec3 (0.0f, 0.0f, 0.0f);
        }

        public static Vec3 up ()
        {
            return Vec3 (0.0f, 1.0f, 0.0f);
        }

        public Vec3 add (Vec3 other)
        {
            return Vec3 (x + other.x, y + other.y, z + other.z);
        }

        public Vec3 subtract (Vec3 other)
        {
            return Vec3 (x - other.x, y - other.y, z - other.z);
        }

        public Vec3 scale (float factor)
        {
            return Vec3 (x * factor, y * factor, z * factor);
        }

        public float dot (Vec3 other)
        {
            return x * other.x + y * other.y + z * other.z;
        }

        public Vec3 cross (Vec3 other)
        {
            return Vec3 (y * other.z - z * other.y,
                z * other.x - x * other.z,
                x * other.y - y * other.x);
        }

        public float length_squared ()
        {
            return dot (this);
        }

        public float length ()
        {
            return Math.sqrtf (length_squared ());
        }

        // Unit vector in the same direction. A zero vector has no direction:
        // it returns zero instead of NaN so geometry code can stay total.
        public Vec3 normalized ()
        {
            float magnitude = length ();
            if (magnitude <= 0.0f) {
                return Vec3.zero ();
            }
            return scale (1.0f / magnitude);
        }

        public bool is_finite ()
        {
            return x.is_finite () && y.is_finite () && z.is_finite ();
        }
    }
}
