namespace Planly.Domain {

    // Pure 2D polygon predicates shared by furniture, room checks and
    // validation services. Coordinates are plan meters; the functions are
    // allocation-free except where the caller already owns the polygons.
    public class PolygonMath : Object
    {

        public const double EPSILON = 1e-9;

        public static double signed_area (PlanPoint[] polygon)
        {
            int count = polygon.length;
            double doubled = 0.0;
            for (int index = 0; index < count; index++) {
                var current = polygon[index];
                var next = polygon[(index + 1) % count];
                doubled += current.x * next.y - next.x * current.y;
            }
            return doubled / 2.0;
        }

        public static double area (PlanPoint[] polygon)
        {
            return Math.fabs (signed_area (polygon));
        }

        // Area-weighted centroid; falls back to the vertex average for
        // degenerate outlines.
        public static PlanPoint centroid (PlanPoint[] polygon)
        {
            int count = polygon.length;
            PlanPoint result = { 0.0, 0.0 };
            if (count == 0) {
                return result;
            }

            double doubled_area = 0.0;
            double weighted_x = 0.0;
            double weighted_y = 0.0;
            for (int index = 0; index < count; index++) {
                var current = polygon[index];
                var next = polygon[(index + 1) % count];
                double cross = current.x * next.y - next.x * current.y;
                doubled_area += cross;
                weighted_x += (current.x + next.x) * cross;
                weighted_y += (current.y + next.y) * cross;
            }

            if (Math.fabs (doubled_area) <= 1e-12) {
                for (int index = 0; index < count; index++) {
                    result.x += polygon[index].x;
                    result.y += polygon[index].y;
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

        public static bool point_on_segment (double x, double y, double start_x,
            double start_y, double end_x, double end_y, double tolerance = EPSILON)
        {
            double cross_value = (end_x - start_x) * (y - start_y)
                - (end_y - start_y) * (x - start_x);
            if (Math.fabs (cross_value) > tolerance) {
                return false;
            }
            return x >= Math.fmin (start_x, end_x) - tolerance
                && x <= Math.fmax (start_x, end_x) + tolerance
                && y >= Math.fmin (start_y, end_y) - tolerance
                && y <= Math.fmax (start_y, end_y) + tolerance;
        }

        // True inside the polygon or on its boundary.
        public static bool contains (PlanPoint[] polygon, double x, double y)
        {
            int count = polygon.length;
            if (count < 3) {
                return false;
            }
            for (int index = 0; index < count; index++) {
                var first = polygon[index];
                var second = polygon[(index + 1) % count];
                if (point_on_segment (x, y, first.x, first.y, second.x, second.y)) {
                    return true;
                }
            }
            return ray_cast_inside (polygon, x, y);
        }

        // True only inside the polygon; points on the boundary are outside.
        public static bool contains_interior (PlanPoint[] polygon, double x, double y)
        {
            int count = polygon.length;
            if (count < 3) {
                return false;
            }
            for (int index = 0; index < count; index++) {
                var first = polygon[index];
                var second = polygon[(index + 1) % count];
                if (point_on_segment (x, y, first.x, first.y, second.x, second.y)) {
                    return false;
                }
            }
            return ray_cast_inside (polygon, x, y);
        }

        private static bool ray_cast_inside (PlanPoint[] polygon, double x, double y)
        {
            int count = polygon.length;
            bool inside = false;
            int previous = count - 1;
            for (int current = 0; current < count; current++) {
                double previous_x = polygon[previous].x;
                double previous_y = polygon[previous].y;
                double current_x = polygon[current].x;
                double current_y = polygon[current].y;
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

        public static double distance_to_segment (double x, double y, double start_x,
            double start_y, double end_x, double end_y)
        {
            double delta_x = end_x - start_x;
            double delta_y = end_y - start_y;
            double length_squared = delta_x * delta_x + delta_y * delta_y;
            if (length_squared <= 0.0) {
                double offset_x = x - start_x;
                double offset_y = y - start_y;
                return Math.sqrt (offset_x * offset_x + offset_y * offset_y);
            }
            double parameter = ((x - start_x) * delta_x + (y - start_y) * delta_y)
                / length_squared;
            parameter = parameter.clamp (0.0, 1.0);
            double projected_x = start_x + delta_x * parameter;
            double projected_y = start_y + delta_y * parameter;
            return Math.sqrt ((x - projected_x) * (x - projected_x)
                + (y - projected_y) * (y - projected_y));
        }

        public static double distance_to_boundary (PlanPoint[] polygon, double x, double y)
        {
            int count = polygon.length;
            if (count == 0) {
                return double.MAX;
            }
            double best = double.MAX;
            for (int index = 0; index < count; index++) {
                var first = polygon[index];
                var second = polygon[(index + 1) % count];
                double distance = distance_to_segment (x, y, first.x, first.y,
                    second.x, second.y);
                if (distance < best) {
                    best = distance;
                }
            }
            return best;
        }

        public static double bounds_min_x (PlanPoint[] polygon)
        {
            double value = double.MAX;
            foreach (var point in polygon) {
                value = Math.fmin (value, point.x);
            }
            return value == double.MAX ? 0.0 : value;
        }

        public static double bounds_min_y (PlanPoint[] polygon)
        {
            double value = double.MAX;
            foreach (var point in polygon) {
                value = Math.fmin (value, point.y);
            }
            return value == double.MAX ? 0.0 : value;
        }

        public static double bounds_max_x (PlanPoint[] polygon)
        {
            double value = -double.MAX;
            foreach (var point in polygon) {
                value = Math.fmax (value, point.x);
            }
            return value == -double.MAX ? 0.0 : value;
        }

        public static double bounds_max_y (PlanPoint[] polygon)
        {
            double value = -double.MAX;
            foreach (var point in polygon) {
                value = Math.fmax (value, point.y);
            }
            return value == -double.MAX ? 0.0 : value;
        }

        private static double cross (double start_x, double start_y, double end_x,
            double end_y, double point_x, double point_y)
        {
            return (end_x - start_x) * (point_y - start_y)
                - (end_y - start_y) * (point_x - start_x);
        }

        private static bool point_on_bounds (double x, double y, double start_x,
            double start_y, double end_x, double end_y, double tolerance)
        {
            return x >= Math.fmin (start_x, end_x) - tolerance
                && x <= Math.fmax (start_x, end_x) + tolerance
                && y >= Math.fmin (start_y, end_y) - tolerance
                && y <= Math.fmax (start_y, end_y) + tolerance;
        }

        public static bool segments_intersect (double first_start_x, double first_start_y,
            double first_end_x, double first_end_y, double second_start_x,
            double second_start_y, double second_end_x, double second_end_y)
        {
            double d1 = cross (first_start_x, first_start_y, first_end_x, first_end_y,
                second_start_x, second_start_y);
            double d2 = cross (first_start_x, first_start_y, first_end_x, first_end_y,
                second_end_x, second_end_y);
            double d3 = cross (second_start_x, second_start_y, second_end_x, second_end_y,
                first_start_x, first_start_y);
            double d4 = cross (second_start_x, second_start_y, second_end_x, second_end_y,
                first_end_x, first_end_y);

            if (((d1 > EPSILON && d2 < -EPSILON) || (d1 < -EPSILON && d2 > EPSILON))
                && ((d3 > EPSILON && d4 < -EPSILON)
                    || (d3 < -EPSILON && d4 > EPSILON))) {
                return true;
            }
            if (Math.fabs (d1) <= EPSILON
                && point_on_bounds (second_start_x, second_start_y,
                    first_start_x, first_start_y, first_end_x, first_end_y, EPSILON)) {
                return true;
            }
            if (Math.fabs (d2) <= EPSILON
                && point_on_bounds (second_end_x, second_end_y,
                    first_start_x, first_start_y, first_end_x, first_end_y, EPSILON)) {
                return true;
            }
            if (Math.fabs (d3) <= EPSILON
                && point_on_bounds (first_start_x, first_start_y,
                    second_start_x, second_start_y, second_end_x, second_end_y, EPSILON)) {
                return true;
            }
            if (Math.fabs (d4) <= EPSILON
                && point_on_bounds (first_end_x, first_end_y,
                    second_start_x, second_start_y, second_end_x, second_end_y, EPSILON)) {
                return true;
            }
            return false;
        }

        // True only when the two segments cross strictly inside both, as
        // opposed to merely touching at an endpoint or along an edge.
        public static bool segments_properly_cross (double first_start_x,
            double first_start_y, double first_end_x, double first_end_y,
            double second_start_x, double second_start_y, double second_end_x,
            double second_end_y)
        {
            double d1 = cross (first_start_x, first_start_y, first_end_x, first_end_y,
                second_start_x, second_start_y);
            double d2 = cross (first_start_x, first_start_y, first_end_x, first_end_y,
                second_end_x, second_end_y);
            double d3 = cross (second_start_x, second_start_y, second_end_x, second_end_y,
                first_start_x, first_start_y);
            double d4 = cross (second_start_x, second_start_y, second_end_x, second_end_y,
                first_end_x, first_end_y);
            return ((d1 > EPSILON && d2 < -EPSILON) || (d1 < -EPSILON && d2 > EPSILON))
                && ((d3 > EPSILON && d4 < -EPSILON)
                    || (d3 < -EPSILON && d4 > EPSILON));
        }

        // True when the two polygons share any point, including boundaries.
        public static bool polygons_intersect (PlanPoint[] first, PlanPoint[] second)
        {
            if (first.length == 0 || second.length == 0) {
                return false;
            }
            for (int first_edge = 0; first_edge < first.length; first_edge++) {
                var a = first[first_edge];
                var b = first[(first_edge + 1) % first.length];
                for (int second_edge = 0; second_edge < second.length; second_edge++) {
                    var c = second[second_edge];
                    var d = second[(second_edge + 1) % second.length];
                    if (segments_intersect (a.x, a.y, b.x, b.y, c.x, c.y, d.x, d.y)) {
                        return true;
                    }
                }
            }
            if (first.length >= 3 && contains (second, first[0].x, first[0].y)) {
                return true;
            }
            if (second.length >= 3 && contains (first, second[0].x, second[0].y)) {
                return true;
            }
            return false;
        }

        // True when the polygons overlap with positive area. Merely sharing
        // an edge (a shelf flush against a wall, for example) is not an
        // overlap.
        public static bool polygons_overlap_interior (PlanPoint[] first,
            PlanPoint[] second)
        {
            if (first.length < 3 || second.length < 3) {
                return false;
            }
            for (int first_edge = 0; first_edge < first.length; first_edge++) {
                var a = first[first_edge];
                var b = first[(first_edge + 1) % first.length];
                for (int second_edge = 0; second_edge < second.length; second_edge++) {
                    var c = second[second_edge];
                    var d = second[(second_edge + 1) % second.length];
                    if (segments_properly_cross (a.x, a.y, b.x, b.y,
                        c.x, c.y, d.x, d.y)) {
                        return true;
                    }
                }
            }
            foreach (var point in first) {
                if (contains_interior (second, point.x, point.y)) {
                    return true;
                }
            }
            foreach (var point in second) {
                if (contains_interior (first, point.x, point.y)) {
                    return true;
                }
            }
            var first_centroid = centroid (first);
            if (contains_interior (second, first_centroid.x, first_centroid.y)) {
                return true;
            }
            var second_centroid = centroid (second);
            if (contains_interior (first, second_centroid.x, second_centroid.y)) {
                return true;
            }
            return false;
        }

        private static double segment_distance (double first_start_x,
            double first_start_y, double first_end_x, double first_end_y,
            double second_start_x, double second_start_y, double second_end_x,
            double second_end_y)
        {
            if (segments_intersect (first_start_x, first_start_y, first_end_x,
                first_end_y, second_start_x, second_start_y, second_end_x,
                second_end_y)) {
                return 0.0;
            }
            double best = distance_to_segment (first_start_x, first_start_y,
                second_start_x, second_start_y, second_end_x, second_end_y);
            best = Math.fmin (best, distance_to_segment (first_end_x, first_end_y,
                second_start_x, second_start_y, second_end_x, second_end_y));
            best = Math.fmin (best, distance_to_segment (second_start_x,
                second_start_y, first_start_x, first_start_y, first_end_x,
                first_end_y));
            best = Math.fmin (best, distance_to_segment (second_end_x,
                second_end_y, first_start_x, first_start_y, first_end_x,
                first_end_y));
            return best;
        }

        // Minimum distance between the boundaries of two polygons; zero when
        // they intersect or touch.
        public static double polygon_distance (PlanPoint[] first, PlanPoint[] second)
        {
            if (first.length == 0 || second.length == 0) {
                return double.MAX;
            }
            if (polygons_intersect (first, second)) {
                return 0.0;
            }
            if (first.length >= 3 && contains (first, second[0].x, second[0].y)) {
                return 0.0;
            }
            if (second.length >= 3 && contains (second, first[0].x, first[0].y)) {
                return 0.0;
            }
            double best = double.MAX;
            for (int first_edge = 0; first_edge < first.length; first_edge++) {
                var a = first[first_edge];
                var b = first[(first_edge + 1) % first.length];
                for (int second_edge = 0; second_edge < second.length; second_edge++) {
                    var c = second[second_edge];
                    var d = second[(second_edge + 1) % second.length];
                    double distance = segment_distance (a.x, a.y, b.x, b.y,
                        c.x, c.y, d.x, d.y);
                    if (distance < best) {
                        best = distance;
                    }
                }
            }
            return best;
        }
    }
}
