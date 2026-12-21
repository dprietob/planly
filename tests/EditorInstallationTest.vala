using Planly.Editor;
using Planly.Domain;

namespace PlanlyTests {

    private WallSegment installation_draw_wall (EditorController controller,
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

    public void add_editor_installation_tests ()
    {
        GLib.Test.add_func ("/editor/installation_defaults", () => {
            var controller = new EditorController ();
            GLib.assert_true (controller.installation_point_kind
                == InstallationPointKind.SOCKET);
            GLib.assert_true (controller.installation_route_system
                == InstallationSystem.ELECTRICAL);
            GLib.assert_true (controller.selected_installation_point == null);
            GLib.assert_true (controller.selected_installation_route == null);
            GLib.assert_false (controller.is_drawing_route);
        });

        GLib.Test.add_func ("/editor/place_point_snaps_to_wall_and_undo", () => {
            var controller = new EditorController ();
            var wall = installation_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.tool = EditorTool.INSTALLATION_POINT;
            controller.installation_point_kind = InstallationPointKind.SOCKET;

            GLib.assert_true (controller.place_at (2.0, 0.03));
            var point = controller.selected_installation_point;
            GLib.assert_true (point != null);
            GLib.assert_true (controller.selected_wall == null);
            GLib.assert_true (doubles_close (2.0, point.x));
            GLib.assert_true (doubles_close (0.0, point.y));
            GLib.assert_true (doubles_close (0.3, point.height));
            GLib.assert_true (point.mount == InstallationMount.WALL);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.installation_point_count);
            GLib.assert_true (controller.selection_summary ().contains (
                "Socket"));
            uint point_id = point.id;

            controller.undo ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.installation_point_count);
            GLib.assert_true (controller.selected_installation_point == null);

            controller.redo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.installation_point_count);
            GLib.assert_true (controller.selected_installation_point != null);
            GLib.assert_cmpuint (point_id, GLib.CompareOperator.EQ,
                controller.selected_installation_point.id);

            controller.tool = EditorTool.SELECT;
            GLib.assert_true (controller.select_at (2.0, 0.0));
            GLib.assert_true (controller.selected_installation_point != null);
            GLib.assert_true (controller.delete_selection ());
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.installation_point_count);
            controller.undo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.installation_point_count);
        });

        GLib.Test.add_func ("/editor/point_inspector_edits_and_drag", () => {
            var controller = new EditorController ();
            var wall = installation_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.tool = EditorTool.INSTALLATION_POINT;
            controller.installation_point_kind = InstallationPointKind.SWITCH;
            GLib.assert_true (controller.place_at (1.0, 0.0));
            var point = controller.selected_installation_point;
            GLib.assert_true (point != null);
            GLib.assert_true (doubles_close (1.0, point.x));

            GLib.assert_true (controller.set_installation_point_height (
                point, 1.3));
            GLib.assert_true (doubles_close (1.3, point.height));
            GLib.assert_true (controller.set_installation_point_price (point,
                12.5));
            GLib.assert_true (doubles_close (12.5, point.price));
            GLib.assert_true (controller.set_installation_point_mount (point,
                InstallationMount.CEILING));
            GLib.assert_true (point.mount == InstallationMount.CEILING);

            controller.undo ();
            GLib.assert_true (controller.selected_installation_point.mount
                == InstallationMount.WALL);
            controller.undo ();
            GLib.assert_true (doubles_close (0.0,
                controller.selected_installation_point.price));
            controller.undo ();
            GLib.assert_true (doubles_close (1.1,
                controller.selected_installation_point.height));

            point = controller.selected_installation_point;
            controller.begin_edit ();
            GLib.assert_true (controller.move_installation_point (point,
                2.5, 0.0, 1.1));
            controller.finish_edit ();
            GLib.assert_true (doubles_close (2.5, point.x));
            GLib.assert_true (doubles_close (2.5,
                controller.plan.installation_points ()[0].x));
            controller.undo ();
            GLib.assert_true (doubles_close (1.0,
                controller.plan.installation_points ()[0].x));
        });

        GLib.Test.add_func ("/editor/route_draft_finish_edit_and_undo", () => {
            var controller = new EditorController ();
            installation_draw_wall (controller, 0.0, 0.0, 4.0, 0.0);
            controller.tool = EditorTool.INSTALLATION_ROUTE;
            controller.installation_route_system = InstallationSystem.NETWORK;

            GLib.assert_true (controller.place_at (0.5, 0.0));
            GLib.assert_true (controller.is_drawing_route);
            GLib.assert_true (controller.place_at (2.5, 0.0));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                controller.route_draft_vertices ().length);
            var route = controller.finish_installation_route ();
            GLib.assert_true (route != null);
            GLib.assert_false (controller.is_drawing_route);
            GLib.assert_true (controller.selected_installation_route == route);
            GLib.assert_true (route.system == InstallationSystem.NETWORK);
            GLib.assert_true (doubles_close (2.0, route.length ()));
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.installation_route_count);
            GLib.assert_true (controller.selection_summary ().contains (
                "Network"));
            var vertices = route.vertices ();
            GLib.assert_true (doubles_close (controller.plan.default_height,
                vertices[0].height));

            GLib.assert_true (controller.set_installation_route_radius (route,
                0.02));
            GLib.assert_true (doubles_close (0.02, route.radius));
            GLib.assert_true (controller.set_installation_route_price_per_meter (
                route, 3.0));
            GLib.assert_true (controller.add_installation_route_vertex (route,
                2.5, 1.0, 2.5));
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, route.vertex_count);
            GLib.assert_true (controller.remove_installation_route_vertex (
                route, 2));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, route.vertex_count);

            controller.undo ();
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ,
                controller.selected_installation_route.vertex_count);
            controller.undo ();
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                controller.selected_installation_route.vertex_count);
            controller.undo ();
            GLib.assert_true (doubles_close (0.0,
                controller.selected_installation_route.price_per_meter));
            controller.undo ();
            GLib.assert_true (doubles_close (
                InstallationRoute.NETWORK_RADIUS,
                controller.selected_installation_route.radius));
            controller.undo ();
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.installation_route_count);

            controller.redo ();
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.plan.installation_route_count);
            controller.tool = EditorTool.SELECT;
            GLib.assert_true (controller.select_at (1.5, 0.0));
            GLib.assert_true (controller.selected_installation_route != null);
            GLib.assert_true (controller.delete_selection ());
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.installation_route_count);
        });

        GLib.Test.add_func ("/editor/route_draft_cancel_and_short_finish", () => {
            var controller = new EditorController ();
            controller.tool = EditorTool.INSTALLATION_ROUTE;
            GLib.assert_true (controller.place_at (1.0, 1.0));
            GLib.assert_true (controller.finish_installation_route () == null);
            GLib.assert_false (controller.is_drawing_route);

            GLib.assert_true (controller.place_at (1.0, 1.0));
            GLib.assert_true (controller.place_at (2.0, 1.0));
            GLib.assert_true (controller.remove_last_installation_route_vertex ());
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.route_draft_vertices ().length);
            controller.cancel_installation_route_draft ();
            GLib.assert_false (controller.is_drawing_route);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.installation_route_count);
        });

        GLib.Test.add_func ("/editor/point_and_route_tool_kinds", () => {
            var controller = new EditorController ();
            controller.tool = EditorTool.INSTALLATION_POINT;
            controller.installation_point_kind =
                InstallationPointKind.CEILING_LAMP;
            GLib.assert_true (controller.place_at (1.23, 2.34));
            var lamp = controller.selected_installation_point;
            GLib.assert_true (lamp != null);
            GLib.assert_true (lamp.kind == InstallationPointKind.CEILING_LAMP);
            GLib.assert_true (lamp.mount == InstallationMount.CEILING);
            GLib.assert_true (doubles_close (2.5, lamp.height));
            GLib.assert_true (doubles_close (1.23, lamp.x));
            GLib.assert_true (doubles_close (2.34, lamp.y));

            controller.installation_point_kind = InstallationPointKind.DRAIN;
            GLib.assert_true (controller.place_at (3.0, 3.0));
            var drain = controller.selected_installation_point;
            GLib.assert_true (drain != null);
            GLib.assert_true (drain.mount == InstallationMount.FLOOR);
            GLib.assert_true (doubles_close (0.0, drain.height));

            GLib.assert_true (controller.set_installation_point_position (drain,
                4.0, 4.0, 0.2));
            GLib.assert_true (doubles_close (4.0, drain.x));
            GLib.assert_true (doubles_close (0.2, drain.height));
        });

        GLib.Test.add_func ("/editor/installation_warnings_and_cost", () => {
            var controller = new EditorController ();
            controller.tool = EditorTool.INSTALLATION_POINT;
            controller.installation_point_kind = InstallationPointKind.SOCKET;
            GLib.assert_true (controller.place_at (1.0, 1.0));
            var point = controller.selected_installation_point;
            GLib.assert_true (point != null);
            GLib.assert_true (controller.installation_warnings ().length == 1);
            GLib.assert_true (controller.installation_warnings ()[0].kind
                == InstallationWarningKind.POINT_NEEDS_WALL);
            GLib.assert_true (controller.installation_warning_text (
                controller.installation_warnings ()[0]).contains ("wall"));

            controller.tool = EditorTool.INSTALLATION_ROUTE;
            GLib.assert_true (controller.place_at (0.0, 0.0));
            GLib.assert_true (controller.place_at (2.0, 0.0));
            var route = controller.finish_installation_route ();
            GLib.assert_true (route != null);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                controller.installation_warnings ().length);

            GLib.assert_true (controller.set_installation_point_price (point,
                20.0));
            GLib.assert_true (controller.set_installation_route_price_per_meter (
                route, 5.0));
            var estimate = controller.cost_estimate ();
            GLib.assert_true (doubles_close (20.0,
                estimate.installation_points_total));
            GLib.assert_true (doubles_close (10.0,
                estimate.installation_routes_total));
            GLib.assert_true (doubles_close (30.0,
                estimate.installation_total));
            GLib.assert_true (doubles_close (30.0, estimate.total));
        });
    }
}
