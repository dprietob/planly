using Planly.Canvas;

namespace PlanlyTests {

    private Wall make_controller_square(double size)
    {
        var wall = new Wall();
        wall.start_draw(0.0, 0.0);
        wall.add_vertex(size, 0.0);
        wall.add_vertex(size, size);
        wall.add_vertex(0.0, size);
        wall.close();
        return wall;
    }

    public void add_canvas_controller_tests()
    {
        GLib.Test.add_func("/controller/initial_state", () => {
            var controller = new CanvasController();
            GLib.assert_cmpint(controller.shape_count(), GLib.CompareOperator.EQ, 0);
            GLib.assert_true(controller.selected_shape == null);
            GLib.assert_true(controller.active_tool == ToolType.SELECT);
            GLib.assert_cmpfloat(controller.zoom_level, GLib.CompareOperator.EQ, 1.0);
        });

        GLib.Test.add_func("/controller/create_and_list_walls", () => {
            var controller = new CanvasController();
            GLib.assert_true(controller.create_wall(make_controller_square(100.0)));
            GLib.assert_cmpint(controller.shape_count(), GLib.CompareOperator.EQ, 1);
            GLib.assert_cmpint(controller.all_shapes().length, GLib.CompareOperator.EQ, 1);
        });

        GLib.Test.add_func("/controller/create_invalid_wall_rejected", () => {
            var controller = new CanvasController();
            var wall = new Wall();
            wall.start_draw(0.0, 0.0);
            GLib.assert_false(controller.create_wall(wall));
            GLib.assert_cmpint(controller.shape_count(), GLib.CompareOperator.EQ, 0);
        });

        GLib.Test.add_func("/controller/selection", () => {
            var controller = new CanvasController();
            var wall = make_controller_square(100.0);
            controller.create_wall(wall);

            controller.select_shape(wall);
            GLib.assert_true(controller.selected_shape == wall);
            GLib.assert_true(wall.is_selected);

            controller.select_shape(null);
            GLib.assert_true(controller.selected_shape == null);
            GLib.assert_false(wall.is_selected);
        });

        GLib.Test.add_func("/controller/delete_shape_clears_selection", () => {
            var controller = new CanvasController();
            var wall = make_controller_square(100.0);
            controller.create_wall(wall);
            controller.select_shape(wall);

            controller.delete_shape(wall);
            GLib.assert_cmpint(controller.shape_count(), GLib.CompareOperator.EQ, 0);
            GLib.assert_true(controller.selected_shape == null);
        });

        GLib.Test.add_func("/controller/clear", () => {
            var controller = new CanvasController();
            controller.create_wall(make_controller_square(100.0));
            controller.clear();
            GLib.assert_cmpint(controller.shape_count(), GLib.CompareOperator.EQ, 0);
        });

        GLib.Test.add_func("/controller/tool_and_zoom_state", () => {
            var controller = new CanvasController();
            controller.set_tool(ToolType.WALL);
            GLib.assert_true(controller.active_tool == ToolType.WALL);

            controller.zoom_in();
            GLib.assert_cmpfloat(controller.zoom_level, GLib.CompareOperator.EQ, 1.25);
            controller.zoom_out();
            GLib.assert_cmpfloat(controller.zoom_level, GLib.CompareOperator.EQ, 1.0);
            controller.zoom_reset();
            GLib.assert_cmpfloat(controller.zoom_level, GLib.CompareOperator.EQ, 1.0);

            controller.apply_zoom_level(100.0);
            GLib.assert_cmpfloat(controller.zoom_level, GLib.CompareOperator.EQ, CanvasController.ZOOM_MAX);
            controller.apply_zoom_level(0.0);
            GLib.assert_cmpfloat(controller.zoom_level, GLib.CompareOperator.EQ, CanvasController.ZOOM_MIN);
        });

        GLib.Test.add_func("/controller/hit_shape", () => {
            var controller = new CanvasController();
            var wall = make_controller_square(200.0);
            controller.create_wall(wall);
            GLib.assert_true(controller.hit_shape(100.0, 100.0) == wall);
            GLib.assert_true(controller.hit_shape(400.0, 400.0) == null);
        });

        GLib.Test.add_func("/controller/collisions", () => {
            var controller = new CanvasController();
            var wall = make_controller_square(200.0);
            controller.create_wall(wall);

            var overlapping = make_controller_square(100.0);
            overlapping.translate(50.0, 50.0);
            GLib.assert_true(controller.collides_with_any(overlapping));

            var disjoint = make_controller_square(100.0);
            disjoint.translate(500.0, 500.0);
            GLib.assert_false(controller.collides_with_any(disjoint));
            GLib.assert_false(controller.collides_with_any(wall));

            GLib.assert_true(controller.would_block_drawing(-50.0, 100.0, 100.0, 100.0));
            GLib.assert_false(controller.would_block_drawing(400.0, 400.0, 500.0, 400.0));
        });

        GLib.Test.add_func("/validator/segment_too_short", () => {
            var error = new WallStoreValidator(1.0, 4).validate_segment();
            GLib.assert_true(error != null);
            GLib.assert_true(new WallStoreValidator(100.0, 4).validate_segment() == null);
        });

        GLib.Test.add_func("/validator/close_needs_three_vertices", () => {
            GLib.assert_true(new WallStoreValidator(100.0, 2).validate_close() != null);
            GLib.assert_true(new WallStoreValidator(100.0, 3).validate_close() == null);
            GLib.assert_true(new WallStoreValidator(100.0, 3).validate() == null);
        });

        GLib.Test.add_func("/actions/add_vertex_validation", () => {
            var wall = new Wall();
            wall.start_draw(0.0, 0.0);
            var action = new AddVertexAction(wall);

            GLib.assert_true(action.execute(1.0, 1.0) != null);
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 1);

            GLib.assert_true(action.execute(100.0, 0.0) == null);
            GLib.assert_cmpint(wall.vertex_count, GLib.CompareOperator.EQ, 2);
        });

        GLib.Test.add_func("/actions/close_wall_validation", () => {
            var wall = new Wall();
            wall.start_draw(0.0, 0.0);
            wall.add_vertex(100.0, 0.0);
            GLib.assert_true(new CloseWallAction(wall).execute() != null);
            GLib.assert_false(wall.is_closed);

            wall.add_vertex(100.0, 100.0);
            GLib.assert_true(new CloseWallAction(wall).execute() == null);
            GLib.assert_true(wall.is_closed);
        });

        GLib.Test.add_func("/actions/move_and_resize_shape", () => {
            var wall = make_controller_square(100.0);
            new MoveShapeAction(wall).execute(10.0, 20.0);
            GLib.assert_true(floats_close(wall.get_vertex_x(0), 10.0));
            GLib.assert_true(floats_close(wall.get_vertex_y(0), 20.0));

            new ResizeShapeAction(wall).execute(2.0, 2.0, 10.0, 20.0);
            GLib.assert_true(floats_close(wall.get_vertex_x(2), 210.0));
        });
    }
}
