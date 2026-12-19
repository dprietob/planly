using Planly.Editor;

namespace PlanlyTests {

    private bool floats_close (double first, double second, double epsilon = 0.001)
    {
        return Math.fabs (first - second) <= epsilon;
    }

    public void add_color_theme_tests()
    {
        GLib.Test.add_func("/color_theme/defaults_and_dark_mode", () => {
            var theme = new ColorTheme();
            GLib.assert_false(theme.is_dark);
            GLib.assert_true(floats_close(theme.active.canvas_background.red, 0.98));
            GLib.assert_true(floats_close(theme.active.canvas_background.alpha, 1.0));

            theme.set_dark_mode(true);
            GLib.assert_true(theme.is_dark);
            GLib.assert_true(floats_close(theme.active.wall_stroke.red, 0.95));
        });

        GLib.Test.add_func("/color_theme/load_parses_file", () => {
            string? directory = null;
            try {
                directory = DirUtils.make_tmp("planly-color-test-XXXXXX");
            } catch (Error error) {
                GLib.assert_not_reached();
            }
            GLib.assert_true(directory != null);
            string path = Path.build_filename(directory, "colors.conf");
            string content =
            "# test file\n"
            + "wall_stroke 0.10 0.20 0.30 0.40   0.90 0.80 0.70 0.60\n"
            + "canvas_background 0.11 0.22 0.33 1.00   0.44 0.55 0.66 1.00\n";
            try {
                GLib.assert_true(FileUtils.set_contents(path, content));
            } catch (Error error) {
                GLib.assert_not_reached();
            }

            var theme = new ColorTheme();
            theme.load(path);

            GLib.assert_true(floats_close(theme.light.wall_stroke.red, 0.10));
            GLib.assert_true(floats_close(theme.light.wall_stroke.alpha, 0.40));
            GLib.assert_true(floats_close(theme.dark.wall_stroke.red, 0.90));
            GLib.assert_true(floats_close(theme.light.canvas_background.blue, 0.33));
            GLib.assert_true(floats_close(theme.dark.canvas_background.red, 0.44));

            FileUtils.unlink(path);
            DirUtils.remove(directory);
        });

        GLib.Test.add_func("/color_theme/load_feature_colors_and_ignore_obsolete", () => {
            string? directory = null;
            try {
                directory = DirUtils.make_tmp("planly-color-test-XXXXXX");
            } catch (Error error) {
                GLib.assert_not_reached();
            }
            GLib.assert_true(directory != null);
            string path = Path.build_filename(directory, "colors.conf");
            string content =
            "# new keys mixed with obsolete ones\n"
            + "opening_fill 0.11 0.22 0.33 1.00   0.44 0.55 0.66 1.00\n"
            + "column_hover 0.77 0.66 0.55 1.00   0.33 0.44 0.55 1.00\n"
            + "obsolete_palette_key 0.1 0.2 0.3 1.0   0.4 0.5 0.6 1.0\n";
            try {
                GLib.assert_true(FileUtils.set_contents(path, content));
            } catch (Error error) {
                GLib.assert_not_reached();
            }

            var theme = new ColorTheme();
            theme.load(path);
            GLib.assert_true(floats_close(theme.light.opening_fill.red, 0.11));
            GLib.assert_true(floats_close(theme.dark.opening_fill.blue, 0.66));
            GLib.assert_true(floats_close(theme.light.column_hover.green, 0.66));
            GLib.assert_true(floats_close(theme.dark.column_hover.red, 0.33));
            // Unspecified keys keep their defaults.
            GLib.assert_true(floats_close(theme.light.column_fill.red, 0.55));

            FileUtils.unlink(path);
            DirUtils.remove(directory);
        });

        GLib.Test.add_func("/color_theme/load_creates_default_file", () => {
            string? directory = null;
            try {
                directory = DirUtils.make_tmp("planly-color-test-XXXXXX");
            } catch (Error error) {
                GLib.assert_not_reached();
            }
            string path = Path.build_filename(directory, "colors.conf");

            var theme = new ColorTheme();
            theme.load(path);

            GLib.assert_true(FileUtils.test(path, FileTest.EXISTS));
            GLib.assert_true(floats_close(theme.light.wall_stroke.red, 0.05));

            FileUtils.unlink(path);
            DirUtils.remove(directory);
        });
        GLib.Test.add_func("/color_theme/furniture_keys", () => {
            var theme = new ColorTheme();
            GLib.assert_true(floats_close(theme.light.furniture_fill.red, 0.72));
            GLib.assert_true(floats_close(theme.dark.furniture_warning.red, 1.00));
            theme.set_dark_mode(true);
            GLib.assert_true(floats_close(theme.active.furniture_stroke.alpha, 0.90));
        });
    }
}
