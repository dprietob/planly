using Planly.Canvas;

namespace PlanlyTests {

    private bool floats_close(double first, double second, double epsilon = 0.001)
    {
        return Math.fabs(first - second) < epsilon;
    }

    public void add_drawing_math_tests()
    {
        GLib.Test.add_func("/drawing_math/round", () => {
            GLib.assert_true(floats_close(DrawingMath.round(1.23456), 1.235));
            GLib.assert_true(floats_close(DrawingMath.round(2.0), 2.0));
        });

        GLib.Test.add_func("/drawing_math/convert_pixels_to_meters", () => {
            // The canvas scale is 200 px = 1 m.
            GLib.assert_true(floats_close(
                DrawingMath.convert_pixels_to_meters(200.0), 1.0));
            GLib.assert_true(floats_close(
                DrawingMath.convert_pixels_to_meters(400.0), 2.0));
            GLib.assert_true(floats_close(
                DrawingMath.convert_pixels_to_meters(50.0), 0.25));
        });

        GLib.Test.add_func("/drawing_math/snap_angle_to_cardinal", () => {
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(0.0), GLib.CompareOperator.EQ, 0.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(22.0), GLib.CompareOperator.EQ, 0.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(23.0), GLib.CompareOperator.EQ, 45.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(67.0), GLib.CompareOperator.EQ, 45.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(68.0), GLib.CompareOperator.EQ, 90.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(180.0), GLib.CompareOperator.EQ, 180.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(270.0), GLib.CompareOperator.EQ, 270.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(337.0), GLib.CompareOperator.EQ, 315.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(338.0), GLib.CompareOperator.EQ, 0.0);
            GLib.assert_cmpfloat(DrawingMath.snap_angle_to_cardinal(-10.0), GLib.CompareOperator.EQ, 0.0);
        });
    }
}
