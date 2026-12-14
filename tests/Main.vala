int main(string[] arguments)
{
    GLib.Test.init(ref arguments);

    PlanlyTests.add_drawing_math_tests();
    PlanlyTests.add_wall_tests();
    PlanlyTests.add_canvas_controller_tests();
    PlanlyTests.add_color_theme_tests();

    return GLib.Test.run();
}
