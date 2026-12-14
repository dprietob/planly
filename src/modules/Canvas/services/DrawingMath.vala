namespace Planly.Canvas {

    // Pure math helpers shared by the models: rounding, the pixel/meter
    // conversion of the canvas scale and the FLATTEN angle snapping.
    public class DrawingMath : Object
    {

        // Rounds a value to 3 decimals.
        public static float round(double value)
        {
            return (float) (Math.round(value * 1000.0) / 1000.0);
        }

        // Converts pixels to meters using the canvas scale.
        public static double convert_pixels_to_meters(double value)
        {
            return value / Wall.PIXELS_PER_METER;
        }

        // Snaps an angle in degrees to the nearest multiple of 45°.
        // Centralizes the FLATTEN logic used by Wall.
        public static double snap_angle_to_cardinal(double degrees)
        {
            if (degrees < 0)
                degrees += 360.0;
            if (degrees >= 23 && degrees < 68)
                return 45.0;
            else if (degrees >= 68 && degrees < 113)
                return 90.0;
            else if (degrees >= 113 && degrees < 158)
                return 135.0;
            else if (degrees >= 158 && degrees < 203)
                return 180.0;
            else if (degrees >= 203 && degrees < 248)
                return 225.0;
            else if (degrees >= 248 && degrees < 293)
                return 270.0;
            else if (degrees >= 293 && degrees < 338)
                return 315.0;
            else
                return 0.0;
        }
    }
}
