namespace Planly.Canvas {

    // Base class for every canvas shape. It centralizes the shared state
    // (selection, FLATTEN draw mode) and the status-bar text helpers.
    // Each concrete shape implements the geometry described by Drawable;
    // painting is delegated to renderers in the ui layer.
    public abstract class Shape : Object, Drawable
    {

        protected bool selected_flag = false;
        protected bool has_started_flag = false;
        protected DrawMode draw_mode = DrawMode.NORMAL;

        // Whether the shape draws its vertex handles (vertex editing mode,
        // entered with a double click in SELECT). False in transform mode.
        public bool vertex_handles_visible { get; set; default = false; }

        // Stroke width of the shape in logical pixels.
        public double line_width = 1.5;

        public bool is_selected {
            get {
                return selected_flag;
            }
        }

        public void set_selected(bool value)
        {
            selected_flag = value;
        }

        public bool has_started()
        {
            return has_started_flag;
        }

        // Enables FLATTEN mode while Shift is held. Subclasses may override
        // to add more behavior.
        public virtual void on_key_pressed(uint keyval)
        {
            if (keyval == Gdk.Key.Shift_L || keyval == Gdk.Key.Shift_R) {
                draw_mode = DrawMode.FLATTEN;
            }
        }

        public virtual void on_key_released(uint keyval)
        {
            draw_mode = DrawMode.NORMAL;
        }

        // Formats a magnitude with its pixel and meter equivalents.
        protected MetricLine metric_px_m(string label, double pixels)
        {
            return {
                       label,
                       "%.3f px".printf(pixels),
                       "%.3f m".printf(DrawingMath.convert_pixels_to_meters(pixels))
            };
        }

        // Formats a magnitude without a metric equivalent (e.g. angles).
        protected MetricLine metric_value(string label, string formatted)
        {
            return { label, formatted, "" };
        }

        // Status-bar text helpers, one per figure kind.
        // Example: "123.456 px" or "200 × 150 px".
        public virtual string get_size_px()
        {
            return "";
        }

        // Example: "0.617 m" or "1.000 × 0.750 m".
        public virtual string get_size_m()
        {
            return "";
        }

        // Area text. Empty for shapes without area (e.g. open lines).
        public virtual string get_area_m2()
        {
            return "";
        }

        // True when (x, y) falls on an editing handle (vertex). Shapes with
        // draggable vertices override this.
        public virtual bool has_handle_at(double x, double y)
        {
            return false;
        }

        // Moves the shape by (delta_x, delta_y) in logical coordinates.
        public virtual void translate(double delta_x, double delta_y)
        {
        }

        // Axis-aligned bounding box in logical coordinates.
        public virtual BBoxRect get_bbox()
        {
            return { 0.0, 0.0, 0.0, 0.0 };
        }

        // X anchor points for vertex snapping with Shift.
        public virtual double[] get_snap_xs()
        {
            return {};
        }

        // Y anchor points for vertex snapping with Shift.
        public virtual double[] get_snap_ys()
        {
            return {};
        }

        public abstract bool contains_point(double x, double y);
        public abstract MetricLine[] get_metrics();
        public abstract bool is_valid();

        // Mouse interaction — empty defaults (ISP): shapes that need it
        // override these.
        public virtual void on_mouse_pressed(double x, double y)
        {
        }

        public virtual void on_mouse_released(double x, double y)
        {
        }

        public virtual void on_mouse_dragged(double x, double y)
        {
        }
    }
}
