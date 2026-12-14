namespace Planly.Canvas {

    // A single RGBA color with values between 0.0 and 1.0, ready for Cairo.
    public struct AppColor
    {
        public double red;
        public double green;
        public double blue;
        public double alpha;

        // Applies this color as the source of the given Cairo context.
        public void apply(Cairo.Context context)
        {
            context.set_source_rgba(red, green, blue, alpha);
        }

        // Returns a copy of this color with a different opacity.
        public AppColor with_alpha(double new_alpha)
        {
            return { red, green, blue, new_alpha };
        }
    }

    // A complete color palette for one theme mode (light or dark).
    // Each field corresponds to one visual element of the application.
    public struct ThemeColorSet
    {
        // Wall
        public AppColor wall_stroke;
        public AppColor wall_fill;
        public AppColor wall_selected;
        public AppColor wall_preview_blocked;

        // Vertex handles
        public AppColor handle_vertex;
        public AppColor handle_vertex_active;
        public AppColor handle_vertex_snap;

        // Bézier handles
        public AppColor bezier_handle_dot;
        public AppColor bezier_tangent_line;

        // Bounding box (transform mode)
        public AppColor bbox_outline;
        public AppColor bbox_handle_fill;
        public AppColor bbox_handle_stroke;
        public AppColor bbox_rotation_line;

        // Dimensions and labels
        public AppColor dimension_line;
        public AppColor label_background;
        public AppColor label_text;

        // Angles
        public AppColor angle_arc;

        // Canvas
        public AppColor canvas_background;
    }

    // Owns the drawing palettes (light and dark) and the user-editable
    // colors.conf file. One instance is created by the application and
    // injected into the renderers; there is no global singleton.
    //
    // File: ~/.config/planly/colors.conf (the folder name is kept for
    // compatibility with existing user files). It is created with the
    // default values on first use.
    public class ColorTheme : Object
    {

        // Palette for the light mode.
        public ThemeColorSet light;

        // Palette for the dark mode.
        public ThemeColorSet dark;

        // Currently active palette.
        public ThemeColorSet active;

        public bool is_dark { get; private set; default = false; }

        public ColorTheme()
        {
            load_defaults();
        }

        // Loads the color file from the user config directory. When the
        // file does not exist it is created with the default values.
        // The caller decides the initial light/dark mode with
        // set_dark_mode() according to the saved color scheme.
        public void load(string? file_path = null)
        {
            string path = file_path ?? build_config_path();

            ensure_directory_exists(Path.get_dirname(path));

            if (!FileUtils.test(path, FileTest.EXISTS)) {
                write_default_file(path);
            }

            load_defaults();
            parse_file(path);
        }

        // Switches the active palette between light and dark.
        public void set_dark_mode(bool value)
        {
            is_dark = value;
            active = value ? dark : light;
        }

        private string build_config_path()
        {
            return Path.build_filename(
                Environment.get_user_config_dir(),
                "planly", "colors.conf"
                );
        }

        private void ensure_directory_exists(string directory_path)
        {
            if (FileUtils.test(directory_path, FileTest.IS_DIR)) {
                return;
            }
            try {
                File.new_for_path(directory_path).make_directory_with_parents(null);
            } catch (Error error) {
                warning("ColorTheme: unable to create directory '%s': %s",
                    directory_path, error.message);
            }
        }

        private void load_defaults()
        {
            // Light mode
            light.wall_stroke = { 0.05, 0.05, 0.05, 1.00 };
            light.wall_fill = { 0.28, 0.58, 0.92, 0.18 };
            light.wall_selected = { 0.80, 0.10, 0.10, 1.00 };
            light.wall_preview_blocked = { 0.85, 0.10, 0.10, 0.85 };
            light.handle_vertex = { 0.05, 0.05, 0.05, 1.00 };
            light.handle_vertex_active = { 0.10, 0.30, 0.90, 1.00 };
            light.handle_vertex_snap = { 0.20, 0.78, 0.20, 0.90 };
            light.bezier_handle_dot = { 0.15, 0.40, 0.90, 1.00 };
            light.bezier_tangent_line = { 0.40, 0.40, 0.40, 0.70 };
            light.bbox_outline = { 0.15, 0.40, 0.90, 0.70 };
            light.bbox_handle_fill = { 1.00, 1.00, 1.00, 1.00 };
            light.bbox_handle_stroke = { 0.15, 0.40, 0.90, 1.00 };
            light.bbox_rotation_line = { 0.15, 0.40, 0.90, 0.50 };
            light.dimension_line = { 0.05, 0.05, 0.05, 0.85 };
            light.label_background = { 1.00, 1.00, 1.00, 0.88 };
            light.label_text = { 0.10, 0.10, 0.10, 1.00 };
            light.angle_arc = { 0.05, 0.05, 0.05, 0.75 };
            light.canvas_background = { 1.00, 1.00, 1.00, 1.00 };

            // Dark mode
            dark.wall_stroke = { 0.87, 0.87, 0.87, 1.00 };
            dark.wall_fill = { 0.28, 0.58, 0.92, 0.18 };
            dark.wall_selected = { 1.00, 0.35, 0.35, 1.00 };
            dark.wall_preview_blocked = { 1.00, 0.30, 0.30, 0.90 };
            dark.handle_vertex = { 0.87, 0.87, 0.87, 1.00 };
            dark.handle_vertex_active = { 0.40, 0.65, 1.00, 1.00 };
            dark.handle_vertex_snap = { 0.20, 0.90, 0.20, 0.90 };
            dark.bezier_handle_dot = { 0.25, 0.55, 1.00, 1.00 };
            dark.bezier_tangent_line = { 0.65, 0.65, 0.65, 0.70 };
            dark.bbox_outline = { 0.25, 0.55, 1.00, 0.70 };
            dark.bbox_handle_fill = { 0.22, 0.22, 0.22, 1.00 };
            dark.bbox_handle_stroke = { 0.25, 0.55, 1.00, 1.00 };
            dark.bbox_rotation_line = { 0.25, 0.55, 1.00, 0.50 };
            dark.dimension_line = { 0.87, 0.87, 0.87, 0.85 };
            dark.label_background = { 0.12, 0.12, 0.12, 0.88 };
            dark.label_text = { 0.90, 0.90, 0.90, 1.00 };
            dark.angle_arc = { 0.87, 0.87, 0.87, 0.75 };
            dark.canvas_background = { 0.13, 0.13, 0.13, 1.00 };

            active = light;
        }

        // Parses the color file line by line. Empty lines and lines
        // starting with # are ignored.
        private void parse_file(string path)
        {
            string content;
            try {
                FileUtils.get_contents(path, out content);
            } catch (FileError error) {
                warning("ColorTheme: error reading '%s': %s", path, error.message);
                return;
            }

            foreach (string raw_line in content.split("\n")) {
                string line = raw_line.strip();
                if (line.length == 0 || line.has_prefix("#")) {
                    continue;
                }

                string[] tokens = split_tokens(line);
                if (tokens.length < 9) {
                    continue;
                }

                string key = tokens[0];
                AppColor light_color = parse_color(tokens, 1);
                AppColor dark_color = parse_color(tokens, 5);

                apply_color_entry(key, light_color, dark_color);
            }
        }

        private string[] split_tokens(string line)
        {
            string[] result = {};
            foreach (string token in line.split_set(" \t", -1)) {
                if (token.length > 0) {
                    result += token;
                }
            }
            return result;
        }

        private AppColor parse_color(string[] tokens, int offset)
        {
            AppColor color = { 0.0, 0.0, 0.0, 1.0 };
            color.red = double.parse(tokens[offset]);
            color.green = double.parse(tokens[offset + 1]);
            color.blue = double.parse(tokens[offset + 2]);
            color.alpha = double.parse(tokens[offset + 3]);
            return color;
        }

        // Assigns a light/dark color pair to the given key.
        private void apply_color_entry(string key, AppColor light_color, AppColor dark_color)
        {
            switch (key) {
            case "wall_stroke": light.wall_stroke = light_color; dark.wall_stroke = dark_color; break;
            case "wall_fill": light.wall_fill = light_color; dark.wall_fill = dark_color; break;
            case "wall_selected": light.wall_selected = light_color; dark.wall_selected = dark_color; break;
            case "wall_preview_blocked": light.wall_preview_blocked = light_color;
                dark.wall_preview_blocked = dark_color; break;
            case "handle_vertex": light.handle_vertex = light_color; dark.handle_vertex = dark_color; break;
            case "handle_vertex_active": light.handle_vertex_active = light_color;
                dark.handle_vertex_active = dark_color; break;
            case "handle_vertex_snap": light.handle_vertex_snap = light_color; dark.handle_vertex_snap = dark_color;
                break;
            case "bezier_handle_dot": light.bezier_handle_dot = light_color; dark.bezier_handle_dot = dark_color; break;
            case "bezier_tangent_line": light.bezier_tangent_line = light_color; dark.bezier_tangent_line = dark_color;
                break;
            case "bbox_outline": light.bbox_outline = light_color; dark.bbox_outline = dark_color; break;
            case "bbox_handle_fill": light.bbox_handle_fill = light_color; dark.bbox_handle_fill = dark_color; break;
            case "bbox_handle_stroke": light.bbox_handle_stroke = light_color; dark.bbox_handle_stroke = dark_color;
                break;
            case "bbox_rotation_line": light.bbox_rotation_line = light_color; dark.bbox_rotation_line = dark_color;
                break;
            case "dimension_line": light.dimension_line = light_color; dark.dimension_line = dark_color; break;
            case "label_background": light.label_background = light_color; dark.label_background = dark_color; break;
            case "label_text": light.label_text = light_color; dark.label_text = dark_color; break;
            case "angle_arc": light.angle_arc = light_color; dark.angle_arc = dark_color; break;
            case "canvas_background": light.canvas_background = light_color; dark.canvas_background = dark_color; break;
            default:
                warning("ColorTheme: unknown key '%s'", key);
                break;
            }
        }

        // Writes the default color file with explanatory comments.
        private void write_default_file(string path)
        {
            string content =
                "# Planly — Color configuration\n"
                + "# Format: key  R_light G_light B_light A_light  R_dark G_dark B_dark A_dark\n"
                + "# Values between 0.0 (minimum) and 1.0 (maximum)\n"
                + "\n"
                + "# ── Wall ──────────────────────────────────────────────────────────────\n"
                + "wall_stroke          0.05 0.05 0.05 1.00   0.87 0.87 0.87 1.00\n"
                + "wall_fill            0.28 0.58 0.92 0.18   0.28 0.58 0.92 0.18\n"
                + "wall_selected        0.80 0.10 0.10 1.00   1.00 0.35 0.35 1.00\n"
                + "wall_preview_blocked 0.85 0.10 0.10 0.85   1.00 0.30 0.30 0.90\n"
                + "\n"
                + "# ── Vertices ──────────────────────────────────────────────────────────\n"
                + "handle_vertex        0.05 0.05 0.05 1.00   0.87 0.87 0.87 1.00\n"
                + "handle_vertex_active 0.10 0.30 0.90 1.00   0.40 0.65 1.00 1.00\n"
                + "handle_vertex_snap   0.20 0.78 0.20 0.90   0.20 0.90 0.20 0.90\n"
                + "\n"
                + "# ── Bézier handles ────────────────────────────────────────────────────\n"
                + "bezier_handle_dot    0.15 0.40 0.90 1.00   0.25 0.55 1.00 1.00\n"
                + "bezier_tangent_line  0.40 0.40 0.40 0.70   0.65 0.65 0.65 0.70\n"
                + "\n"
                + "# ── Bounding box ──────────────────────────────────────────────────────\n"
                + "bbox_outline         0.15 0.40 0.90 0.70   0.25 0.55 1.00 0.70\n"
                + "bbox_handle_fill     1.00 1.00 1.00 1.00   0.22 0.22 0.22 1.00\n"
                + "bbox_handle_stroke   0.15 0.40 0.90 1.00   0.25 0.55 1.00 1.00\n"
                + "bbox_rotation_line   0.15 0.40 0.90 0.50   0.25 0.55 1.00 0.50\n"
                + "\n"
                + "# ── Dimensions ────────────────────────────────────────────────────────\n"
                + "dimension_line       0.05 0.05 0.05 0.85   0.87 0.87 0.87 0.85\n"
                + "label_background     1.00 1.00 1.00 0.88   0.12 0.12 0.12 0.88\n"
                + "label_text           0.10 0.10 0.10 1.00   0.90 0.90 0.90 1.00\n"
                + "\n"
                + "# ── Angles ────────────────────────────────────────────────────────────\n"
                + "angle_arc            0.05 0.05 0.05 0.75   0.87 0.87 0.87 0.75\n"
                + "\n"
                + "# ── Canvas ────────────────────────────────────────────────────────────\n"
                + "canvas_background    1.00 1.00 1.00 1.00   0.13 0.13 0.13 1.00\n";

            try {
                FileUtils.set_contents(path, content);
            } catch (FileError error) {
                warning("ColorTheme: unable to create file '%s': %s", path, error.message);
            }
        }
    }
}
