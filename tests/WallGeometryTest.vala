using Planly.Geometry;
using Planly.Domain;

namespace PlanlyTests {

    private void geometry_wall (out WallGraph graph, out WallSegment wall,
        double length = 4.0, double thickness = 0.2, double height = 3.0)
    {
        graph = new WallGraph ();
        var start = graph.add_node (0.0, 0.0);
        var end = graph.add_node (length, 0.0);
        string? error = null;
        var created = graph.add_wall (start, end, thickness, height, out error);
        GLib.assert_true (error == null);
        GLib.assert_true (created.length == 1);
        wall = created[0];
    }

    private double wall_geometry_volume (SolidBox[] boxes)
    {
        double volume = 0.0;
        foreach (var box in boxes) {
            volume += (double) box.size_x * (double) box.size_y * (double) box.size_z;
        }
        return volume;
    }

    private bool wall_geometry_contains (SolidBox[] boxes, float x, float y, float z)
    {
        var point = Vec3 (x, y, z);
        foreach (var box in boxes) {
            if (box.contains_point (point, 0.0005f)) {
                return true;
            }
        }
        return false;
    }

    public void add_wall_geometry_tests ()
    {
        GLib.Test.add_func ("/geometry/wall_box_without_openings", () => {
            WallGraph graph;
            WallSegment wall;
            geometry_wall (out graph, out wall, 4.0, 0.2, 3.0);

            var boxes = WallGeometry.wall_boxes (wall, {});
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, boxes.length);
            var box = boxes[0];
            GLib.assert_true (floats_close_f (2.0f, box.center.x));
            GLib.assert_true (floats_close_f (1.5f, box.center.y));
            GLib.assert_true (floats_close_f (0.0f, box.center.z));
            GLib.assert_true (floats_close_f (4.0f, box.size_x));
            GLib.assert_true (floats_close_f (3.0f, box.size_y));
            GLib.assert_true (floats_close_f (0.2f, box.size_z));
            GLib.assert_true (floats_close_f (1.0f, box.axis_x.x));
            GLib.assert_true (floats_close_f (0.0f, box.axis_x.z));
            GLib.assert_true (floats_close_f (0.0f, box.axis_z.x));
            GLib.assert_true (floats_close_f (1.0f, box.axis_z.z));
            GLib.assert_true (doubles_close (2.4, wall_geometry_volume (boxes), 1e-5));

            var mesh = WallGeometry.wall_mesh (wall, {});
            GLib.assert_cmpint (24, GLib.CompareOperator.EQ, mesh.vertex_count);
            GLib.assert_cmpint (12, GLib.CompareOperator.EQ, mesh.triangle_count);
            Vec3 minimum;
            Vec3 maximum;
            mesh.bounds (out minimum, out maximum);
            GLib.assert_true (floats_close_f (0.0f, minimum.x));
            GLib.assert_true (floats_close_f (4.0f, maximum.x));
            GLib.assert_true (floats_close_f (0.0f, minimum.y));
            GLib.assert_true (floats_close_f (3.0f, maximum.y));
            GLib.assert_true (floats_close_f (-0.1f, minimum.z));
            GLib.assert_true (floats_close_f (0.1f, maximum.z));
        });

        GLib.Test.add_func ("/geometry/wall_window_decomposes_into_four_boxes", () => {
            WallGraph graph;
            WallSegment wall;
            geometry_wall (out graph, out wall, 4.0, 0.2, 3.0);
            string? error = null;
            var window = graph.add_opening (wall, OpeningKind.WINDOW, 2.0, 1.0, 1.0,
                1.0, out error);
            GLib.assert_true (window != null);

            var boxes = WallGeometry.wall_boxes (wall, graph.openings_on (wall));
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, boxes.length);
            GLib.assert_true (doubles_close (2.2, wall_geometry_volume (boxes), 1e-5));

            GLib.assert_false (wall_geometry_contains (boxes, 2.0f, 1.5f, 0.0f));
            GLib.assert_true (wall_geometry_contains (boxes, 0.5f, 1.5f, 0.0f));
            GLib.assert_true (wall_geometry_contains (boxes, 2.0f, 0.5f, 0.0f));
            GLib.assert_true (wall_geometry_contains (boxes, 2.0f, 2.5f, 0.0f));
            GLib.assert_true (wall_geometry_contains (boxes, 3.5f, 1.5f, 0.0f));
        });

        GLib.Test.add_func ("/geometry/wall_door_leaves_only_a_lintel", () => {
            WallGraph graph;
            WallSegment wall;
            geometry_wall (out graph, out wall, 4.0, 0.2, 2.5);
            string? error = null;
            var door = graph.add_opening (wall, OpeningKind.DOOR, 2.0, 0.9, 2.1,
                0.0, out error);
            GLib.assert_true (door != null);

            var boxes = WallGeometry.wall_boxes (wall, graph.openings_on (wall));
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, boxes.length);
            GLib.assert_true (doubles_close (1.622, wall_geometry_volume (boxes), 1e-5));
            GLib.assert_false (wall_geometry_contains (boxes, 2.0f, 0.1f, 0.0f));
            GLib.assert_false (wall_geometry_contains (boxes, 2.0f, 2.0f, 0.0f));
            GLib.assert_true (wall_geometry_contains (boxes, 2.0f, 2.3f, 0.0f));
        });

        GLib.Test.add_func ("/geometry/wall_full_height_door_has_no_lintel", () => {
            WallGraph graph;
            WallSegment wall;
            geometry_wall (out graph, out wall, 4.0, 0.2, 2.1);
            string? error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.DOOR, 2.0, 0.9,
                2.1, 0.0, out error) != null);
            var boxes = WallGeometry.wall_boxes (wall, graph.openings_on (wall));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, boxes.length);
        });

        GLib.Test.add_func ("/geometry/wall_multiple_openings_sorted", () => {
            WallGraph graph;
            WallSegment wall;
            geometry_wall (out graph, out wall, 6.0, 0.2, 2.5);
            string? error = null;
            GLib.assert_true (graph.add_opening (wall, OpeningKind.WINDOW, 4.5, 1.0,
                1.2, 0.9, out error) != null);
            GLib.assert_true (graph.add_opening (wall, OpeningKind.DOOR, 1.5, 0.9,
                2.1, 0.0, out error) != null);

            // Unsorted input must also work.
            var reversed = graph.openings ();
            var boxes = WallGeometry.wall_boxes (wall, reversed);
            GLib.assert_cmpint (6, GLib.CompareOperator.EQ, boxes.length);
            GLib.assert_false (wall_geometry_contains (boxes, 1.5f, 1.2f, 0.0f));
            GLib.assert_true (wall_geometry_contains (boxes, 3.0f, 1.2f, 0.0f));
            GLib.assert_false (wall_geometry_contains (boxes, 4.5f, 1.5f, 0.0f));
            GLib.assert_true (wall_geometry_contains (boxes, 5.5f, 1.2f, 0.0f));
        });

        GLib.Test.add_func ("/geometry/vertical_wall_orients_boxes", () => {
            var graph = new WallGraph ();
            var start = graph.add_node (0.0, 0.0);
            var end = graph.add_node (0.0, 4.0);
            string? error = null;
            var wall = graph.add_wall (start, end, 0.2, 3.0, out error)[0];
            var boxes = WallGeometry.wall_boxes (wall, {});
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, boxes.length);
            var box = boxes[0];
            // The wall runs along world +Z; the lateral axis points to -X.
            GLib.assert_true (floats_close_f (0.0f, box.center.x));
            GLib.assert_true (floats_close_f (2.0f, box.center.z));
            GLib.assert_true (floats_close_f (0.0f, box.axis_x.x));
            GLib.assert_true (floats_close_f (1.0f, box.axis_x.z));
            GLib.assert_true (floats_close_f (-1.0f, box.axis_z.x));
            GLib.assert_true (floats_close_f (0.0f, box.axis_z.z));

            var mesh = WallGeometry.wall_mesh (wall, {});
            Vec3 minimum;
            Vec3 maximum;
            mesh.bounds (out minimum, out maximum);
            GLib.assert_true (floats_close_f (-0.1f, minimum.x));
            GLib.assert_true (floats_close_f (0.1f, maximum.x));
            GLib.assert_true (floats_close_f (0.0f, minimum.z));
            GLib.assert_true (floats_close_f (4.0f, maximum.z));
        });

        GLib.Test.add_func ("/geometry/column_box_and_mesh", () => {
            var column = new Column.with_dimensions (1.0, 2.0, 0.4, 0.3, 2.5);
            var boxes = WallGeometry.column_boxes (column);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, boxes.length);
            var box = boxes[0];
            GLib.assert_true (floats_close_f (1.0f, box.center.x));
            GLib.assert_true (floats_close_f (1.25f, box.center.y));
            GLib.assert_true (floats_close_f (2.0f, box.center.z));
            GLib.assert_true (floats_close_f (0.4f, box.size_x));
            GLib.assert_true (floats_close_f (2.5f, box.size_y));
            GLib.assert_true (floats_close_f (0.3f, box.size_z));
            GLib.assert_true (box.contains_point (Vec3 (1.0f, 2.4f, 2.0f)));

            var mesh = WallGeometry.column_mesh (column);
            GLib.assert_cmpint (24, GLib.CompareOperator.EQ, mesh.vertex_count);
            Vec3 minimum;
            Vec3 maximum;
            mesh.bounds (out minimum, out maximum);
            GLib.assert_true (floats_close_f (0.8f, minimum.x));
            GLib.assert_true (floats_close_f (1.2f, maximum.x));
            GLib.assert_true (floats_close_f (0.0f, minimum.y));
            GLib.assert_true (floats_close_f (2.5f, maximum.y));
            GLib.assert_true (floats_close_f (1.85f, minimum.z));
            GLib.assert_true (floats_close_f (2.15f, maximum.z));
        });

        GLib.Test.add_func ("/geometry/oriented_box_normals_and_winding", () => {
            var graph = new WallGraph ();
            var start = graph.add_node (0.0, 0.0);
            var end = graph.add_node (3.0, 4.0);
            string? error = null;
            var wall = graph.add_wall (start, end, 0.24, 2.8, out error)[0];
            var mesh = WallGeometry.wall_mesh (wall, {});
            GLib.assert_cmpint (12, GLib.CompareOperator.EQ, mesh.triangle_count);
            for (int vertex = 0; vertex < mesh.vertex_count; vertex++) {
                GLib.assert_true (floats_close_f (1.0f, mesh.normal_at (vertex).length ()));
            }
            for (int triangle = 0; triangle < mesh.index_count; triangle += 3) {
                var a = mesh.position_at ((int) mesh.index_at (triangle));
                var b = mesh.position_at ((int) mesh.index_at (triangle + 1));
                var c = mesh.position_at ((int) mesh.index_at (triangle + 2));
                var stored = mesh.normal_at ((int) mesh.index_at (triangle));
                var computed = b.subtract (a).cross (c.subtract (a));
                GLib.assert_true (computed.dot (stored) > 0.0f);
            }
        });
    }
}
