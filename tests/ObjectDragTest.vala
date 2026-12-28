using Planly.Domain;
using Planly.Editor;
using Planly.Geometry;

namespace PlanlyTests {

    private WallSegment drag_draw_wall (EditorController controller,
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

    private Ray drag_floor_ray (double x, double y)
    {
        return new Ray (Vec3 ((float) x, 5.0f, (float) y),
            Vec3 (0.0f, -1.0f, 0.0f));
    }

    public void add_object_drag_tests ()
    {
        GLib.Test.add_func ("/editor/object_drag_furniture_updates_and_undoes", () => {
            var controller = new EditorController ();
            drag_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            drag_draw_wall (controller, 4.0, 0.0, 4.0, 3.0);
            drag_draw_wall (controller, 4.0, 3.0, 0.0, 3.0);
            drag_draw_wall (controller, 0.0, 3.0, 0.0, 0.0);
            controller.auto_fit_furniture = false;
            controller.tool = EditorTool.FURNITURE;
            GLib.assert_true (controller.place_at (2.0, 1.5));
            var item = controller.selected_furniture;
            GLib.assert_true (item != null);

            controller.tool = EditorTool.SELECT;
            controller.select_furniture (item);
            controller.begin_edit ();
            var drag = new ObjectDrag (controller);
            GLib.assert_true (drag.begin (ObjectDragKind.FURNITURE, item.id,
                drag_floor_ray (2.0, 1.5)));
            GLib.assert_true (drag.active);
            GLib.assert_true (drag.drag_to (drag_floor_ray (2.5, 1.5)));
            GLib.assert_true (doubles_close (2.5, item.x));
            GLib.assert_true (doubles_close (1.5, item.y));
            drag.end ();
            controller.finish_edit ();
            GLib.assert_false (drag.active);

            controller.undo ();
            GLib.assert_true (doubles_close (2.0,
                controller.plan.furniture ()[0].x));
        });

        GLib.Test.add_func ("/editor/object_drag_opening_slides_along_wall", () => {
            var controller = new EditorController ();
            var wall = drag_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.tool = EditorTool.DOOR;
            GLib.assert_true (controller.place_at (2.0, 0.0));
            var door = controller.selected_opening;
            GLib.assert_true (door != null);

            var ray_at_two = new Ray (Vec3 (2.0f, 1.0f, -5.0f),
                Vec3 (0.0f, 0.0f, 1.0f));
            var ray_at_three = new Ray (Vec3 (3.0f, 1.0f, -5.0f),
                Vec3 (0.0f, 0.0f, 1.0f));
            var beyond_end = new Ray (Vec3 (9.0f, 1.0f, -5.0f),
                Vec3 (0.0f, 0.0f, 1.0f));
            controller.begin_edit ();
            var drag = new ObjectDrag (controller);
            GLib.assert_true (drag.begin (ObjectDragKind.OPENING, door.id,
                ray_at_two));
            GLib.assert_true (drag.drag_to (ray_at_three));
            GLib.assert_true (doubles_close (3.0, door.offset));
            GLib.assert_true (drag.drag_to (beyond_end));
            GLib.assert_true (doubles_close (wall.length - door.width / 2.0,
                door.offset));
            drag.end ();
            controller.finish_edit ();

            controller.undo ();
            GLib.assert_true (doubles_close (2.0,
                controller.plan.opening_by_id (door.id).offset));
        });

        GLib.Test.add_func ("/editor/object_drag_column_and_point", () => {
            var controller = new EditorController ();
            var column = controller.plan.add_column (1.0, 1.0, 0.3, 0.3, 2.5);
            controller.tool = EditorTool.INSTALLATION_POINT;
            GLib.assert_true (controller.place_at (2.0, 1.0));
            var point = controller.selected_installation_point;
            GLib.assert_true (point != null);
            controller.begin_edit ();

            var column_drag = new ObjectDrag (controller);
            GLib.assert_true (column_drag.begin (ObjectDragKind.COLUMN,
                column.id, drag_floor_ray (1.0, 1.0)));
            GLib.assert_true (column_drag.drag_to (drag_floor_ray (1.5, 1.5)));
            GLib.assert_true (doubles_close (1.5, column.x));
            GLib.assert_true (doubles_close (1.5, column.y));
            column_drag.end ();

            var point_drag = new ObjectDrag (controller);
            GLib.assert_true (point_drag.begin (ObjectDragKind.INSTALLATION_POINT,
                point.id, drag_floor_ray (2.0, 1.0)));
            GLib.assert_true (point_drag.drag_to (drag_floor_ray (2.5, 1.0)));
            GLib.assert_true (doubles_close (2.5, point.x));
            GLib.assert_true (doubles_close (1.0, point.y));
            point_drag.end ();
            controller.finish_edit ();

            controller.undo ();
            GLib.assert_true (doubles_close (2.0,
                controller.plan.installation_point_by_id (point.id).x));
            controller.undo ();
            GLib.assert_true (doubles_close (1.0,
                controller.plan.column_by_id (column.id).x));
        });

        GLib.Test.add_func ("/editor/object_drag_rejects_missing_object_and_parallel_ray", () => {
            var controller = new EditorController ();
            var drag = new ObjectDrag (controller);
            var horizontal = new Ray (Vec3 (0.0f, 1.0f, 0.0f),
                Vec3 (1.0f, 0.0f, 0.0f));
            GLib.assert_false (drag.begin (ObjectDragKind.FURNITURE, 999,
                drag_floor_ray (0.0, 0.0)));
            GLib.assert_false (drag.begin (ObjectDragKind.COLUMN, 999,
                horizontal));
            GLib.assert_false (drag.drag_to (drag_floor_ray (0.0, 0.0)));
        });
    }
}
