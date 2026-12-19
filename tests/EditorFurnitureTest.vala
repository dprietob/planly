using Planly.Editor;
using Planly.Domain;

namespace PlanlyTests {

    private WallSegment furniture_draw_wall (EditorController controller,
        double start_x, double start_y, double end_x, double end_y)
    {
        controller.tool = EditorTool.WALL;
        if (controller.draft == null) {
            controller.start_wall (start_x, start_y);
        }
        controller.update_draft (end_x, end_y, false);
        var wall = controller.commit_draft ();
        controller.end_wall_chain ();
        return wall;
    }

    private void furniture_draw_room (EditorController controller)
    {
        furniture_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
        furniture_draw_wall (controller, 4.0, 0.0, 4.0, 3.0);
        furniture_draw_wall (controller, 4.0, 3.0, 0.0, 3.0);
        furniture_draw_wall (controller, 0.0, 3.0, 0.0, 0.0);
    }

    public void add_editor_furniture_tests ()
    {
        GLib.Test.add_func ("/editor/furniture_tool_defaults", () => {
            var controller = new EditorController ();
            GLib.assert_true (controller.furniture_kind == FurnitureKind.RECTANGLE);
            GLib.assert_true (controller.auto_fit_furniture);
            GLib.assert_true (controller.selected_furniture == null);
        });

        GLib.Test.add_func ("/editor/place_furniture_and_undo", () => {
            var controller = new EditorController ();
            furniture_draw_room (controller);
            controller.auto_fit_furniture = false;
            controller.tool = EditorTool.FURNITURE;

            GLib.assert_true (controller.place_at (2.0, 1.5));
            var item = controller.selected_furniture;
            GLib.assert_true (item != null);
            GLib.assert_true (controller.selected_wall == null);
            GLib.assert_true (doubles_close (2.0, item.x));
            GLib.assert_true (doubles_close (1.5, item.y));
            GLib.assert_true (doubles_close (1.2, item.width));
            GLib.assert_true (doubles_close (0.6, item.depth));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.furniture_count);
            GLib.assert_true (controller.selection_summary ().contains ("Rectangle"));
            uint item_id = item.id;

            controller.undo ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.furniture_count);
            GLib.assert_true (controller.selected_furniture == null);

            controller.redo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.furniture_count);
            GLib.assert_true (controller.selected_furniture != null);
            GLib.assert_cmpuint (item_id, GLib.CompareOperator.EQ,
                controller.selected_furniture.id);
        });

        GLib.Test.add_func ("/editor/place_furniture_fits_wall", () => {
            var controller = new EditorController ();
            var wall = furniture_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.tool = EditorTool.FURNITURE;

            GLib.assert_true (controller.place_at (2.0, 0.4));
            var item = controller.selected_furniture;
            GLib.assert_true (item != null);
            GLib.assert_true (controller.plan.fitted_wall (item) == wall);
            GLib.assert_true (doubles_close (2.0, item.x));
            GLib.assert_true (doubles_close (0.12 / 2.0 + 0.6 / 2.0, item.y));
            GLib.assert_true (doubles_close (0.0, item.rotation_degrees));
        });

        GLib.Test.add_func ("/editor/painting_requires_wall", () => {
            var controller = new EditorController ();
            string last_error = "";
            controller.error_reported.connect ((message) => {
                last_error = message;
            });
            controller.auto_fit_furniture = false;
            controller.furniture_kind = FurnitureKind.PAINTING;
            controller.tool = EditorTool.FURNITURE;

            GLib.assert_false (controller.place_at (1.0, 1.0));
            GLib.assert_true (last_error.length > 0);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.furniture_count);

            var wall = furniture_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.tool = EditorTool.FURNITURE;
            GLib.assert_true (controller.place_at (2.0, 0.4));
            var painting = controller.selected_furniture;
            GLib.assert_true (painting != null);
            GLib.assert_true (controller.plan.fitted_wall (painting) == wall);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.warnings ().length);

            // Moving it off the wall raises the localized wall-required warning.
            GLib.assert_true (controller.set_furniture_position (painting, 2.0, 1.5));
            var warnings = controller.warnings ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind == PlanWarningKind.NEEDS_WALL);
            GLib.assert_true (controller.warning_text (warnings[0]).contains (
                "against a wall"));
        });

        GLib.Test.add_func ("/editor/furniture_inspector_edits_undo", () => {
            var controller = new EditorController ();
            furniture_draw_room (controller);
            controller.auto_fit_furniture = false;
            controller.tool = EditorTool.FURNITURE;
            GLib.assert_true (controller.place_at (2.0, 1.5));
            var item = controller.selected_furniture;
            GLib.assert_true (item != null);

            GLib.assert_true (controller.set_furniture_position (item, 1.0, 2.0));
            GLib.assert_true (doubles_close (1.0, item.x));
            GLib.assert_true (doubles_close (2.0, item.y));
            GLib.assert_true (controller.set_furniture_size (item, 1.5, 0.8));
            GLib.assert_true (doubles_close (1.5, item.width));
            GLib.assert_true (doubles_close (0.8, item.depth));
            GLib.assert_true (controller.set_furniture_rotation (item, 45.0));
            GLib.assert_true (doubles_close (45.0, item.rotation_degrees));
            GLib.assert_true (controller.set_furniture_price (item, 250.0));
            GLib.assert_true (doubles_close (250.0, item.price));

            controller.undo ();
            item = controller.selected_furniture;
            GLib.assert_true (item != null);
            GLib.assert_true (doubles_close (0.0, item.price));
            controller.undo ();
            item = controller.selected_furniture;
            GLib.assert_true (item != null);
            GLib.assert_true (doubles_close (0.0, item.rotation_degrees));
            controller.undo ();
            item = controller.selected_furniture;
            GLib.assert_true (item != null);
            GLib.assert_true (doubles_close (1.2, item.width));
            GLib.assert_true (doubles_close (0.6, item.depth));
            controller.undo ();
            item = controller.selected_furniture;
            GLib.assert_true (item != null);
            GLib.assert_true (doubles_close (2.0, item.x));
            GLib.assert_true (doubles_close (1.5, item.y));
        });

        GLib.Test.add_func ("/editor/fitted_furniture_resize_keeps_wall", () => {
            var controller = new EditorController ();
            var wall = furniture_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.tool = EditorTool.FURNITURE;
            GLib.assert_true (controller.place_at (2.0, 0.4));
            var item = controller.selected_furniture;
            GLib.assert_true (item != null);
            double initial_y = item.y;
            double back_y = item.y - item.depth / 2.0;

            GLib.assert_true (controller.set_furniture_depth (item, 1.0));
            GLib.assert_true (doubles_close (1.0, item.depth));
            GLib.assert_true (doubles_close (initial_y + 0.2, item.y));
            GLib.assert_true (doubles_close (back_y, item.y - item.depth / 2.0));
            GLib.assert_true (controller.plan.fitted_wall (item) == wall);

            controller.undo ();
            item = controller.selected_furniture;
            GLib.assert_true (item != null);
            GLib.assert_true (doubles_close (0.6, item.depth));
            GLib.assert_true (doubles_close (initial_y, item.y));
        });

        GLib.Test.add_func ("/editor/drag_snap_furniture_to_wall", () => {
            var controller = new EditorController ();
            var wall = furniture_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.auto_fit_furniture = false;
            controller.tool = EditorTool.FURNITURE;
            GLib.assert_true (controller.place_at (2.0, 1.5));
            var item = controller.selected_furniture;
            GLib.assert_true (item != null);
            GLib.assert_false (controller.snap_furniture_move (item, 2.0, 1.5));

            controller.begin_edit ();
            GLib.assert_true (controller.snap_furniture_move (item, 2.0, 0.5));
            GLib.assert_true (controller.plan.fitted_wall (item) == wall);
            GLib.assert_true (doubles_close (0.12 / 2.0 + 0.6 / 2.0, item.y));
            controller.finish_edit ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.furniture_count);

            controller.undo ();
            var restored = controller.plan.furniture ()[0];
            GLib.assert_true (doubles_close (1.5, restored.y));
            GLib.assert_true (controller.plan.fitted_wall (restored) == null);
        });

        GLib.Test.add_func ("/editor/delete_furniture_and_pick", () => {
            var controller = new EditorController ();
            furniture_draw_room (controller);
            controller.auto_fit_furniture = false;
            controller.tool = EditorTool.FURNITURE;
            GLib.assert_true (controller.place_at (2.0, 1.5));
            var item = controller.selected_furniture;
            GLib.assert_true (item != null);

            controller.tool = EditorTool.SELECT;
            GLib.assert_true (controller.select_at (2.0, 1.5));
            GLib.assert_true (controller.selected_furniture != null);
            GLib.assert_true (controller.selection_summary ().contains ("1.2 m"));

            uint item_id = item.id;
            GLib.assert_true (controller.delete_selection ());
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.furniture_count);
            GLib.assert_true (controller.selected_furniture == null);
            controller.undo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.furniture_count);
            GLib.assert_true (controller.selected_furniture != null);
            GLib.assert_cmpuint (item_id, GLib.CompareOperator.EQ,
                controller.selected_furniture.id);
        });

        GLib.Test.add_func ("/editor/furniture_warnings_and_cost", () => {
            var controller = new EditorController ();
            furniture_draw_room (controller);
            controller.auto_fit_furniture = false;
            controller.tool = EditorTool.FURNITURE;
            GLib.assert_true (controller.place_at (3.5, 1.5));
            var item = controller.selected_furniture;
            GLib.assert_true (item != null);

            var warnings = controller.warnings ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind == PlanWarningKind.OUTSIDE_ROOM);
            GLib.assert_true (controller.warning_text (warnings[0]).contains (
                "10 cm"));
            controller.set_unit_system (UnitSystem.IMPERIAL);
            GLib.assert_true (controller.warning_text (warnings[0]).contains (
                "in"));
            controller.set_unit_system (UnitSystem.METRIC);

            GLib.assert_true (controller.set_furniture_price (item, 50.0));
            controller.set_floor_price_per_square_meter (20.0);
            controller.set_wall_price_per_square_meter (10.0);
            var estimate = controller.cost_estimate ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                estimate.furniture_count);
            GLib.assert_true (doubles_close (50.0, estimate.furniture_total));
            GLib.assert_true (doubles_close (240.0, estimate.floor_total));
            GLib.assert_true (doubles_close (700.0, estimate.wall_total));
            GLib.assert_true (doubles_close (990.0, estimate.total));
        });
    }
}
