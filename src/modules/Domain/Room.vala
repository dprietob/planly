namespace Planly.Domain {

    // A point of a room outline, in meters. Rooms are derived from the wall
    // graph, so they are plain values instead of graph nodes.
    public struct PlanPoint
    {
        public double x;
        public double y;
    }

    // A closed room derived from the walls: the ordered outline of its
    // boundary, its area in square meters and its perimeter in meters.
    // The outline is stored without the zero-area spurs that a dangling wall
    // would otherwise leave while walking the graph faces.
    //
    // Coordinates are kept flat (x, y, x, y...) because plan points are
    // values and a flat primitive array is cheaper to copy than an array of
    // structs.
    public class Room : Object
    {

        private double[] coordinates;

        public double area { get; private set; default = 0.0; }
        public double perimeter { get; private set; default = 0.0; }

        internal Room (double[] outline)
        {
            coordinates = outline.copy ();
            compute_metrics ();
        }

        public int point_count {
            get {
                return coordinates.length / 2;
            }
        }

        public PlanPoint[] polygon ()
        {
            var points = new PlanPoint[point_count];
            for (int index = 0; index < point_count; index++) {
                PlanPoint point = { coordinates[index * 2], coordinates[index * 2 + 1] };
                points[index] = point;
            }
            return points;
        }

        public bool contains (double x, double y)
        {
            int count = point_count;
            if (count < 3) {
                return false;
            }

            bool inside = false;
            int previous = count - 1;
            for (int current = 0; current < count; current++) {
                double previous_x = coordinates[previous * 2];
                double previous_y = coordinates[previous * 2 + 1];
                double current_x = coordinates[current * 2];
                double current_y = coordinates[current * 2 + 1];

                bool crosses = (previous_y > y) != (current_y > y);
                if (crosses) {
                    double crossing_x = (current_x - previous_x) * (y - previous_y)
                        / (current_y - previous_y) + previous_x;
                    if (x < crossing_x) {
                        inside = !inside;
                    }
                }
                previous = current;
            }
            return inside;
        }

        // Area-weighted centroid of the outline. Falls back to the average
        // of the points for degenerate outlines, so labels always have a
        // sensible position.
        public PlanPoint centroid ()
        {
            int count = point_count;
            PlanPoint result = { 0.0, 0.0 };
            if (count == 0) {
                return result;
            }

            double doubled_area = 0.0;
            double weighted_x = 0.0;
            double weighted_y = 0.0;
            for (int index = 0; index < count; index++) {
                int next = (index + 1) % count;
                double current_x = coordinates[index * 2];
                double current_y = coordinates[index * 2 + 1];
                double next_x = coordinates[next * 2];
                double next_y = coordinates[next * 2 + 1];

                double cross = current_x * next_y - next_x * current_y;
                doubled_area += cross;
                weighted_x += (current_x + next_x) * cross;
                weighted_y += (current_y + next_y) * cross;
            }

            if (Math.fabs (doubled_area) <= 1e-12) {
                for (int index = 0; index < count; index++) {
                    result.x += coordinates[index * 2];
                    result.y += coordinates[index * 2 + 1];
                }
                result.x /= count;
                result.y /= count;
                return result;
            }

            double factor = 1.0 / (3.0 * doubled_area);
            result.x = weighted_x * factor;
            result.y = weighted_y * factor;
            return result;
        }

        private void compute_metrics ()
        {
            int count = point_count;
            double doubled_area = 0.0;
            double length = 0.0;
            for (int index = 0; index < count; index++) {
                int next = (index + 1) % count;
                double current_x = coordinates[index * 2];
                double current_y = coordinates[index * 2 + 1];
                double next_x = coordinates[next * 2];
                double next_y = coordinates[next * 2 + 1];

                doubled_area += current_x * next_y - next_x * current_y;
                double delta_x = next_x - current_x;
                double delta_y = next_y - current_y;
                length += Math.sqrt (delta_x * delta_x + delta_y * delta_y);
            }
            area = Math.fabs (doubled_area) / 2.0;
            perimeter = length;
        }
    }
}
