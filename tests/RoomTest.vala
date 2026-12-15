using Planly.Domain;

namespace PlanlyTests {

    private void add_square (WallGraph graph, double x, double y, double size)
    {
        var first = graph.add_node (x, y);
        var second = graph.add_node (x + size, y);
        var third = graph.add_node (x + size, y + size);
        var fourth = graph.add_node (x, y + size);
        connect_wall (graph, first, second);
        connect_wall (graph, second, third);
        connect_wall (graph, third, fourth);
        connect_wall (graph, fourth, first);
    }

    private WallGraph make_square (double size)
    {
        var graph = new WallGraph ();
        add_square (graph, 0.0, 0.0, size);
        return graph;
    }

    public void add_room_tests ()
    {
        GLib.Test.add_func ("/domain/rooms_square", () => {
            var graph = make_square (1.0);
            var rooms = graph.rooms ();

            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (1.0, rooms[0].area));
            GLib.assert_true (doubles_close (4.0, rooms[0].perimeter));
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, rooms[0].point_count);
            GLib.assert_true (rooms[0].contains (0.5, 0.5));
            GLib.assert_true (!rooms[0].contains (2.0, 2.0));
        });

        GLib.Test.add_func ("/domain/rooms_rectangle", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (4.0, 0.0);
            var third = graph.add_node (4.0, 3.0);
            var fourth = graph.add_node (0.0, 3.0);
            connect_wall (graph, first, second);
            connect_wall (graph, second, third);
            connect_wall (graph, third, fourth);
            connect_wall (graph, fourth, first);

            var rooms = graph.rooms ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (12.0, rooms[0].area));
            GLib.assert_true (doubles_close (14.0, rooms[0].perimeter));
        });

        GLib.Test.add_func ("/domain/rooms_triangle", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (1.0, 0.0);
            var third = graph.add_node (0.0, 1.0);
            connect_wall (graph, first, second);
            connect_wall (graph, second, third);
            connect_wall (graph, third, first);

            var rooms = graph.rooms ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (0.5, rooms[0].area));
        });

        GLib.Test.add_func ("/domain/rooms_open_plan", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            var third = graph.add_node (2.0, 2.0);
            connect_wall (graph, first, second);
            connect_wall (graph, second, third);

            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, graph.rooms ().length);
        });

        GLib.Test.add_func ("/domain/rooms_shared_wall", () => {
            var graph = new WallGraph ();
            var bottom_left = graph.add_node (0.0, 0.0);
            var bottom_right = graph.add_node (2.0, 0.0);
            var top_right = graph.add_node (2.0, 1.0);
            var top_left = graph.add_node (0.0, 1.0);
            connect_wall (graph, bottom_left, bottom_right);
            connect_wall (graph, bottom_right, top_right);
            connect_wall (graph, top_right, top_left);
            connect_wall (graph, top_left, bottom_left);

            // Adhesion: splitting the horizontal walls at their middle
            // creates the nodes of the dividing wall.
            var bottom_middle = graph.acquire_node (1.0, 0.0, 0.05);
            var top_middle = graph.acquire_node (1.0, 1.0, 0.05);
            connect_wall (graph, bottom_middle, top_middle);

            var rooms = graph.rooms ();
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (2.0, graph.total_room_area ()));
            foreach (var room in rooms) {
                GLib.assert_true (doubles_close (1.0, room.area));
            }
        });

        GLib.Test.add_func ("/domain/rooms_ignore_dangling_walls", () => {
            var graph = make_square (2.0);
            var bottom_middle = graph.acquire_node (1.0, 0.0, 0.05);
            var spur_end = graph.add_node (1.0, 1.0);
            connect_wall (graph, bottom_middle, spur_end);

            var rooms = graph.rooms ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (4.0, rooms[0].area));
            // The out-and-back spur is removed from the room outline; the
            // node on the bottom wall stays.
            GLib.assert_cmpint (5, GLib.CompareOperator.EQ, rooms[0].point_count);
            GLib.assert_true (rooms[0].contains (0.5, 0.5));
        });

        GLib.Test.add_func ("/domain/rooms_collinear_node", () => {
            var graph = make_square (2.0);
            graph.acquire_node (1.0, 0.0, 0.05);

            var rooms = graph.rooms ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (4.0, rooms[0].area));
            GLib.assert_cmpint (5, GLib.CompareOperator.EQ, rooms[0].point_count);
        });

        GLib.Test.add_func ("/domain/rooms_disjoint", () => {
            var graph = new WallGraph ();
            add_square (graph, 0.0, 0.0, 1.0);
            add_square (graph, 10.0, 0.0, 2.0);

            var rooms = graph.rooms ();
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (5.0, graph.total_room_area ()));
        });

        GLib.Test.add_func ("/domain/rooms_touching_at_corner", () => {
            var graph = new WallGraph ();
            var corner = graph.add_node (0.0, 0.0);
            var east = graph.add_node (1.0, 0.0);
            var south_east = graph.add_node (1.0, 1.0);
            var south = graph.add_node (0.0, 1.0);
            var north_west = graph.add_node (-1.0, 0.0);
            var north = graph.add_node (0.0, -1.0);

            // Two unit squares sharing only the corner node.
            connect_wall (graph, corner, east);
            connect_wall (graph, east, south_east);
            connect_wall (graph, south_east, south);
            connect_wall (graph, south, corner);
            connect_wall (graph, corner, north_west);
            connect_wall (graph, north_west, north);
            connect_wall (graph, north, corner);

            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, graph.rooms ().length);
        });

        GLib.Test.add_func ("/domain/rooms_l_shape", () => {
            var graph = new WallGraph ();
            var first = graph.add_node (0.0, 0.0);
            var second = graph.add_node (2.0, 0.0);
            var third = graph.add_node (2.0, 1.0);
            var fourth = graph.add_node (1.0, 1.0);
            var fifth = graph.add_node (1.0, 2.0);
            var sixth = graph.add_node (0.0, 2.0);
            connect_wall (graph, first, second);
            connect_wall (graph, second, third);
            connect_wall (graph, third, fourth);
            connect_wall (graph, fourth, fifth);
            connect_wall (graph, fifth, sixth);
            connect_wall (graph, sixth, first);

            var rooms = graph.rooms ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (3.0, rooms[0].area));
            GLib.assert_true (doubles_close (8.0, rooms[0].perimeter));
            GLib.assert_true (rooms[0].contains (0.5, 0.5));
            GLib.assert_true (!rooms[0].contains (1.5, 1.5));
        });

        GLib.Test.add_func ("/domain/rooms_grid", () => {
            var graph = new WallGraph ();
            Planly.Domain.Node[,] grid = new Planly.Domain.Node[3, 3];
            for (int row = 0; row < 3; row++) {
                for (int column = 0; column < 3; column++) {
                    grid[row, column] = graph.add_node (column * 1.0, row * 1.0);
                }
            }

            for (int row = 0; row < 3; row++) {
                for (int column = 0; column < 3; column++) {
                    if (column + 1 < 3) {
                        connect_wall (graph, grid[row, column], grid[row, column + 1]);
                    }
                    if (row + 1 < 3) {
                        connect_wall (graph, grid[row, column], grid[row + 1, column]);
                    }
                }
            }

            var rooms = graph.rooms ();
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (4.0, graph.total_room_area ()));
            foreach (var room in rooms) {
                GLib.assert_true (doubles_close (1.0, room.area));
            }
        });

        GLib.Test.add_func ("/domain/rooms_crossed_square", () => {
            var graph = make_square (2.0);
            var bottom = graph.acquire_node (1.0, 0.0, 0.05);
            var top = graph.acquire_node (1.0, 2.0, 0.05);
            var left = graph.acquire_node (0.0, 1.0, 0.05);
            var right = graph.acquire_node (2.0, 1.0, 0.05);
            connect_wall (graph, bottom, top);
            connect_wall (graph, left, right);

            var rooms = graph.rooms ();
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, rooms.length);
            GLib.assert_true (doubles_close (4.0, graph.total_room_area ()));
            foreach (var room in rooms) {
                GLib.assert_true (doubles_close (1.0, room.area));
            }
        });

        GLib.Test.add_func ("/domain/rooms_are_stable_between_calls", () => {
            var graph = make_square (1.0);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.rooms ().length);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, graph.rooms ().length);
            GLib.assert_true (doubles_close (1.0, graph.total_room_area ()));
        });

        GLib.Test.add_func ("/domain/room_polygon_is_a_copy", () => {
            var graph = make_square (1.0);
            var room = graph.rooms ()[0];
            var polygon = room.polygon ();
            GLib.assert_cmpint (4, GLib.CompareOperator.EQ, polygon.length);
            polygon[0].x = 100.0;
            GLib.assert_true (!doubles_close (100.0, room.polygon ()[0].x));
        });
    }
}
