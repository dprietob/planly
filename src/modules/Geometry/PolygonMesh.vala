using Planly.Domain;

namespace Planly.Geometry {

    // Extrudes a simple 2D polygon (in plan coordinates) into a closed,
    // flat-shaded prism for 3D floors and simple furniture blocks.
    //
    // The polygon may be convex or concave and either winding; the mesh is
    // generated with outward-facing normals and counter-clockwise triangles
    // seen from outside so the renderer can keep back-face culling enabled.
    public class PolygonMesh : Object
    {

        private const double AREA_EPSILON = 1e-12;
        private const double ORIENTATION_EPSILON = 1e-10;

        public static MeshData extrude (PlanPoint[] polygon, float bottom_y,
            float top_y)
        {
            var mesh = new MeshData ();
            float low = Math.fminf (bottom_y, top_y);
            float high = Math.fmaxf (bottom_y, top_y);
            if (polygon.length < 3 || high - low <= 1e-6f) {
                return mesh;
            }

            PlanPoint[] cleaned = clean_polygon (polygon);
            if (cleaned.length < 3) {
                return mesh;
            }

            double signed = PolygonMath.signed_area (cleaned);
            if (Math.fabs (signed) <= AREA_EPSILON) {
                return mesh;
            }

            // Triangulation and side orientation use the mathematical
            // counter-clockwise winding in plan coordinates.
            PlanPoint[] ccw = cleaned;
            if (signed < 0.0) {
                ccw = new PlanPoint[cleaned.length];
                for (int index = 0; index < cleaned.length; index++) {
                    ccw[index] = cleaned[cleaned.length - 1 - index];
                }
            }

            int[] triangles = triangulate_ccw (ccw);
            if (triangles.length == 0) {
                return mesh;
            }

            uint[] top = new uint[ccw.length];
            uint[] bottom = new uint[ccw.length];
            for (int index = 0; index < ccw.length; index++) {
                var point = ccw[index];
                top[index] = mesh.add_vertex (
                    Vec3 ((float) point.x, high, (float) point.y),
                    Vec3.up (), (float) point.x, (float) point.y);
                bottom[index] = mesh.add_vertex (
                    Vec3 ((float) point.x, low, (float) point.y),
                    Vec3.up ().scale (-1.0f), (float) point.x, (float) point.y);
            }

            // In world space (plan y mapped to +Z) a counter-clockwise plan
            // triangle faces -Y, so the top cap reverses each triangle.
            for (int position = 0; position + 2 < triangles.length; position += 3) {
                int first = triangles[position];
                int second = triangles[position + 1];
                int third = triangles[position + 2];
                mesh.add_triangle (top[first], top[third], top[second]);
                mesh.add_triangle (bottom[first], bottom[second], bottom[third]);
            }

            float height = high - low;
            for (int index = 0; index < ccw.length; index++) {
                var start = ccw[index];
                var end = ccw[(index + 1) % ccw.length];
                double delta_x = end.x - start.x;
                double delta_y = end.y - start.y;
                double length = Math.sqrt (delta_x * delta_x + delta_y * delta_y);
                if (length <= 1e-9) {
                    continue;
                }
                var origin = Vec3 ((float) start.x, low, (float) start.y);
                var up = Vec3 (0.0f, height, 0.0f);
                var edge = Vec3 ((float) delta_x, 0.0f, (float) delta_y);
                // edge x up points into the polygon for this winding; the
                // outward face normal is up x edge.
                var outward = Vec3 ((float) delta_y, 0.0f,
                    (float) (-delta_x)).normalized ();
                BoxBuilder.add_face (mesh, origin, up, edge, outward);
            }

            return mesh;
        }

        // Removes dropped vertices at the end of a Vala array slice and
        // consecutive duplicates. Vala arrays always carry their full length,
        // so trimming is done while copying into the result.
        private static PlanPoint[] trim (PlanPoint[] points, int count)
        {
            var result = new PlanPoint[count];
            for (int index = 0; index < count; index++) {
                result[index] = points[index];
            }
            return result;
        }

        private static PlanPoint[] clean_polygon (PlanPoint[] input)
        {
            PlanPoint[] points = input;
            bool changed = true;
            while (changed && points.length >= 3) {
                changed = false;
                // Drop consecutive duplicates and an explicit closing vertex.
                var deduplicated = new PlanPoint[points.length];
                int count = 0;
                for (int index = 0; index < points.length; index++) {
                    var point = points[index];
                    if (count == 0) {
                        deduplicated[count++] = point;
                        continue;
                    }
                    var previous = deduplicated[count - 1];
                    double delta_x = point.x - previous.x;
                    double delta_y = point.y - previous.y;
                    if (delta_x * delta_x + delta_y * delta_y <= 1e-18) {
                        changed = true;
                        continue;
                    }
                    deduplicated[count++] = point;
                }
                if (count >= 2) {
                    var first = deduplicated[0];
                    var last = deduplicated[count - 1];
                    double delta_x = first.x - last.x;
                    double delta_y = first.y - last.y;
                    if (delta_x * delta_x + delta_y * delta_y <= 1e-18) {
                        count--;
                        changed = true;
                    }
                }
                if (count < 3) {
                    return {};
                }
                points = trim (deduplicated, count);

                // Collinear points along a straight boundary only create
                // degenerate ears, so remove them before triangulating.
                var simplified = new PlanPoint[points.length];
                int simplified_count = 0;
                for (int index = 0; index < points.length; index++) {
                    var previous = points[(index + points.length - 1)
                        % points.length];
                    var current = points[index];
                    var next = points[(index + 1) % points.length];
                    double cross = (current.x - previous.x)
                        * (next.y - current.y)
                        - (current.y - previous.y)
                        * (next.x - current.x);
                    if (Math.fabs (cross) <= 1e-12) {
                        changed = true;
                        continue;
                    }
                    simplified[simplified_count++] = current;
                }
                if (simplified_count < 3) {
                    return {};
                }
                points = trim (simplified, simplified_count);
            }
            return points;
        }

        private static int[] triangulate_ccw (PlanPoint[] polygon)
        {
            int count = polygon.length;
            int[] active = new int[count];
            for (int index = 0; index < count; index++) {
                active[index] = index;
            }

            int[] triangles = {};
            int remaining = count;
            int guard = count * count + 16;
            while (remaining > 3 && guard > 0) {
                guard--;
                bool clipped = false;
                for (int position = 0; position < remaining; position++) {
                    int previous_index = active[(position + remaining - 1)
                        % remaining];
                    int current_index = active[position];
                    int next_index = active[(position + 1) % remaining];
                    var a = polygon[previous_index];
                    var b = polygon[current_index];
                    var c = polygon[next_index];
                    if (cross_value (a, b, c) <= ORIENTATION_EPSILON) {
                        continue;
                    }

                    bool blocked = false;
                    for (int other_position = 0; other_position < remaining;
                        other_position++) {
                        int other_index = active[other_position];
                        if (other_index == previous_index
                            || other_index == current_index
                            || other_index == next_index) {
                            continue;
                        }
                        if (point_in_triangle (polygon[other_index], a, b, c)) {
                            blocked = true;
                            break;
                        }
                    }
                    if (blocked) {
                        continue;
                    }

                    triangles += previous_index;
                    triangles += current_index;
                    triangles += next_index;
                    for (int shift = position; shift < remaining - 1; shift++) {
                        active[shift] = active[shift + 1];
                    }
                    remaining--;
                    clipped = true;
                    break;
                }
                if (!clipped) {
                    break;
                }
            }

            if (remaining == 3) {
                var a = polygon[active[0]];
                var b = polygon[active[1]];
                var c = polygon[active[2]];
                if (cross_value (a, b, c) > ORIENTATION_EPSILON) {
                    triangles += active[0];
                    triangles += active[1];
                    triangles += active[2];
                }
            }
            return triangles;
        }

        private static double cross_value (PlanPoint a, PlanPoint b,
            PlanPoint c)
        {
            return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
        }

        private static bool point_in_triangle (PlanPoint point, PlanPoint a,
            PlanPoint b, PlanPoint c)
        {
            double first = cross_value (a, b, point);
            double second = cross_value (b, c, point);
            double third = cross_value (c, a, point);
            return first >= -ORIENTATION_EPSILON
                && second >= -ORIENTATION_EPSILON
                && third >= -ORIENTATION_EPSILON;
        }
    }
}
