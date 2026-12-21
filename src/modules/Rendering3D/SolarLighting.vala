using Planly.Geometry;

namespace Planly.Rendering3D {

    // Direction and strength of the sun for a plan at a given local hour and
    // orientation. The model is intentionally simple: the sun rises in the
    // east at 06:00, reaches its highest point due south at 12:00 and sets
    // in the west at 18:00, which is enough to estimate how daylight enters
    // through windows and doors without asking for a geographical location.
    public class SunPosition : Object
    {

        // Unit vector pointing from the scene towards the sun.
        public Vec3 direction { get; construct; default = Vec3.up (); }
        // Direct sunlight strength in 0..1.
        public float intensity { get; construct; default = 0.0f; }
        // Overall daylight in 0..1, used to scale ambient light.
        public float daylight { get; construct; default = 0.0f; }
        public double elevation_degrees { get; construct; default = 0.0; }
        public double azimuth_degrees { get; construct; default = 0.0; }
        public Vec3 light_color { get; construct; default = new Vec3 (1.0f, 0.96f, 0.88f); }

        public bool is_night {
            get {
                return intensity <= 0.001f;
            }
        }

        public SunPosition (Vec3 direction, float intensity, float daylight,
            double elevation_degrees, double azimuth_degrees, Vec3 light_color)
        {
            Object (direction: direction, intensity: intensity,
                daylight: daylight, elevation_degrees: elevation_degrees,
                azimuth_degrees: azimuth_degrees, light_color: light_color);
        }
    }

    public class SolarLighting : Object
    {

        public const double SUNRISE_HOUR = 6.0;
        public const double SUNSET_HOUR = 18.0;
        public const double NOON_HOUR = 12.0;
        public const double MAX_ALTITUDE_DEGREES = 65.0;

        public static double daylight_fraction (double hour)
        {
            if (hour <= SUNRISE_HOUR || hour >= SUNSET_HOUR) {
                return 0.0;
            }
            double progress = (hour - SUNRISE_HOUR)
                / (SUNSET_HOUR - SUNRISE_HOUR);
            return Math.fmax (0.0, Math.sin (progress * Math.PI));
        }

        public static SunPosition compute (double hour, double orientation_degrees)
        {
            double clamped_hour = hour.clamp (0.0, 24.0);
            double fraction = daylight_fraction (clamped_hour);
            if (fraction <= 1e-6) {
                return new SunPosition (Vec3.up (), 0.0f, 0.0f, 0.0, 0.0,
                    new Vec3 (1.0f, 0.96f, 0.88f));
            }

            double progress = (clamped_hour - SUNRISE_HOUR)
                / (SUNSET_HOUR - SUNRISE_HOUR);
            double altitude = fraction
                * MAX_ALTITUDE_DEGREES * Math.PI / 180.0;
            // Compass bearing of the sun: 90° (east) at sunrise, 180° (south)
            // at noon and 270° (west) at sunset.
            double sun_azimuth = 90.0 + 180.0 * progress;
            double world_azimuth = (sun_azimuth - orientation_degrees)
                * Math.PI / 180.0;

            // World X is east, Z is south and the top of the plan (-Z) has
            // the project orientation bearing.
            double horizontal_x = Math.sin (world_azimuth);
            double horizontal_z = -Math.cos (world_azimuth);
            double horizontal_length = Math.cos (altitude);
            var direction = new Vec3 (
                (float) (horizontal_x * horizontal_length),
                (float) Math.sin (altitude),
                (float) (horizontal_z * horizontal_length)).normalized ();

            double altitude_sine = Math.sin (altitude);
            float intensity = (float) Math.fmin (1.0,
                altitude_sine * 1.6);
            float daylight = (float) fraction;
            double elevation = altitude * 180.0 / Math.PI;

            // Low sun is warmer; noon is close to neutral daylight.
            float warmth = (float) Math.fmax (0.0,
                1.0 - altitude_sine / Math.sin (MAX_ALTITUDE_DEGREES
                    * Math.PI / 180.0));
            var light_color = new Vec3 (
                1.0f,
                0.88f + 0.08f * (1.0f - warmth),
                0.68f + 0.20f * (1.0f - warmth));

            return new SunPosition (direction, intensity, daylight,
                elevation, sun_azimuth, light_color);
        }

        public static SunPosition for_plan (Planly.Domain.FloorPlan plan)
        {
            if (plan == null) {
                return compute (NOON_HOUR, 0.0);
            }
            return compute (plan.sun_hour, plan.orientation_degrees);
        }
    }
}
