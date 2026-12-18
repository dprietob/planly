namespace Planly.Domain {

    // A free-standing structural column: a rectangular prism placed by its
    // centre. Its footprint is axis aligned in plan; it does not move rooms
    // or walls.
    public class Column : Object
    {

        public const double DEFAULT_WIDTH = 0.30;
        public const double DEFAULT_DEPTH = 0.30;
        public const double MINIMUM_SIZE = 0.05;
        public const double MAXIMUM_SIZE = 10.0;
        public const double MINIMUM_HEIGHT = 0.1;
        public const double MAXIMUM_HEIGHT = 20.0;

        // Identifier assigned by the floor plan. Zero while detached.
        public uint id { get; internal set; default = 0; }

        public double x { get; internal set; default = 0.0; }
        public double y { get; internal set; default = 0.0; }
        public double width { get; internal set; default = DEFAULT_WIDTH; }
        public double depth { get; internal set; default = DEFAULT_DEPTH; }
        public double height { get; internal set; default = 2.5; }

        public Column (double x, double y)
        {
            this.x = x;
            this.y = y;
        }

        public Column.with_dimensions (double x, double y, double width,
            double depth, double height)
        {
            this.x = x;
            this.y = y;
            this.width = width;
            this.depth = depth;
            this.height = height;
        }

        public double minimum_x {
            get {
                return x - width / 2.0;
            }
        }

        public double maximum_x {
            get {
                return x + width / 2.0;
            }
        }

        public double minimum_y {
            get {
                return y - depth / 2.0;
            }
        }

        public double maximum_y {
            get {
                return y + depth / 2.0;
            }
        }

        // Footprint corners in drawing order.
        public PlanPoint[] outline ()
        {
            return {
                { minimum_x, minimum_y },
                { maximum_x, minimum_y },
                { maximum_x, maximum_y },
                { minimum_x, maximum_y }
            };
        }

        public bool contains (double point_x, double point_y, double tolerance)
        {
            return point_x >= minimum_x - tolerance
                && point_x <= maximum_x + tolerance
                && point_y >= minimum_y - tolerance
                && point_y <= maximum_y + tolerance;
        }
    }
}
