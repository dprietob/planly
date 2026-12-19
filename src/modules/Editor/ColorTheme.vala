using Planly.Domain;

namespace Planly.Editor {

    // A single RGBA color with values between 0.0 and 1.0, ready for Cairo.
    public struct AppColor
    {
        public double red;
        public double green;
        public double blue;
        public double alpha;

        // Applies this color as the source of the given Cairo context.
        public void apply (Cairo.Context context)
        {
            context.set_source_rgba (red, green, blue, alpha);
        }

        // Returns a copy of this color with a different opacity.
        public AppColor with_alpha (double new_alpha)
        {
            return { red, green, blue, new_alpha };
        }
    }

    // A complete color palette for one theme mode (light or dark).
    public struct ThemeColorSet
    {
        // Canvas and grid
        public AppColor canvas_background;
        public AppColor grid_minor;
        public AppColor grid_major;

        // Rooms
        public AppColor room_fill;
        public AppColor room_text;

        // Walls
        public AppColor wall_fill;
        public AppColor wall_stroke;
        public AppColor wall_hover;
        public AppColor wall_selected;
        public AppColor wall_selected_outline;

        // Vertices and handles
        public AppColor node_fill;
        public AppColor node_stroke;
        public AppColor node_selected;
        public AppColor node_hover;

        // Dimensions and labels
        public AppColor dimension_line;
        public AppColor dimension_text;
        public AppColor label_background;
        public AppColor label_text;

        // Angles
        public AppColor angle_arc;
        public AppColor angle_text;

        // Wall preview while drawing
        public AppColor preview_fill;
        public AppColor preview_stroke;

        // Snapping feedback
        public AppColor snap_marker;
        public AppColor snap_line;

        // North arrow
        public AppColor north_arrow;
        public AppColor north_text;

        // Doors and windows
        public AppColor opening_fill;
        public AppColor opening_stroke;
        public AppColor opening_selected;

        // Columns
        public AppColor column_fill;
        public AppColor column_stroke;
        public AppColor column_hover;
        public AppColor column_selected;

        // Furniture and validation warnings
        public AppColor furniture_fill;
        public AppColor furniture_stroke;
        public AppColor furniture_hover;
        public AppColor furniture_selected;
        public AppColor furniture_warning;
    }

    // Owns the drawing palettes (light and dark) and the optional
    // user-editable colors.conf file. One instance is created by the
    // application and injected into the painter; there is no global
    // singleton.
    //
    // File: ~/.config/planly/colors.conf. It is created with the default
    // values on first use.
    public class ColorTheme : Object
    {

        public ThemeColorSet light;
        public ThemeColorSet dark;
        public ThemeColorSet active;

        public bool is_dark { get; private set; default = false; }

        public ColorTheme ()
        {
            load_defaults ();
        }

        // Loads the color file from the user config directory. When the
        // file does not exist it is created with the default values. The
        // caller decides light/dark with set_dark_mode().
        public void load (string? file_path = null)
        {
            string path = file_path ?? build_config_path ();

            ensure_directory_exists (Path.get_dirname (path));
            if (!FileUtils.test (path, FileTest.EXISTS)) {
                write_default_file (path);
            }

            load_defaults ();
            parse_file (path);
        }

        // Switches the active palette between light and dark.
        public void set_dark_mode (bool value)
        {
            is_dark = value;
            active = value ? dark : light;
        }

        private string build_config_path ()
        {
            return Path.build_filename (Environment.get_user_config_dir (),
                "planly", "colors.conf");
        }

        private void ensure_directory_exists (string directory_path)
        {
            if (FileUtils.test (directory_path, FileTest.IS_DIR)) {
                return;
            }
            try {
                File.new_for_path (directory_path).make_directory_with_parents (null);
            } catch (Error error) {
                warning ("ColorTheme: unable to create directory '%s': %s",
                    directory_path, error.message);
            }
        }

        private void load_defaults ()
        {
            // Light mode
            light.canvas_background = { 0.98, 0.98, 0.97, 1.00 };
            light.grid_minor = { 0.60, 0.60, 0.58, 0.18 };
            light.grid_major = { 0.45, 0.45, 0.43, 0.30 };
            light.room_fill = { 0.35, 0.55, 0.75, 0.10 };
            light.room_text = { 0.25, 0.25, 0.25, 0.85 };
            light.wall_fill = { 0.16, 0.17, 0.19, 1.00 };
            light.wall_stroke = { 0.05, 0.05, 0.06, 1.00 };
            light.wall_hover = { 0.20, 0.45, 0.85, 1.00 };
            light.wall_selected = { 0.16, 0.45, 0.85, 1.00 };
            light.wall_selected_outline = { 0.05, 0.25, 0.60, 1.00 };
            light.node_fill = { 0.20, 0.20, 0.22, 1.00 };
            light.node_stroke = { 1.00, 1.00, 1.00, 1.00 };
            light.node_selected = { 0.10, 0.40, 0.85, 1.00 };
            light.node_hover = { 0.15, 0.55, 0.95, 1.00 };
            light.dimension_line = { 0.35, 0.35, 0.35, 0.75 };
            light.dimension_text = { 0.15, 0.15, 0.15, 1.00 };
            light.label_background = { 1.00, 1.00, 1.00, 0.92 };
            light.label_text = { 0.10, 0.10, 0.10, 1.00 };
            light.angle_arc = { 0.25, 0.45, 0.75, 0.75 };
            light.angle_text = { 0.20, 0.35, 0.60, 1.00 };
            light.preview_fill = { 0.16, 0.45, 0.85, 0.35 };
            light.preview_stroke = { 0.10, 0.35, 0.75, 1.00 };
            light.snap_marker = { 0.10, 0.65, 0.30, 1.00 };
            light.snap_line = { 0.10, 0.65, 0.30, 0.55 };
            light.north_arrow = { 0.55, 0.20, 0.20, 0.85 };
            light.north_text = { 0.35, 0.15, 0.15, 0.95 };

            light.opening_fill = { 1.00, 1.00, 1.00, 1.00 };
            light.opening_stroke = { 0.20, 0.22, 0.26, 1.00 };
            light.opening_selected = { 0.16, 0.45, 0.85, 1.00 };
            light.column_fill = { 0.55, 0.57, 0.62, 1.00 };
            light.column_stroke = { 0.12, 0.13, 0.16, 1.00 };
            light.column_hover = { 0.20, 0.45, 0.85, 1.00 };
            light.column_selected = { 0.16, 0.45, 0.85, 1.00 };
            light.furniture_fill = { 0.72, 0.58, 0.40, 0.35 };
            light.furniture_stroke = { 0.35, 0.25, 0.15, 0.90 };
            light.furniture_hover = { 0.20, 0.45, 0.85, 1.00 };
            light.furniture_selected = { 0.16, 0.45, 0.85, 1.00 };
            light.furniture_warning = { 0.85, 0.15, 0.10, 1.00 };

            // Dark mode
            dark.canvas_background = { 0.10, 0.10, 0.11, 1.00 };
            dark.grid_minor = { 0.72, 0.72, 0.70, 0.12 };
            dark.grid_major = { 0.80, 0.80, 0.78, 0.22 };
            dark.room_fill = { 0.35, 0.58, 0.85, 0.12 };
            dark.room_text = { 0.82, 0.82, 0.80, 0.85 };
            dark.wall_fill = { 0.86, 0.87, 0.89, 1.00 };
            dark.wall_stroke = { 0.95, 0.95, 0.95, 1.00 };
            dark.wall_hover = { 0.35, 0.65, 1.00, 1.00 };
            dark.wall_selected = { 0.30, 0.62, 1.00, 1.00 };
            dark.wall_selected_outline = { 0.70, 0.85, 1.00, 1.00 };
            dark.node_fill = { 0.90, 0.90, 0.90, 1.00 };
            dark.node_stroke = { 0.10, 0.10, 0.11, 1.00 };
            dark.node_selected = { 1.00, 0.55, 0.15, 1.00 };
            dark.node_hover = { 0.50, 0.75, 1.00, 1.00 };
            dark.dimension_line = { 0.75, 0.75, 0.73, 0.70 };
            dark.dimension_text = { 0.88, 0.88, 0.86, 1.00 };
            dark.label_background = { 0.14, 0.14, 0.15, 0.92 };
            dark.label_text = { 0.92, 0.92, 0.90, 1.00 };
            dark.angle_arc = { 0.45, 0.65, 0.95, 0.85 };
            dark.angle_text = { 0.60, 0.75, 1.00, 1.00 };
            dark.preview_fill = { 0.30, 0.62, 1.00, 0.35 };
            dark.preview_stroke = { 0.60, 0.80, 1.00, 1.00 };
            dark.snap_marker = { 0.20, 0.85, 0.45, 1.00 };
            dark.snap_line = { 0.20, 0.85, 0.45, 0.55 };
            dark.north_arrow = { 0.95, 0.45, 0.40, 0.90 };
            dark.north_text = { 0.95, 0.70, 0.65, 0.95 };

            dark.opening_fill = { 0.10, 0.10, 0.11, 1.00 };
            dark.opening_stroke = { 0.90, 0.91, 0.94, 1.00 };
            dark.opening_selected = { 0.30, 0.62, 1.00, 1.00 };
            dark.column_fill = { 0.68, 0.70, 0.75, 1.00 };
            dark.column_stroke = { 0.95, 0.95, 0.97, 1.00 };
            dark.column_hover = { 0.35, 0.65, 1.00, 1.00 };
            dark.column_selected = { 0.30, 0.62, 1.00, 1.00 };
            dark.furniture_fill = { 0.80, 0.65, 0.45, 0.30 };
            dark.furniture_stroke = { 0.95, 0.85, 0.70, 0.90 };
            dark.furniture_hover = { 0.35, 0.65, 1.00, 1.00 };
            dark.furniture_selected = { 0.30, 0.62, 1.00, 1.00 };
            dark.furniture_warning = { 1.00, 0.30, 0.25, 1.00 };

            active = light;
        }

        private void parse_file (string path)
        {
            string content;
            try {
                FileUtils.get_contents (path, out content);
            } catch (FileError error) {
                warning ("ColorTheme: error reading '%s': %s", path, error.message);
                return;
            }

            foreach (string raw_line in content.split ("\n")) {
                string line = raw_line.strip ();
                if (line.length == 0 || line.has_prefix ("#")) {
                    continue;
                }

                string[] tokens = split_tokens (line);
                if (tokens.length < 9) {
                    continue;
                }
                apply_color_entry (tokens[0], parse_color (tokens, 1),
                    parse_color (tokens, 5));
            }
        }

        private string[] split_tokens (string line)
        {
            string[] result = {};
            foreach (string token in line.split_set (" \t", -1)) {
                if (token.length > 0) {
                    result += token;
                }
            }
            return result;
        }

        private AppColor parse_color (string[] tokens, int offset)
        {
            AppColor color = { 0.0, 0.0, 0.0, 1.0 };
            color.red = double.parse (tokens[offset]);
            color.green = double.parse (tokens[offset + 1]);
            color.blue = double.parse (tokens[offset + 2]);
            color.alpha = double.parse (tokens[offset + 3]);
            return color;
        }

        private void apply_color_entry (string key, AppColor light_color, AppColor dark_color)
        {
            switch (key) {
            case "canvas_background":
                light.canvas_background = light_color;
                dark.canvas_background = dark_color;
                break;
            case "grid_minor":
                light.grid_minor = light_color;
                dark.grid_minor = dark_color;
                break;
            case "grid_major":
                light.grid_major = light_color;
                dark.grid_major = dark_color;
                break;
            case "room_fill":
                light.room_fill = light_color;
                dark.room_fill = dark_color;
                break;
            case "room_text":
                light.room_text = light_color;
                dark.room_text = dark_color;
                break;
            case "wall_fill":
                light.wall_fill = light_color;
                dark.wall_fill = dark_color;
                break;
            case "wall_stroke":
                light.wall_stroke = light_color;
                dark.wall_stroke = dark_color;
                break;
            case "wall_hover":
                light.wall_hover = light_color;
                dark.wall_hover = dark_color;
                break;
            case "wall_selected":
                light.wall_selected = light_color;
                dark.wall_selected = dark_color;
                break;
            case "wall_selected_outline":
                light.wall_selected_outline = light_color;
                dark.wall_selected_outline = dark_color;
                break;
            case "node_fill":
                light.node_fill = light_color;
                dark.node_fill = dark_color;
                break;
            case "node_stroke":
                light.node_stroke = light_color;
                dark.node_stroke = dark_color;
                break;
            case "node_selected":
                light.node_selected = light_color;
                dark.node_selected = dark_color;
                break;
            case "node_hover":
                light.node_hover = light_color;
                dark.node_hover = dark_color;
                break;
            case "dimension_line":
                light.dimension_line = light_color;
                dark.dimension_line = dark_color;
                break;
            case "dimension_text":
                light.dimension_text = light_color;
                dark.dimension_text = dark_color;
                break;
            case "label_background":
                light.label_background = light_color;
                dark.label_background = dark_color;
                break;
            case "label_text":
                light.label_text = light_color;
                dark.label_text = dark_color;
                break;
            case "angle_arc":
                light.angle_arc = light_color;
                dark.angle_arc = dark_color;
                break;
            case "angle_text":
                light.angle_text = light_color;
                dark.angle_text = dark_color;
                break;
            case "preview_fill":
                light.preview_fill = light_color;
                dark.preview_fill = dark_color;
                break;
            case "preview_stroke":
                light.preview_stroke = light_color;
                dark.preview_stroke = dark_color;
                break;
            case "snap_marker":
                light.snap_marker = light_color;
                dark.snap_marker = dark_color;
                break;
            case "snap_line":
                light.snap_line = light_color;
                dark.snap_line = dark_color;
                break;
            case "north_arrow":
                light.north_arrow = light_color;
                dark.north_arrow = dark_color;
                break;
            case "north_text":
                light.north_text = light_color;
                dark.north_text = dark_color;
                break;
            case "opening_fill":
                light.opening_fill = light_color;
                dark.opening_fill = dark_color;
                break;
            case "opening_stroke":
                light.opening_stroke = light_color;
                dark.opening_stroke = dark_color;
                break;
            case "opening_selected":
                light.opening_selected = light_color;
                dark.opening_selected = dark_color;
                break;
            case "column_fill":
                light.column_fill = light_color;
                dark.column_fill = dark_color;
                break;
            case "column_stroke":
                light.column_stroke = light_color;
                dark.column_stroke = dark_color;
                break;
            case "column_hover":
                light.column_hover = light_color;
                dark.column_hover = dark_color;
                break;
            case "column_selected":
                light.column_selected = light_color;
                dark.column_selected = dark_color;
                break;
            case "furniture_fill":
                light.furniture_fill = light_color;
                dark.furniture_fill = dark_color;
                break;
            case "furniture_stroke":
                light.furniture_stroke = light_color;
                dark.furniture_stroke = dark_color;
                break;
            case "furniture_hover":
                light.furniture_hover = light_color;
                dark.furniture_hover = dark_color;
                break;
            case "furniture_selected":
                light.furniture_selected = light_color;
                dark.furniture_selected = dark_color;
                break;
            case "furniture_warning":
                light.furniture_warning = light_color;
                dark.furniture_warning = dark_color;
                break;
            default:
                // Obsolete keys from older versions are ignored so an
                // existing colors.conf keeps loading cleanly.
                break;
            }
        }

        private void write_default_file (string path)
        {
            string content =
                "# Planly — Color configuration\n"
                + "# Format: key  R_light G_light B_light A_light  R_dark G_dark B_dark A_dark\n"
                + "# Values between 0.0 (minimum) and 1.0 (maximum)\n"
                + "\n"
                + "# ── Canvas and grid ───────────────────────────────────────────────────\n"
                + "canvas_background    0.98 0.98 0.97 1.00   0.10 0.10 0.11 1.00\n"
                + "grid_minor           0.60 0.60 0.58 0.18   0.72 0.72 0.70 0.12\n"
                + "grid_major           0.45 0.45 0.43 0.30   0.80 0.80 0.78 0.22\n"
                + "\n"
                + "# ── Rooms ─────────────────────────────────────────────────────────────\n"
                + "room_fill            0.35 0.55 0.75 0.10   0.35 0.58 0.85 0.12\n"
                + "room_text            0.25 0.25 0.25 0.85   0.82 0.82 0.80 0.85\n"
                + "\n"
                + "# ── Walls ─────────────────────────────────────────────────────────────\n"
                + "wall_fill            0.16 0.17 0.19 1.00   0.86 0.87 0.89 1.00\n"
                + "wall_stroke          0.05 0.05 0.06 1.00   0.95 0.95 0.95 1.00\n"
                + "wall_hover           0.20 0.45 0.85 1.00   0.35 0.65 1.00 1.00\n"
                + "wall_selected        0.16 0.45 0.85 1.00   0.30 0.62 1.00 1.00\n"
                + "wall_selected_outline 0.05 0.25 0.60 1.00  0.70 0.85 1.00 1.00\n"
                + "\n"
                + "# ── Vertices ──────────────────────────────────────────────────────────\n"
                + "node_fill            0.20 0.20 0.22 1.00   0.90 0.90 0.90 1.00\n"
                + "node_stroke          1.00 1.00 1.00 1.00   0.10 0.10 0.11 1.00\n"
                + "node_selected        0.10 0.40 0.85 1.00   1.00 0.55 0.15 1.00\n"
                + "node_hover           0.15 0.55 0.95 1.00   0.50 0.75 1.00 1.00\n"
                + "\n"
                + "# ── Dimensions and labels ─────────────────────────────────────────────\n"
                + "dimension_line       0.35 0.35 0.35 0.75   0.75 0.75 0.73 0.70\n"
                + "dimension_text       0.15 0.15 0.15 1.00   0.88 0.88 0.86 1.00\n"
                + "label_background     1.00 1.00 1.00 0.92   0.14 0.14 0.15 0.92\n"
                + "label_text           0.10 0.10 0.10 1.00   0.92 0.92 0.90 1.00\n"
                + "\n"
                + "# ── Angles ────────────────────────────────────────────────────────────\n"
                + "angle_arc            0.25 0.45 0.75 0.75   0.45 0.65 0.95 0.85\n"
                + "angle_text           0.20 0.35 0.60 1.00   0.60 0.75 1.00 1.00\n"
                + "\n"
                + "# ── Drawing preview ───────────────────────────────────────────────────\n"
                + "preview_fill         0.16 0.45 0.85 0.35   0.30 0.62 1.00 0.35\n"
                + "preview_stroke       0.10 0.35 0.75 1.00   0.60 0.80 1.00 1.00\n"
                + "\n"
                + "# ── Snapping ──────────────────────────────────────────────────────────\n"
                + "snap_marker          0.10 0.65 0.30 1.00   0.20 0.85 0.45 1.00\n"
                + "snap_line            0.10 0.65 0.30 0.55   0.20 0.85 0.45 0.55\n"
                + "\n"
                + "# ── North arrow ───────────────────────────────────────────────────────\n"
                + "north_arrow          0.55 0.20 0.20 0.85   0.95 0.45 0.40 0.90\n"
                + "north_text           0.35 0.15 0.15 0.95   0.95 0.70 0.65 0.95\n"
                + "\n"
                + "# ── Doors and windows ─────────────────────────────────────────────────\n"
                + "opening_fill         1.00 1.00 1.00 1.00   0.10 0.10 0.11 1.00\n"
                + "opening_stroke       0.20 0.22 0.26 1.00   0.90 0.91 0.94 1.00\n"
                + "opening_selected     0.16 0.45 0.85 1.00   0.30 0.62 1.00 1.00\n"
                + "\n"
                + "# ── Columns ───────────────────────────────────────────────────────────\n"
                + "column_fill          0.55 0.57 0.62 1.00   0.68 0.70 0.75 1.00\n"
                + "column_stroke        0.12 0.13 0.16 1.00   0.95 0.95 0.97 1.00\n"
                + "column_hover         0.20 0.45 0.85 1.00   0.35 0.65 1.00 1.00\n"
                + "column_selected      0.16 0.45 0.85 1.00   0.30 0.62 1.00 1.00\n"
                + "\n"
                + "# ── Furniture and warnings ────────────────────────────────────────────\n"
                + "furniture_fill       0.72 0.58 0.40 0.35   0.80 0.65 0.45 0.30\n"
                + "furniture_stroke     0.35 0.25 0.15 0.90   0.95 0.85 0.70 0.90\n"
                + "furniture_hover      0.20 0.45 0.85 1.00   0.35 0.65 1.00 1.00\n"
                + "furniture_selected   0.16 0.45 0.85 1.00   0.30 0.62 1.00 1.00\n"
                + "furniture_warning    0.85 0.15 0.10 1.00   1.00 0.30 0.25 1.00\n";

            try {
                FileUtils.set_contents (path, content);
            } catch (FileError error) {
                warning ("ColorTheme: unable to create file '%s': %s",
                    path, error.message);
            }
        }
    }
}
