using Planly.Canvas;

namespace PlanlyTests {

    private struct TestPoint {
        public double x;
        public double y;
    }

    // Builds an open wall through the given points (each segment must be
    // at least Wall.MIN_SEGMENT_LENGTH long).
    private Wall make_open_wall(TestPoint[] points)
    {
        var wall = new Wall();
        wall.start_draw(points[0].x, points[0].y);
        for (int i = 1; i < points.length; i++) {
            wall.add_vertex(points[i].x, points[i].y);
        }
        wall.finish();
        return wall;
    }

    private Wall make_closed_square(double size)
    {
        var wall = make_open_wall({
            { 0.0, 0.0 },
            { size, 0.0 },
            { size, size },
            { 0.0, size }
        });
        wall.close();
        return wall;
    }

    public void add_wall_tests()
    {
        GLib.Test.add_func("/wall/closed_square_metrics", () => {
            var wall = make_closed_square(200.0);
            GLib.assert_true(wall.is_closed);
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 4);
            GLib.assert_true(floats_close(wall.total_length_pixels, 800.0, 0.01));
            GLib.assert_true(floats_close(wall.total_length_meters, 4.0, 0.001));
            // A 200x200 px square is a 1x1 m square.
            GLib.assert_true(floats_close(wall.area_square_meters, 1.0, 0.001));
        });

        GLib.Test.add_func("/wall/open_polyline_length", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 300.0, 0.0 },
                { 300.0, 400.0 }
            });
            GLib.assert_false(wall.is_closed);
            GLib.assert_true(floats_close(wall.total_length_pixels, 700.0, 0.01));
            GLib.assert_cmpfloat(wall.area_square_meters, GLib.CompareOperator.EQ, 0.0);
        });

        GLib.Test.add_func("/wall/too_short_vertex_is_ignored", () => {
            var wall = new Wall();
            wall.start_draw(0.0, 0.0);
            wall.add_vertex(1.0, 1.0);
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 1);
            wall.add_vertex(100.0, 0.0);
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 2);
        });

        GLib.Test.add_func("/wall/remove_last_vertex", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 100.0, 0.0 },
                { 100.0, 100.0 }
            });
            wall.remove_last_vertex();
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 2);
            wall.remove_last_vertex();
            wall.remove_last_vertex();
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 1);
        });

        GLib.Test.add_func("/wall/near_first_vertex", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 200.0, 0.0 },
                { 200.0, 200.0 }
            });
            GLib.assert_true(wall.near_first_vertex(10.0, 5.0));
            GLib.assert_false(wall.near_first_vertex(100.0, 100.0));
        });

        GLib.Test.add_func("/wall/delete_vertex_closed", () => {
            var wall = make_closed_square(200.0);
            GLib.assert_true(wall.delete_vertex(1));
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 3);
            GLib.assert_true(wall.is_closed);
            // Down to the minimum of a closed wall: deletions stop there.
            GLib.assert_false(wall.delete_vertex(0));
        });

        GLib.Test.add_func("/wall/delete_vertex_open_minimum", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 100.0, 0.0 }
            });
            GLib.assert_false(wall.delete_vertex(0));
        });

        GLib.Test.add_func("/wall/delete_vertex_clears_adjacent_handles", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 200.0, 0.0 },
                { 200.0, 200.0 },
                { 400.0, 200.0 }
            });
            wall.toggle_bezier(1);
            wall.toggle_bezier(2);
            GLib.assert_true(wall.delete_vertex(1));
            // Vertex 0 lost its outgoing handle (it pointed to the deleted
            // vertex); the remaining middle vertex keeps its outgoing one.
            GLib.assert_false(wall.get_vertex(0).bezier_outgoing_active);
            GLib.assert_true(wall.get_vertex(1).bezier_outgoing_active);
            GLib.assert_false(wall.get_vertex(1).bezier_incoming_active);
        });

        GLib.Test.add_func("/wall/insert_vertex", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 200.0, 0.0 },
                { 200.0, 200.0 }
            });
            int inserted = wall.insert_vertex(0, 100.0, 0.0);
            GLib.assert_cmpint(inserted, GLib.CompareOperator.EQ, 1);
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 4);
            GLib.assert_true(floats_close(wall.get_vertex_x(1), 100.0));
        });

        GLib.Test.add_func("/wall/move_vertex_updates_length", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 100.0, 0.0 }
            });
            wall.move_vertex(1, 300.0, 0.0);
            GLib.assert_true(floats_close(wall.total_length_pixels, 300.0, 0.01));
        });

        GLib.Test.add_func("/wall/translate", () => {
            var wall = make_closed_square(100.0);
            wall.translate(50.0, 25.0);
            GLib.assert_true(floats_close(wall.get_vertex_x(0), 50.0));
            GLib.assert_true(floats_close(wall.get_vertex_y(0), 25.0));
        });

        GLib.Test.add_func("/wall/scale_vertices", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 100.0, 50.0 }
            });
            wall.scale_vertices(2.0, 3.0, 0.0, 0.0);
            GLib.assert_true(floats_close(wall.get_vertex_x(1), 200.0));
            GLib.assert_true(floats_close(wall.get_vertex_y(1), 150.0));
        });

        GLib.Test.add_func("/wall/rotate_vertices", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 200.0, 0.0 }
            });
            wall.rotate_vertices(Math.PI / 2.0, 0.0, 0.0);
            GLib.assert_true(floats_close(wall.get_vertex_x(1), 0.0, 0.01));
            GLib.assert_true(floats_close(wall.get_vertex_y(1), 200.0, 0.01));
        });

        GLib.Test.add_func("/wall/bezier_toggle_and_mirror", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 200.0, 0.0 },
                { 400.0, 0.0 }
            });
            wall.toggle_bezier(1);
            GLib.assert_true(wall.get_vertex(1).bezier_outgoing_active);
            GLib.assert_true(wall.get_vertex(1).bezier_incoming_active);

            wall.move_bezier_cp(1, true, 200.0, 60.0);
            var vertex = wall.get_vertex(1);
            GLib.assert_true(floats_close(vertex.control_incoming_x, 200.0));
            GLib.assert_true(floats_close(vertex.control_incoming_y, -60.0));

            wall.toggle_bezier(1);
            GLib.assert_false(wall.get_vertex(1).bezier_outgoing_active);
            GLib.assert_false(wall.get_vertex(1).bezier_incoming_active);
        });

        GLib.Test.add_func("/wall/find_vertex", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 200.0, 0.0 }
            });
            GLib.assert_cmpint(wall.find_vertex(200.0, 2.0), GLib.CompareOperator.EQ, 1);
            GLib.assert_cmpint(wall.find_vertex(100.0, 100.0), GLib.CompareOperator.EQ, -1);
        });

        GLib.Test.add_func("/wall/contains_point", () => {
            var wall = make_closed_square(200.0);
            GLib.assert_true(wall.contains_point(100.0, 100.0));
            GLib.assert_true(wall.contains_point(100.0, 2.0));
            GLib.assert_false(wall.contains_point(300.0, 300.0));
        });

        GLib.Test.add_func("/wall/collides_with", () => {
            var first = make_closed_square(200.0);
            var overlapping = make_open_wall({
                { 100.0, 100.0 },
                { 300.0, 100.0 },
                { 300.0, 300.0 }
            });
            var disjoint = make_open_wall({
                { 400.0, 400.0 },
                { 600.0, 400.0 }
            });
            GLib.assert_true(first.collides_with(overlapping));
            GLib.assert_false(first.collides_with(disjoint));
        });

        GLib.Test.add_func("/wall/blocks_new_segment", () => {
            var wall = make_closed_square(200.0);
            GLib.assert_true(wall.blocks_new_segment(-50.0, 100.0, 100.0, 100.0));
            GLib.assert_false(wall.blocks_new_segment(300.0, 300.0, 400.0, 300.0));
        });

        GLib.Test.add_func("/wall/has_self_intersection", () => {
            var bowtie = make_open_wall({
                { 0.0, 0.0 },
                { 200.0, 200.0 },
                { 200.0, 0.0 },
                { 0.0, 200.0 }
            });
            GLib.assert_true(bowtie.has_self_intersection());

            var square = make_closed_square(200.0);
            GLib.assert_false(square.has_self_intersection());
        });

        GLib.Test.add_func("/wall/encloses_any_of", () => {
            var wall = make_closed_square(200.0);
            double[] inside_x = { 100.0 };
            double[] inside_y = { 100.0 };
            double[] outside_x = { 300.0 };
            double[] outside_y = { 300.0 };
            GLib.assert_true(wall.encloses_any_of(inside_x, inside_y));
            GLib.assert_false(wall.encloses_any_of(outside_x, outside_y));
        });

        GLib.Test.add_func("/wall/flatten_snaps_preview", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 100.0, 0.0 }
            });
            wall.on_key_pressed(Gdk.Key.Shift_L);
            wall.update_preview(150.0, 30.0);
            // Relative to (100,0): direction ~31 degrees snaps to 45 degrees.
            GLib.assert_true(wall.cursor_x > 140.0 && wall.cursor_x < 142.0);
            GLib.assert_true(wall.cursor_y > 40.0 && wall.cursor_y < 42.0);
        });

        GLib.Test.add_func("/wall/snapshot_restore", () => {
            var wall = make_open_wall({
                { 0.0, 0.0 },
                { 200.0, 0.0 }
            });
            var snapshot = wall.get_snapshot();
            wall.move_vertex(1, 500.0, 0.0);
            GLib.assert_true(floats_close(wall.total_length_pixels, 500.0, 0.01));
            wall.restore_snapshot(snapshot);
            GLib.assert_true(floats_close(wall.get_vertex_x(1), 200.0));
            GLib.assert_true(floats_close(wall.total_length_pixels, 200.0, 0.01));
        });

        GLib.Test.add_func("/wall/get_metrics", () => {
            var wall = make_closed_square(200.0);
            var metrics = wall.get_metrics();
            GLib.assert_cmpuint(metrics.length, GLib.CompareOperator.EQ, 2);
            GLib.assert_true(metrics[0].label == "Total length");
            GLib.assert_true(metrics[1].label == "Area");
        });

        GLib.Test.add_func("/wall/is_valid", () => {
            var single = new Wall();
            single.start_draw(0.0, 0.0);
            GLib.assert_false(single.is_valid());
            single.add_vertex(100.0, 0.0);
            GLib.assert_true(single.is_valid());
        });
    }
}
