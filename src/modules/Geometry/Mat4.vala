namespace Planly.Geometry {

    // A 4x4 transformation matrix stored column-major, which is the layout
    // OpenGL expects in glUniformMatrix4fv without transposing. Vector
    // convention is column vectors: transformed = matrix * vector, matching
    // GLSL, so the combined view-projection is projection * view.
    //
    // It is a class, not a struct, because it owns a 16-element array and
    // it is always used through local variables; mutation is deliberate and
    // restricted to the named builders below.
    public class Mat4
    {

        public float[] m;

        public Mat4 ()
        {
            m = new float[16];
        }

        public static Mat4 identity ()
        {
            var result = new Mat4 ();
            result.m[0] = 1.0f;
            result.m[5] = 1.0f;
            result.m[10] = 1.0f;
            result.m[15] = 1.0f;
            return result;
        }

        public static Mat4 translation (Vec3 offset)
        {
            var result = Mat4.identity ();
            result.m[12] = offset.x;
            result.m[13] = offset.y;
            result.m[14] = offset.z;
            return result;
        }

        public static Mat4 scaling (Vec3 factor)
        {
            var result = Mat4.identity ();
            result.m[0] = factor.x;
            result.m[5] = factor.y;
            result.m[10] = factor.z;
            return result;
        }

        public static Mat4 rotation_x (float radians)
        {
            float cosine = Math.cosf (radians);
            float sine = Math.sinf (radians);
            var result = Mat4.identity ();
            result.m[5] = cosine;
            result.m[6] = sine;
            result.m[9] = -sine;
            result.m[10] = cosine;
            return result;
        }

        public static Mat4 rotation_y (float radians)
        {
            float cosine = Math.cosf (radians);
            float sine = Math.sinf (radians);
            var result = Mat4.identity ();
            result.m[0] = cosine;
            result.m[2] = -sine;
            result.m[8] = sine;
            result.m[10] = cosine;
            return result;
        }

        public static Mat4 rotation_z (float radians)
        {
            float cosine = Math.cosf (radians);
            float sine = Math.sinf (radians);
            var result = Mat4.identity ();
            result.m[0] = cosine;
            result.m[1] = sine;
            result.m[4] = -sine;
            result.m[5] = cosine;
            return result;
        }

        // Right-handed look-at view matrix: the camera sits at eye and looks
        // towards target with up roughly pointing to the sky.
        public static Mat4 look_at (Vec3 eye, Vec3 target, Vec3 up)
        {
            Vec3 forward = target.subtract (eye).normalized ();
            Vec3 side = forward.cross (up).normalized ();
            Vec3 camera_up = side.cross (forward);

            var result = Mat4.identity ();
            result.m[0] = side.x;
            result.m[1] = camera_up.x;
            result.m[2] = -forward.x;
            result.m[3] = 0.0f;
            result.m[4] = side.y;
            result.m[5] = camera_up.y;
            result.m[6] = -forward.y;
            result.m[7] = 0.0f;
            result.m[8] = side.z;
            result.m[9] = camera_up.z;
            result.m[10] = -forward.z;
            result.m[11] = 0.0f;
            result.m[12] = -side.dot (eye);
            result.m[13] = -camera_up.dot (eye);
            result.m[14] = forward.dot (eye);
            result.m[15] = 1.0f;
            return result;
        }

        // Perspective projection with a vertical field of view in radians.
        public static Mat4 perspective (float vertical_field_of_view, float aspect, float near, float far)
        {
            var result = new Mat4 ();
            float focal = 1.0f / Math.tanf (vertical_field_of_view * 0.5f);
            result.m[0] = focal / aspect;
            result.m[5] = focal;
            result.m[10] = (far + near) / (near - far);
            result.m[11] = -1.0f;
            result.m[14] = (2.0f * far * near) / (near - far);
            return result;
        }

        // Matrix product this * other.
        public Mat4 multiply (Mat4 other)
        {
            var result = new Mat4 ();
            for (int column = 0; column < 4; column++) {
                for (int row = 0; row < 4; row++) {
                    float sum = 0.0f;
                    for (int k = 0; k < 4; k++) {
                        sum += m[k * 4 + row] * other.m[column * 4 + k];
                    }
                    result.m[column * 4 + row] = sum;
                }
            }
            return result;
        }

        public Vec3 transform_point (Vec3 point)
        {
            float x = m[0] * point.x + m[4] * point.y + m[8] * point.z + m[12];
            float y = m[1] * point.x + m[5] * point.y + m[9] * point.z + m[13];
            float z = m[2] * point.x + m[6] * point.y + m[10] * point.z + m[14];
            float w = m[3] * point.x + m[7] * point.y + m[11] * point.z + m[15];
            if (Math.fabsf (w) > 0.000001f) {
                return Vec3 (x / w, y / w, z / w);
            }
            return Vec3 (x, y, z);
        }

        public Vec3 transform_direction (Vec3 direction)
        {
            return Vec3 (m[0] * direction.x + m[4] * direction.y + m[8] * direction.z,
                m[1] * direction.x + m[5] * direction.y + m[9] * direction.z,
                m[2] * direction.x + m[6] * direction.y + m[10] * direction.z);
        }

        // General 4x4 inverse. Returns the identity when the matrix is
        // singular, which keeps callers free of null checks: an invalid
        // camera is a bug to find elsewhere, not a crash here.
        public Mat4 inverse ()
        {
            var a = new float[16];
            var inv = new float[16];
            float determinant;

            a[0] = m[0]; a[1] = m[1]; a[2] = m[2]; a[3] = m[3];
            a[4] = m[4]; a[5] = m[5]; a[6] = m[6]; a[7] = m[7];
            a[8] = m[8]; a[9] = m[9]; a[10] = m[10]; a[11] = m[11];
            a[12] = m[12]; a[13] = m[13]; a[14] = m[14]; a[15] = m[15];

            inv[0] = a[5] * a[10] * a[15] - a[5] * a[11] * a[14] - a[9] * a[6] * a[15]
                + a[9] * a[7] * a[14] + a[13] * a[6] * a[11] - a[13] * a[7] * a[10];
            inv[4] = -a[4] * a[10] * a[15] + a[4] * a[11] * a[14] + a[8] * a[6] * a[15]
                - a[8] * a[7] * a[14] - a[12] * a[6] * a[11] + a[12] * a[7] * a[10];
            inv[8] = a[4] * a[9] * a[15] - a[4] * a[11] * a[13] - a[8] * a[5] * a[15]
                + a[8] * a[7] * a[13] + a[12] * a[5] * a[11] - a[12] * a[7] * a[9];
            inv[12] = -a[4] * a[9] * a[14] + a[4] * a[10] * a[13] + a[8] * a[5] * a[14]
                - a[8] * a[6] * a[13] - a[12] * a[5] * a[10] + a[12] * a[6] * a[9];
            inv[1] = -a[1] * a[10] * a[15] + a[1] * a[11] * a[14] + a[9] * a[2] * a[15]
                - a[9] * a[3] * a[14] - a[13] * a[2] * a[11] + a[13] * a[3] * a[10];
            inv[5] = a[0] * a[10] * a[15] - a[0] * a[11] * a[14] - a[8] * a[2] * a[15]
                + a[8] * a[3] * a[14] + a[12] * a[2] * a[11] - a[12] * a[3] * a[10];
            inv[9] = -a[0] * a[9] * a[15] + a[0] * a[11] * a[13] + a[8] * a[1] * a[15]
                - a[8] * a[3] * a[13] - a[12] * a[1] * a[11] + a[12] * a[3] * a[9];
            inv[13] = a[0] * a[9] * a[14] - a[0] * a[10] * a[13] - a[8] * a[1] * a[14]
                + a[8] * a[2] * a[13] + a[12] * a[1] * a[10] - a[12] * a[2] * a[9];
            inv[2] = a[1] * a[6] * a[15] - a[1] * a[7] * a[14] - a[5] * a[2] * a[15]
                + a[5] * a[3] * a[14] + a[13] * a[2] * a[7] - a[13] * a[3] * a[6];
            inv[6] = -a[0] * a[6] * a[15] + a[0] * a[7] * a[14] + a[4] * a[2] * a[15]
                - a[4] * a[3] * a[14] - a[12] * a[2] * a[7] + a[12] * a[3] * a[6];
            inv[10] = a[0] * a[5] * a[15] - a[0] * a[7] * a[13] - a[4] * a[1] * a[15]
                + a[4] * a[3] * a[13] + a[12] * a[1] * a[7] - a[12] * a[3] * a[5];
            inv[14] = -a[0] * a[5] * a[14] + a[0] * a[6] * a[13] + a[4] * a[1] * a[14]
                - a[4] * a[2] * a[13] - a[12] * a[1] * a[6] + a[12] * a[2] * a[5];
            inv[3] = -a[1] * a[6] * a[11] + a[1] * a[7] * a[10] + a[5] * a[2] * a[11]
                - a[5] * a[3] * a[10] - a[9] * a[2] * a[7] + a[9] * a[3] * a[6];
            inv[7] = a[0] * a[6] * a[11] - a[0] * a[7] * a[10] - a[4] * a[2] * a[11]
                + a[4] * a[3] * a[10] + a[8] * a[2] * a[7] - a[8] * a[3] * a[6];
            inv[11] = -a[0] * a[5] * a[11] + a[0] * a[7] * a[9] + a[4] * a[1] * a[11]
                - a[4] * a[3] * a[9] - a[8] * a[1] * a[7] + a[8] * a[3] * a[5];
            inv[15] = a[0] * a[5] * a[10] - a[0] * a[6] * a[9] - a[4] * a[1] * a[10]
                + a[4] * a[2] * a[9] + a[8] * a[1] * a[6] - a[8] * a[2] * a[5];

            determinant = a[0] * inv[0] + a[1] * inv[4] + a[2] * inv[8] + a[3] * inv[12];
            if (Math.fabsf (determinant) <= 1e-12f) {
                return Mat4.identity ();
            }

            var result = new Mat4 ();
            float factor = 1.0f / determinant;
            for (int i = 0; i < 16; i++) {
                result.m[i] = inv[i] * factor;
            }
            return result;
        }
    }
}
