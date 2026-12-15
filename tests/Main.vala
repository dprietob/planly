int main(string[] arguments)
{
    GLib.Test.init(ref arguments);

    PlanlyTests.add_drawing_math_tests();
    PlanlyTests.add_wall_tests();
    PlanlyTests.add_canvas_controller_tests();
    PlanlyTests.add_color_theme_tests();
    PlanlyTests.add_geometry_tests();
    PlanlyTests.add_orbit_camera_tests();
    PlanlyTests.add_obj_model_tests();
    PlanlyTests.add_node_tests();
    PlanlyTests.add_wall_segment_tests();
    PlanlyTests.add_wall_graph_tests();
    PlanlyTests.add_room_tests();
    PlanlyTests.add_floor_plan_tests();

    return GLib.Test.run();
}
