namespace Planly.Canvas {

    // One row of the metrics panel: a label with its formatted value in
    // pixels and, when it has a metric equivalent, in meters. The meter
    // value is empty for magnitudes without one (e.g. angles).
    public struct MetricLine
    {
        public string label;
        public string value_px;
        public string value_m;
    }

    // Axis-aligned bounding box of a shape, used by the selection overlay
    // and by the transform calculations.
    public struct BBoxRect
    {
        public double x;
        public double y;
        public double w;
        public double h;
    }

    // Contract every drawable object on the canvas must fulfil: hit
    // testing, metrics and interaction. Rendering is not part of the
    // contract — painters live in the ui layer (WallRenderer).
    public interface Drawable : Object
    {

        public abstract bool contains_point(double x, double y);

        public abstract MetricLine[] get_metrics();

        public abstract bool is_selected { get; }
        public abstract void set_selected(bool selected);

        // True once the first drag event has happened.
        public abstract bool has_started();

        // True when the shape has enough dimensions to be kept on the
        // canvas (avoids storing degenerate shapes).
        public abstract bool is_valid();

        public abstract void on_mouse_pressed(double x, double y);
        public abstract void on_mouse_released(double x, double y);
        public abstract void on_mouse_dragged(double x, double y);

        public abstract void on_key_pressed(uint keyval);
        public abstract void on_key_released(uint keyval);
    }
}
