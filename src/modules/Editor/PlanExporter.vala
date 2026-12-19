using Planly.Domain;

namespace Planly.Editor {

    // Output formats supported by the 2D plan exporter.
    public enum ExportFormat
    {
        PDF = 0,
        JPG = 1
    }

    // Renders the plan onto a printable A4 page: the drawing fitted into the
    // content area plus a title block with the project title, date, scale,
    // a graphical scale bar and the north arrow, as requested for exported
    // plans. PDF output is vectorial; JPG is rendered at 300 dpi and
    // encoded through GdkPixbuf. Printing always uses the light palette so
    // the result is readable on paper regardless of the app theme.
    public class PlanExporter : Object
    {

        // A4 portrait in PDF points (1/72 inch).
        public const double PAGE_WIDTH = 595.0;
        public const double PAGE_HEIGHT = 842.0;

        // JPG raster size: A4 at 300 dpi.
        public const int JPG_WIDTH = 2480;
        public const int JPG_HEIGHT = 3508;

        private const double MARGIN_POINTS = 36.0;
        private const double TITLE_BLOCK_POINTS = 76.0;
        private const double METERS_PER_INCH = 0.0254;

        private EditorController controller;
        private ColorTheme theme;

        public PlanExporter (EditorController controller, ColorTheme theme)
        {
            this.controller = controller;
            this.theme = theme;
        }

        // Format implied by a file name extension; PDF is the default.
        public static ExportFormat format_from_extension (string path)
        {
            string lowered = path.down ();
            if (lowered.has_suffix (".jpg") || lowered.has_suffix (".jpeg")) {
                return ExportFormat.JPG;
            }
            return ExportFormat.PDF;
        }

        // Suggested base name for the save dialog: the project title
        // sanitized for a file name, or "plan" when there is none.
        public static string suggested_name (string title)
        {
            string trimmed = title.strip ();
            if (trimmed.length == 0) {
                trimmed = "plan";
            }
            string name = trimmed.down ().replace (" ", "-");
            var builder = new StringBuilder ();
            for (int index = 0; index < name.length; index++) {
                unichar character = name.get_char (index);
                if (character.isalnum () || character == '-' || character == '_') {
                    builder.append_unichar (character);
                }
            }
            string result = builder.str;
            return result.length > 0 ? result : "plan";
        }

        // Scale denominator ("1 : N") for a drawing at the given resolution:
        // one paper inch represents N inches of real plan.
        public static double scale_denominator (double units_per_meter,
            double units_per_inch)
        {
            if (units_per_meter <= 0.0 || units_per_inch <= 0.0) {
                return 0.0;
            }
            return units_per_inch / (units_per_meter * METERS_PER_INCH);
        }

        // Largest "nice" length (1, 2 or 5 times a power of ten) that is not
        // longer than the requested meters; used for the scale bar.
        public static double nice_length (double meters)
        {
            if (meters <= 0.0) {
                return 0.0;
            }
            double magnitude = Math.pow (10.0, Math.floor (Math.log10 (meters)));
            double normalized = meters / magnitude;
            double step;
            if (normalized >= 5.0) {
                step = 5.0;
            } else if (normalized >= 2.0) {
                step = 2.0;
            } else {
                step = 1.0;
            }
            return step * magnitude;
        }

        public bool export_to_file (string path, out string error_message)
        {
            if (format_from_extension (path) == ExportFormat.JPG) {
                return export_jpg (path, out error_message);
            }
            return export_pdf (path, out error_message);
        }

        public bool export_pdf (string path, out string error_message)
        {
            error_message = "";
            var surface = new Cairo.PdfSurface (path, PAGE_WIDTH, PAGE_HEIGHT);
            surface.set_metadata (Cairo.PdfMetadata.TITLE, document_title ());
            surface.set_metadata (Cairo.PdfMetadata.CREATOR, "Planly");

            var context = new Cairo.Context (surface);
            render_page (context, PAGE_WIDTH, PAGE_HEIGHT, 72.0);
            surface.flush ();
            surface.finish ();

            if (surface.status () != Cairo.Status.SUCCESS) {
                error_message = _("Could not write the PDF file.");
                return false;
            }
            return true;
        }

        public bool export_jpg (string path, out string error_message)
        {
            error_message = "";
            var surface = new Cairo.ImageSurface (Cairo.Format.ARGB32,
                JPG_WIDTH, JPG_HEIGHT);
            var context = new Cairo.Context (surface);
            render_page (context, JPG_WIDTH, JPG_HEIGHT, 300.0);
            surface.flush ();

            string temporary_path = Path.build_filename (
                Environment.get_tmp_dir (), "planly-export.png");
            if (surface.write_to_png (temporary_path) != Cairo.Status.SUCCESS) {
                error_message = _("Could not render the plan image.");
                return false;
            }

            bool saved = false;
            try {
                var pixbuf = new Gdk.Pixbuf.from_file (temporary_path);
                saved = pixbuf.save (path, "jpeg", "quality", "92", null);
            } catch (GLib.Error error) {
                error_message = _("Could not write the JPG file: %s").printf (
                    error.message);
            }
            FileUtils.unlink (temporary_path);

            if (!saved && error_message.length == 0) {
                error_message = _("Could not write the JPG file.");
            }
            return saved;
        }

        // Draws the whole page: plan content clipped to its area, a border
        // and the title block below it.
        private void render_page (Cairo.Context cr, double width, double height,
            double units_per_inch)
        {
            double unit = units_per_inch / 72.0;
            double margin = MARGIN_POINTS * unit;
            double title_height = TITLE_BLOCK_POINTS * unit;
            double gap = 14.0 * unit;

            double content_width = width - 2.0 * margin;
            double content_height = height - 2.0 * margin - title_height - gap;

            var palette = theme.light;
            palette.canvas_background.apply (cr);
            cr.paint ();

            var camera = fitted_camera (content_width, content_height);

            cr.save ();
            cr.translate (margin, margin);
            cr.rectangle (0.0, 0.0, content_width, content_height);
            cr.clip ();
            var painter = new PlanPainter (theme);
            painter.paint_render (cr, (int) content_width, (int) content_height,
                controller, null, camera, palette, false);
            cr.restore ();

            // Border around the drawing area.
            palette.wall_stroke.apply (cr);
            cr.set_line_width (1.2 * unit);
            cr.rectangle (margin, margin, content_width, content_height);
            cr.stroke ();

            draw_title_block (cr, margin, height - margin - title_height,
                content_width, title_height, unit, camera.pixels_per_meter,
                units_per_inch);
        }

        // Camera fitting the padded plan bounds into the content rectangle.
        private PlanCamera fitted_camera (double content_width,
            double content_height)
        {
            double minimum_x;
            double minimum_y;
            double maximum_x;
            double maximum_y;
            controller.plan.bounds (out minimum_x, out minimum_y,
                out maximum_x, out maximum_y);

            double extent = Math.fmax (maximum_x - minimum_x,
                maximum_y - minimum_y);
            double padding = Math.fmax (0.3, extent * 0.05);
            minimum_x -= padding;
            minimum_y -= padding;
            maximum_x += padding;
            maximum_y += padding;

            var camera = new PlanCamera ();
            camera.set_plan_scale (FloorPlan.DEFAULT_PIXELS_PER_METER);
            camera.fit (minimum_x, minimum_y, maximum_x, maximum_y,
                (int) content_width, (int) content_height, 0.0);
            return camera;
        }

        private void draw_title_block (Cairo.Context cr, double x, double y,
            double width, double height, double unit, double units_per_meter,
            double units_per_inch)
        {
            var palette = theme.light;
            double padding = 12.0 * unit;

            palette.wall_stroke.apply (cr);
            cr.set_line_width (1.2 * unit);
            cr.rectangle (x, y, width, height);
            cr.stroke ();

            // Title and metadata on the left.
            double text_x = x + padding;
            cr.select_font_face ("Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.BOLD);
            cr.set_font_size (15.0 * unit);
            palette.label_text.apply (cr);
            cr.move_to (text_x, y + 24.0 * unit);
            cr.show_text (document_title ());

            cr.select_font_face ("Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.NORMAL);
            cr.set_font_size (10.5 * unit);
            double denominator = scale_denominator (units_per_meter,
                units_per_inch);
            string metadata = "%s · %s 1:%d".printf (
                new GLib.DateTime.now_local ().format ("%Y-%m-%d"),
                _("Scale"),
                (int) Math.round (denominator));
            cr.move_to (text_x, y + 44.0 * unit);
            cr.show_text (metadata);

            cr.set_font_size (9.5 * unit);
            cr.move_to (text_x, y + 62.0 * unit);
            palette.room_text.apply (cr);
            cr.show_text (controller.plan_summary ());

            // Scale bar in the middle.
            double bar_meters = nice_length (150.0 * unit / units_per_meter);
            double bar_width = bar_meters * units_per_meter;
            double bar_x = x + width * 0.42;
            double bar_y = y + 40.0 * unit;
            draw_scale_bar (cr, bar_x, bar_y, bar_width, bar_meters, unit);

            // North arrow on the right.
            draw_north_arrow (cr, x + width - 34.0 * unit, y + height / 2.0,
                20.0 * unit, unit);
        }

        private void draw_scale_bar (Cairo.Context cr, double x, double y,
            double width, double meters, double unit)
        {
            var palette = theme.light;
            double bar_height = 6.0 * unit;
            double half_width = width / 2.0;

            palette.wall_stroke.apply (cr);
            cr.rectangle (x, y, half_width, bar_height);
            cr.fill ();
            cr.rectangle (x + half_width, y, half_width, bar_height);
            palette.canvas_background.apply (cr);
            cr.fill ();

            palette.wall_stroke.apply (cr);
            cr.set_line_width (1.0 * unit);
            cr.rectangle (x, y, width, bar_height);
            cr.stroke ();
            cr.move_to (x + half_width, y);
            cr.line_to (x + half_width, y + bar_height);
            cr.stroke ();

            cr.select_font_face ("Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.NORMAL);
            cr.set_font_size (9.0 * unit);
            draw_centered (cr, controller.units.format_length (0.0),
                x, y + 20.0 * unit);
            draw_centered (cr, controller.units.format_length (meters / 2.0),
                x + half_width, y + 20.0 * unit);
            draw_centered (cr, controller.units.format_length (meters),
                x + width, y + 20.0 * unit);
        }

        private void draw_north_arrow (Cairo.Context cr, double center_x,
            double center_y, double radius, double unit)
        {
            var palette = theme.light;
            double bearing = controller.plan.orientation_degrees * Math.PI / 180.0;
            double direction_x = -Math.sin (bearing);
            double direction_y = -Math.cos (bearing);

            double tip_x = center_x + direction_x * radius;
            double tip_y = center_y + direction_y * radius;

            palette.north_arrow.apply (cr);
            cr.set_line_width (2.0 * unit);
            cr.move_to (center_x - direction_x * radius * 0.4,
                center_y - direction_y * radius * 0.4);
            cr.line_to (tip_x, tip_y);
            cr.stroke ();

            double perpendicular_x = -direction_y;
            double perpendicular_y = direction_x;
            double head = radius * 0.42;
            double spread = radius * 0.26;
            cr.move_to (tip_x, tip_y);
            cr.line_to (tip_x - direction_x * head + perpendicular_x * spread,
                tip_y - direction_y * head + perpendicular_y * spread);
            cr.line_to (tip_x - direction_x * head - perpendicular_x * spread,
                tip_y - direction_y * head - perpendicular_y * spread);
            cr.close_path ();
            cr.fill ();

            cr.select_font_face ("Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.BOLD);
            cr.set_font_size (11.0 * unit);
            draw_centered (cr, "N",
                center_x - direction_x * radius * 0.85,
                center_y - direction_y * radius * 0.85 + 4.0 * unit);
        }

        private void draw_centered (Cairo.Context cr, string text,
            double center_x, double center_y)
        {
            Cairo.TextExtents extents;
            cr.text_extents (text, out extents);
            palette_label_text (cr);
            cr.move_to (center_x - extents.width / 2.0 - extents.x_bearing,
                center_y - extents.height / 2.0 - extents.y_bearing);
            cr.show_text (text);
        }

        private void palette_label_text (Cairo.Context cr)
        {
            theme.light.label_text.apply (cr);
        }

        private string document_title ()
        {
            string title = controller.plan.title.strip ();
            return title.length > 0 ? title : _("Untitled plan");
        }
    }
}
