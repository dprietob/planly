namespace Planly.Domain {

    // A straight wall between two shared nodes. The segment stores only the
    // centre line (from, to) plus its thickness and height; every derived
    // measurement (length, angle, closure of rooms) comes from the graph.
    //
    // Angles are expressed in degrees over the plan plane: 0 points east
    // (+X) and grow towards south (+Y), matching the screen orientation of
    // the 2D view.
    public class WallSegment : Object
    {

        public const double DEFAULT_THICKNESS = 0.12;
        public const double DEFAULT_HEIGHT = 2.5;

        // Identifier assigned by the graph. Zero while detached.
        public uint id { get; internal set; default = 0; }

        public Node start { get; private set; }
        public Node end { get; private set; }

        private double thickness_value = DEFAULT_THICKNESS;
        private double height_value = DEFAULT_HEIGHT;

        public double thickness {
            get {
                return thickness_value;
            }
            set {
                thickness_value = value;
            }
        }

        public double height {
            get {
                return height_value;
            }
            set {
                height_value = value;
            }
        }

        public WallSegment (Node start, Node end)
        {
            this.start = start;
            this.end = end;
        }

        public WallSegment.with_dimensions (Node start, Node end, double thickness, double height)
        {
            this.start = start;
            this.end = end;
            this.thickness = thickness;
            this.height = height;
        }

        public double length {
            get {
                return start.distance_to (end);
            }
        }

        public double angle_degrees {
            get {
                double degrees = Math.atan2 (end.y - start.y, end.x - start.x) * 180.0 / Math.PI;
                return normalize_degrees (degrees);
            }
        }

        public double midpoint_x {
            get {
                return (start.x + end.x) / 2.0;
            }
        }

        public double midpoint_y {
            get {
                return (start.y + end.y) / 2.0;
            }
        }

        // The four corners of the drawn wall body (centre line expanded by
        // half the thickness), in drawing order: start-left, end-left,
        // end-right, start-right.
        public PlanPoint[] outline ()
        {
            double delta_x = end.x - start.x;
            double delta_y = end.y - start.y;
            double length = Math.sqrt (delta_x * delta_x + delta_y * delta_y);
            PlanPoint[] corners = {};
            if (length <= 0.0) {
                return corners;
            }

            double half = thickness / 2.0;
            double normal_x = -delta_y / length * half;
            double normal_y = delta_x / length * half;

            PlanPoint start_left = { start.x + normal_x, start.y + normal_y };
            PlanPoint end_left = { end.x + normal_x, end.y + normal_y };
            PlanPoint end_right = { end.x - normal_x, end.y - normal_y };
            PlanPoint start_right = { start.x - normal_x, start.y - normal_y };
            corners += start_left;
            corners += end_left;
            corners += end_right;
            corners += start_right;
            return corners;
        }

        // Point at a distance along the wall from start and a lateral offset
        // from the centreline. Positive lateral goes to the left of the
        // start-to-end direction, matching outline()'s left corners.
        public PlanPoint point_at (double offset, double lateral)
        {
            double delta_x = end.x - start.x;
            double delta_y = end.y - start.y;
            double length = Math.sqrt (delta_x * delta_x + delta_y * delta_y);
            if (length <= 0.0) {
                return { start.x, start.y };
            }
            double unit_x = delta_x / length;
            double unit_y = delta_y / length;
            return {
                start.x + unit_x * offset - unit_y * lateral,
                start.y + unit_y * offset + unit_x * lateral
            };
        }

        // Distance of the projection of (x, y) along the infinite wall line
        // measured from start, in meters. Can be negative or longer than the
        // wall.
        public double offset_at (double x, double y)
        {
            double delta_x = end.x - start.x;
            double delta_y = end.y - start.y;
            double length = Math.sqrt (delta_x * delta_x + delta_y * delta_y);
            if (length <= 0.0) {
                return 0.0;
            }
            return ((x - start.x) * delta_x + (y - start.y) * delta_y) / length;
        }

        // Signed distance of (x, y) from the wall centreline, positive on
        // the left of the start-to-end direction.
        public double lateral_at (double x, double y)
        {
            double delta_x = end.x - start.x;
            double delta_y = end.y - start.y;
            double length = Math.sqrt (delta_x * delta_x + delta_y * delta_y);
            if (length <= 0.0) {
                return 0.0;
            }
            return ((x - start.x) * (-delta_y) + (y - start.y) * delta_x) / length;
        }

        // The other end of the wall, or null when the node does not belong to it.
        public Node? other_end (Node node)
        {
            if (node == start) {
                return end;
            }
            if (node == end) {
                return start;
            }
            return null;
        }

        public bool touches (Node node)
        {
            return node == start || node == end;
        }

        // Interior angle at a shared vertex between two walls, in degrees
        // (0..180). Used by the 2D view to annotate wall joins.
        public static double angle_between (Node vertex, Node first, Node second)
        {
            double first_x = first.x - vertex.x;
            double first_y = first.y - vertex.y;
            double second_x = second.x - vertex.x;
            double second_y = second.y - vertex.y;
            double first_length = Math.sqrt (first_x * first_x + first_y * first_y);
            double second_length = Math.sqrt (second_x * second_x + second_y * second_y);
            if (first_length <= 0.0 || second_length <= 0.0) {
                return 0.0;
            }
            double cosine = (first_x * second_x + first_y * second_y) / (first_length * second_length);
            cosine = cosine.clamp (-1.0, 1.0);
            return Math.acos (cosine) * 180.0 / Math.PI;
        }

        // The same point expressed as a direction: 0..360 degrees.
        public static double direction_degrees (double delta_x, double delta_y)
        {
            return normalize_degrees (Math.atan2 (delta_y, delta_x) * 180.0 / Math.PI);
        }

        // Wraps an angle into [0, 360).
        public static double normalize_degrees (double degrees)
        {
            double wrapped = degrees % 360.0;
            if (wrapped < 0.0) {
                wrapped += 360.0;
            }
            return wrapped;
        }

        internal void set_endpoints (Node start, Node end)
        {
            this.start = start;
            this.end = end;
        }
    }
}
