using Planly.Domain;

namespace PlanlyTests {

    public void add_polygon_math_tests ()
    {
        GLib.Test.add_func ("/domain/polygon_area_centroid_bounds", () => {
            PlanPoint[] square = new PlanPoint[4];
            square[0] = { 0.0, 0.0 };
            square[1] = { 4.0, 0.0 };
            square[2] = { 4.0, 2.0 };
            square[3] = { 0.0, 2.0 };

            GLib.assert_true (doubles_close (8.0, PolygonMath.area (square)));
            var centroid = PolygonMath.centroid (square);
            GLib.assert_true (doubles_close (2.0, centroid.x));
            GLib.assert_true (doubles_close (1.0, centroid.y));
            GLib.assert_true (doubles_close (0.0, PolygonMath.bounds_min_x (square)));
            GLib.assert_true (doubles_close (4.0, PolygonMath.bounds_max_x (square)));
            GLib.assert_true (doubles_close (0.0, PolygonMath.bounds_min_y (square)));
            GLib.assert_true (doubles_close (2.0, PolygonMath.bounds_max_y (square)));
        });

        GLib.Test.add_func ("/domain/polygon_contains_boundary", () => {
            PlanPoint[] square = new PlanPoint[4];
            square[0] = { 0.0, 0.0 };
            square[1] = { 4.0, 0.0 };
            square[2] = { 4.0, 2.0 };
            square[3] = { 0.0, 2.0 };

            GLib.assert_true (PolygonMath.contains (square, 2.0, 1.0));
            GLib.assert_true (PolygonMath.contains (square, 0.0, 1.0));
            GLib.assert_true (PolygonMath.contains (square, 4.0, 2.0));
            GLib.assert_false (PolygonMath.contains_interior (square, 4.0, 2.0));
            GLib.assert_true (PolygonMath.contains_interior (square, 2.0, 1.0));
            GLib.assert_false (PolygonMath.contains (square, 5.0, 1.0));
            GLib.assert_true (PolygonMath.point_on_segment (2.0, 0.0,
                0.0, 0.0, 4.0, 0.0));
            GLib.assert_false (PolygonMath.point_on_segment (2.0, 0.1,
                0.0, 0.0, 4.0, 0.0));
        });

        GLib.Test.add_func ("/domain/polygon_overlap_and_distance", () => {
            PlanPoint[] first = new PlanPoint[4];
            first[0] = { 0.0, 0.0 };
            first[1] = { 2.0, 0.0 };
            first[2] = { 2.0, 2.0 };
            first[3] = { 0.0, 2.0 };

            PlanPoint[] touching = new PlanPoint[4];
            touching[0] = { 2.0, 0.0 };
            touching[1] = { 4.0, 0.0 };
            touching[2] = { 4.0, 2.0 };
            touching[3] = { 2.0, 2.0 };

            PlanPoint[] overlapping = new PlanPoint[4];
            overlapping[0] = { 1.5, 0.5 };
            overlapping[1] = { 3.0, 0.5 };
            overlapping[2] = { 3.0, 1.5 };
            overlapping[3] = { 1.5, 1.5 };

            GLib.assert_false (PolygonMath.polygons_overlap_interior (first, touching));
            GLib.assert_true (PolygonMath.polygons_overlap_interior (first, overlapping));
            GLib.assert_true (doubles_close (0.0,
                PolygonMath.polygon_distance (first, touching)));
            GLib.assert_true (doubles_close (0.0,
                PolygonMath.polygon_distance (first, overlapping)));
            GLib.assert_true (doubles_close (1.0,
                PolygonMath.distance_to_boundary (first, 3.0, 1.0)));
        });
    }
}
