using Planly.Domain;

namespace Planly.Editor {

    // Maps between plan meters and widget pixels.
    //
    // Two independent scales are involved: the plan's own drawing scale
    // (pixels per meter stored in the document) and the interaction zoom
    // applied on top of it. Keeping them separate means the project keeps
    // its real scale while the user zooms freely.
    //
    // The view never flips the Y axis: plan Y grows south, which is also
    // screen down, so a wall drawn downwards in the model is drawn downwards
    // on screen.
    public class PlanCamera : Object
    {

        public const double MINIMUM_ZOOM = 0.02;
        public const double MAXIMUM_ZOOM = 40.0;
        public const double DEFAULT_PLAN_SCALE = FloorPlan.DEFAULT_PIXELS_PER_METER;

        // Smallest on-screen distance between grid lines, in pixels.
        private const double GRID_TARGET_PIXELS = 28.0;

        private double plan_scale_value = DEFAULT_PLAN_SCALE;
        private double zoom_value = 1.0;
        private double pan_x_value = 0.0;
        private double pan_y_value = 0.0;

        public double plan_scale {
            get {
                return plan_scale_value;
            }
        }

        public double zoom {
            get {
                return zoom_value;
            }
        }

        // Screen pixels occupied by one meter at the current zoom.
        public double pixels_per_meter {
            get {
                return plan_scale_value * zoom_value;
            }
        }

        // Screen position of the plan origin.
        public double pan_x {
            get {
                return pan_x_value;
            }
        }

        public double pan_y {
            get {
                return pan_y_value;
            }
        }

        public void set_plan_scale (double pixels_per_meter)
        {
            plan_scale_value = pixels_per_meter.clamp (FloorPlan.MINIMUM_PIXELS_PER_METER,
                FloorPlan.MAXIMUM_PIXELS_PER_METER);
        }

        public void set_zoom (double zoom)
        {
            zoom_value = zoom.clamp (MINIMUM_ZOOM, MAXIMUM_ZOOM);
        }

        // Returns to the default 100 % view centered on the plan origin.
        public void reset ()
        {
            zoom_value = 1.0;
            pan_x_value = 0.0;
            pan_y_value = 0.0;
        }

        // Zooms by factor keeping the plan point under the screen position
        // (focus_x, focus_y) fixed, which is what wheel zoom should do.
        public void zoom_at (double focus_x, double focus_y, double factor)
        {
            double world_x = to_world_x (focus_x);
            double world_y = to_world_y (focus_y);
            set_zoom (zoom_value * factor);
            pan_x_value = focus_x - world_x * pixels_per_meter;
            pan_y_value = focus_y - world_y * pixels_per_meter;
        }

        // Zooms by factor around the centre of a viewport of the given size.
        public void zoom_around_center (double factor, int width, int height)
        {
            zoom_at (width / 2.0, height / 2.0, factor);
        }

        public void pan_by (double delta_x, double delta_y)
        {
            pan_x_value += delta_x;
            pan_y_value += delta_y;
        }

        public void center_on (double world_x, double world_y, int width, int height)
        {
            pan_x_value = width / 2.0 - world_x * pixels_per_meter;
            pan_y_value = height / 2.0 - world_y * pixels_per_meter;
        }

        // Fits a world bounding box into the viewport, leaving a margin in
        // pixels. Empty or tiny boxes get a sensible minimum extent so a new
        // plan is not zoomed to an absurd level.
        public void fit (double minimum_x, double minimum_y, double maximum_x,
            double maximum_y, int width, int height, double margin = 48.0)
        {
            double world_width = Math.fmax (maximum_x - minimum_x, 0.5);
            double world_height = Math.fmax (maximum_y - minimum_y, 0.5);
            double available_width = Math.fmax (width - 2.0 * margin, 40.0);
            double available_height = Math.fmax (height - 2.0 * margin, 40.0);

            double target = Math.fmin (available_width / world_width,
                available_height / world_height);
            set_zoom (target / plan_scale_value);
            center_on ((minimum_x + maximum_x) / 2.0, (minimum_y + maximum_y) / 2.0,
                width, height);
        }

        public double to_screen_x (double world_x)
        {
            return world_x * pixels_per_meter + pan_x_value;
        }

        public double to_screen_y (double world_y)
        {
            return world_y * pixels_per_meter + pan_y_value;
        }

        public double to_world_x (double screen_x)
        {
            return (screen_x - pan_x_value) / pixels_per_meter;
        }

        public double to_world_y (double screen_y)
        {
            return (screen_y - pan_y_value) / pixels_per_meter;
        }

        // World distance of one screen pixel, used for hit tolerances.
        public double meters_per_pixel ()
        {
            return 1.0 / pixels_per_meter;
        }

        // Grid step in meters chosen so lines stay comfortably separated at
        // any zoom: 1, 2 or 5 times a power of ten.
        public double grid_spacing ()
        {
            double raw = GRID_TARGET_PIXELS / pixels_per_meter;
            double magnitude = Math.pow (10.0, Math.floor (Math.log10 (raw)));
            double normalized = raw / magnitude;
            double step;
            if (normalized <= 1.0) {
                step = 1.0;
            } else if (normalized <= 2.0) {
                step = 2.0;
            } else if (normalized <= 5.0) {
                step = 5.0;
            } else {
                step = 10.0;
            }
            return step * magnitude;
        }
    }
}
