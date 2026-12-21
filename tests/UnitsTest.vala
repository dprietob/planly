using Planly.Editor;

namespace PlanlyTests {

    public void add_units_tests ()
    {
        GLib.Test.add_func ("/units/metric_formatting", () => {
            var units = new Units ();
            GLib.assert_true (units.format_length (3.0) == "3 m");
            GLib.assert_true (units.format_length (2.35) == "2.35 m");
            GLib.assert_true (units.format_length (0.12) == "0.12 m");
            GLib.assert_true (units.format_length (0.0) == "0 m");
            GLib.assert_true (units.format_area (12.5) == "12.5 m²");
            GLib.assert_true (units.format_angle (90.0) == "90°");
            GLib.assert_true (units.format_angle (22.5) == "22.5°");
        });

        GLib.Test.add_func ("/units/imperial_formatting", () => {
            var units = new Units (UnitSystem.IMPERIAL);
            GLib.assert_true (units.format_length (0.3048) == "1'");
            GLib.assert_true (units.format_length (3.048) == "10'");
            GLib.assert_true (units.format_length (3.0) == "9' 10.1\"");
            GLib.assert_true (units.format_length (0.0254) == "1\"");
            GLib.assert_true (units.format_length (-0.3048) == "-1'");
            GLib.assert_true (units.format_area (1.0) == "10.8 ft²");
            GLib.assert_true (units.format_angle (90.0) == "90°");
        });

        GLib.Test.add_func ("/units/display_conversions", () => {
            var metric = new Units ();
            GLib.assert_true (doubles_close (12.0, metric.display_thickness (0.12)));
            GLib.assert_true (doubles_close (0.12, metric.thickness_from_display (12.0)));
            GLib.assert_true (doubles_close (2.5, metric.display_length (2.5)));
            GLib.assert_true (doubles_close (2.5, metric.length_from_display (2.5)));

            var imperial = new Units (UnitSystem.IMPERIAL);
            GLib.assert_true (doubles_close (4.7244,
                imperial.display_thickness (0.12), 0.001));
            GLib.assert_true (doubles_close (0.12,
                imperial.thickness_from_display (imperial.display_thickness (0.12)), 0.0001));
            GLib.assert_true (doubles_close (3.0,
                imperial.length_from_display (imperial.display_length (3.0)), 0.0001));
        });

        GLib.Test.add_func ("/units/parse_length_units", () => {
            var units = new Units ();
            bool ok = false;

            GLib.assert_true (doubles_close (2.5, units.parse_length ("2.5 m", out ok)));
            GLib.assert_true (ok);
            GLib.assert_true (doubles_close (2.5, units.parse_length ("250cm", out ok)));
            GLib.assert_true (ok);
            GLib.assert_true (doubles_close (3.048, units.parse_length ("10ft", out ok), 0.0001));
            GLib.assert_true (ok);
            GLib.assert_true (doubles_close (2.5908, units.parse_length ("8' 6\"", out ok), 0.0001));
            GLib.assert_true (ok);
            GLib.assert_true (doubles_close (0.12, units.parse_length ("120mm", out ok), 0.0001));
            GLib.assert_true (ok);

            GLib.assert_true (doubles_close (3.0, units.parse_length ("3", out ok)));
            GLib.assert_true (ok);

            var imperial = new Units (UnitSystem.IMPERIAL);
            GLib.assert_true (doubles_close (0.9144, imperial.parse_length ("3", out ok), 0.0001));
            GLib.assert_true (ok);

            units.parse_length ("not a number", out ok);
            GLib.assert_false (ok);
        });

        GLib.Test.add_func ("/units/prices_and_excess", () => {
            var metric = new Units ();
            GLib.assert_true (metric.format_excess (0.10) == "10 cm");
            GLib.assert_true (metric.format_excess (-0.025) == "2.5 cm");
            GLib.assert_true (metric.format_price (12.5) == "12.50 €");
            GLib.assert_true (metric.format_price_per_area (20.0) == "20.00 €/m²");
            GLib.assert_true (metric.price_suffix () == "€");

            var imperial = new Units (UnitSystem.IMPERIAL);
            GLib.assert_true (imperial.format_excess (0.10) == "3.9 in");
            GLib.assert_true (doubles_close (0.09290304,
                imperial.display_price_per_area (1.0), 0.000001));
            GLib.assert_true (doubles_close (20.0,
                imperial.price_per_area_from_display (
                    imperial.display_price_per_area (20.0)), 0.000001));
            GLib.assert_true (imperial.format_price_per_area (20.0).contains ("€/ft²"));
            GLib.assert_true (doubles_close (
                imperial.price_per_length_from_display (
                    imperial.display_price_per_length (4.0)), 4.0, 0.000001));
            GLib.assert_true (imperial.length_rate_suffix () == "€/ft");
            GLib.assert_true (new Units ().length_rate_suffix () == "€/m");
        });

        GLib.Test.add_func ("/units/switching_system", () => {
            var units = new Units ();
            GLib.assert_true (units.length_suffix () == "m");
            GLib.assert_true (units.thickness_suffix () == "cm");
            units.use_system (UnitSystem.IMPERIAL);
            GLib.assert_true (units.length_suffix () == "ft");
            GLib.assert_true (units.thickness_suffix () == "in");
            GLib.assert_true (units.system == UnitSystem.IMPERIAL);
        });
    }
}
