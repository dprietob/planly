using Planly.Domain;

namespace PlanlyTests {

    public void add_wall_segment_tests ()
    {
        GLib.Test.add_func ("/domain/wall_segment_geometry", () => {
            var start = new Planly.Domain.Node (0.0, 0.0);
            var end = new Planly.Domain.Node (0.0, 2.0);
            var wall = new WallSegment (start, end);
            GLib.assert_true (doubles_close (2.0, wall.length));
            GLib.assert_true (doubles_close (90.0, wall.angle_degrees));
            GLib.assert_true (doubles_close (0.0, wall.midpoint_x));
            GLib.assert_true (doubles_close (1.0, wall.midpoint_y));
        });

        GLib.Test.add_func ("/domain/wall_segment_defaults", () => {
            var wall = new WallSegment (new Planly.Domain.Node (0.0, 0.0), new Planly.Domain.Node (1.0, 0.0));
            GLib.assert_true (doubles_close (WallSegment.DEFAULT_THICKNESS, wall.thickness));
            GLib.assert_true (doubles_close (WallSegment.DEFAULT_HEIGHT, wall.height));
        });

        GLib.Test.add_func ("/domain/wall_segment_other_end", () => {
            var start = new Planly.Domain.Node (0.0, 0.0);
            var end = new Planly.Domain.Node (1.0, 0.0);
            var detached = new Planly.Domain.Node (2.0, 0.0);
            var wall = new WallSegment (start, end);
            GLib.assert_true (wall.other_end (start) == end);
            GLib.assert_true (wall.other_end (end) == start);
            GLib.assert_true (wall.other_end (detached) == null);
            GLib.assert_true (wall.touches (start));
            GLib.assert_true (!wall.touches (detached));
        });

        GLib.Test.add_func ("/domain/wall_segment_angle_between", () => {
            var vertex = new Planly.Domain.Node (0.0, 0.0);
            var east = new Planly.Domain.Node (1.0, 0.0);
            var north = new Planly.Domain.Node (0.0, -1.0);
            var west = new Planly.Domain.Node (-1.0, 0.0);
            var diagonal = new Planly.Domain.Node (1.0, 1.0);

            GLib.assert_true (doubles_close (90.0,
                WallSegment.angle_between (vertex, east, north)));
            GLib.assert_true (doubles_close (180.0,
                WallSegment.angle_between (vertex, east, west)));
            GLib.assert_true (doubles_close (45.0,
                WallSegment.angle_between (vertex, east, diagonal)));
        });

        GLib.Test.add_func ("/domain/wall_segment_normalize_degrees", () => {
            GLib.assert_true (doubles_close (10.0, WallSegment.normalize_degrees (370.0)));
            GLib.assert_true (doubles_close (270.0, WallSegment.normalize_degrees (-90.0)));
            GLib.assert_true (doubles_close (0.0, WallSegment.normalize_degrees (0.0)));
        });
    }
}
