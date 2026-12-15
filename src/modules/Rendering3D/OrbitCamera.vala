namespace Planly.Rendering3D {

    // The viewport camera: it turns around a point of interest, which is how
    // anyone inspects the inside of a house they are laying out. The model is
    // the one Tarmac validated in track_editor, rewritten in Vala with the
    // same constants so orbiting and zooming feel identical.
    public class OrbitCamera : Object
    {

        public const float MAXIMUM_PITCH = 1.55f;
        public const float MINIMUM_DISTANCE = 1.0f;
        public const float MAXIMUM_DISTANCE = 25000.0f;
        public const float NEAR_PLANE = 0.05f;
        public const float FAR_PLANE = 40000.0f;
        public const float PAN_SPEED_PER_UNIT_DISTANCE = 0.0015f;
        public const float DOLLY_FACTOR_PER_STEP = 1.15f;
        public const float FRAMING_MARGIN = 1.1f;

        // Point the camera turns around, in world meters.
        private Geometry.Vec3 target_value;
        public Geometry.Vec3 target {
            get {
                return target_value;
            }
            set {
                target_value = value;
            }
        }

        public float yaw_radians { get; set; default = 0.0f; }

        private float pitch_value = 0.6f;
        private float distance_value = 12.0f;
        private float aspect_value = 1.0f;

        construct {
            target_value = Geometry.Vec3.zero ();
        }

        // Elevation above the horizon, clamped short of the poles because a
        // camera looking straight down has no defined heading.
        public float pitch_radians {
            get {
                return pitch_value;
            }
            set {
                pitch_value = value.clamp (-MAXIMUM_PITCH, MAXIMUM_PITCH);
            }
        }

        public float distance_to_target {
            get {
                return distance_value;
            }
            set {
                distance_value = value.clamp (MINIMUM_DISTANCE, MAXIMUM_DISTANCE);
            }
        }

        public float vertical_field_of_view_radians { get; set; default = 0.9f; }

        public float aspect_ratio {
            get {
                return aspect_value;
            }
            set {
                if (value > 0.0f) {
                    aspect_value = value;
                }
            }
        }

        public Geometry.Vec3 position () {
            float horizontal_radius = distance_value * Math.cosf (pitch_value);
            return target.add (Geometry.Vec3 (
                horizontal_radius * Math.sinf (yaw_radians),
                distance_value * Math.sinf (pitch_value),
                horizontal_radius * Math.cosf (yaw_radians)));
        }

        public Geometry.Mat4 view_matrix () {
            return Geometry.Mat4.look_at (position (), target, Geometry.Vec3.up ());
        }

        public Geometry.Mat4 projection_matrix () {
            return Geometry.Mat4.perspective (
                vertical_field_of_view_radians, aspect_value, NEAR_PLANE, FAR_PLANE);
        }

        // Combined projection * view, the matrix uploaded to every shader.
        public Geometry.Mat4 view_projection_matrix () {
            return projection_matrix ().multiply (view_matrix ());
        }

        public void orbit (float yaw_delta, float pitch_delta) {
            yaw_radians += yaw_delta;
            pitch_radians += pitch_delta;
        }

        // Slides the point of interest across the screen plane. The step
        // scales with distance so the world keeps up with the pointer.
        public void pan (float horizontal_delta, float vertical_delta) {
            var view = view_matrix ();
            var screen_right = Geometry.Vec3 (view.m[0], view.m[4], view.m[8]);
            var screen_up = Geometry.Vec3 (view.m[1], view.m[5], view.m[9]);

            float step = distance_value * PAN_SPEED_PER_UNIT_DISTANCE;
            target = target
                .add (screen_right.scale (-horizontal_delta * step))
                .add (screen_up.scale (vertical_delta * step));
        }

        // Moves towards or away from the target by a proportion of the
        // current distance.
        public void dolly (float steps) {
            distance_to_target = distance_value * Math.powf (DOLLY_FACTOR_PER_STEP, -steps);
        }

        // Turns the camera to stand along a world direction, looking back at
        // what it is turning around. Distance and target are left alone.
        public void look_along (Geometry.Vec3 direction) {
            var unit = direction.normalized ();
            if (unit.length_squared () <= 0.0f) {
                return;
            }
            pitch_radians = Math.asinf (unit.y.clamp (-1.0f, 1.0f));
            yaw_radians = Math.atan2f (unit.x, unit.z);
        }

        // Places the camera so a sphere of the given radius fills the view
        // comfortably.
        public void frame_sphere (Geometry.Vec3 centre, float radius) {
            if (radius <= 0.0f) {
                return;
            }
            target = centre;
            distance_to_target = radius / Math.sinf (vertical_field_of_view_radians * 0.5f) * FRAMING_MARGIN;
        }

        // Turns a pointer position, in widget pixels with the origin at the
        // top left corner, into a world-space ray.
        public Geometry.Ray screen_point_to_ray (float screen_x, float screen_y, float width, float height) {
            if (width <= 0.0f || height <= 0.0f) {
                return new Geometry.Ray (target, Geometry.Vec3 (0.0f, -1.0f, 0.0f));
            }

            var inverse = view_projection_matrix ().inverse ();

            // Clip space runs from -1 to 1 with the vertical axis pointing up,
            // the opposite of pixels.
            float clip_x = (screen_x / width) * 2.0f - 1.0f;
            float clip_y = 1.0f - (screen_y / height) * 2.0f;

            var near_world = inverse.transform_point (Geometry.Vec3 (clip_x, clip_y, -1.0f));
            var far_world = inverse.transform_point (Geometry.Vec3 (clip_x, clip_y, 1.0f));

            return new Geometry.Ray (near_world, far_world.subtract (near_world));
        }
    }
}
