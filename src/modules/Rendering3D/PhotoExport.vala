namespace Planly.Rendering3D {

    // Encodes offscreen high-quality renders. The GL readback is RGBA
    // bottom-up and supersampled; this class box-filters it down to a
    // top-down RGB image and writes it as PNG or JPEG via GdkPixbuf.
    public class PhotoExporter : Object
    {

        public const int DEFAULT_WIDTH = 1920;
        public const int DEFAULT_HEIGHT = 1080;
        public const int SUPERSAMPLE = 2;

        public static bool is_jpeg (string path)
        {
            string lowered = path.down ();
            return lowered.has_suffix (".jpg") || lowered.has_suffix (".jpeg");
        }

        public static string suggested_name (string title)
        {
            return Planly.Editor.PlanExporter.suggested_name (title)
                + "-render.png";
        }

        // Converts an RGBA bottom-up readback of any size into an RGB
        // top-down image of the requested size by averaging every source
        // block that maps to one destination pixel. Averaging the 2x2 (or
        // larger) supersampled frame is what smooths edges in the exported
        // photo.
        public static uint8[] downsample_rgb (uint8[] rgba_bottom_up,
            int source_width, int source_height, int target_width,
            int target_height)
        {
            if (source_width <= 0 || source_height <= 0
                || target_width <= 0 || target_height <= 0
                || rgba_bottom_up.length < source_width * source_height * 4) {
                return {};
            }
            var rgb = new uint8[target_width * target_height * 3];
            for (int target_y = 0; target_y < target_height; target_y++) {
                // Source rows are bottom-up, target rows are top-down.
                int source_y_begin = source_height
                    - (target_y + 1) * source_height / target_height;
                int source_y_end = source_height
                    - target_y * source_height / target_height;
                if (source_y_end <= source_y_begin) {
                    source_y_end = source_y_begin + 1;
                }
                for (int target_x = 0; target_x < target_width; target_x++) {
                    int source_x_begin = target_x * source_width
                        / target_width;
                    int source_x_end = (target_x + 1) * source_width
                        / target_width;
                    if (source_x_end <= source_x_begin) {
                        source_x_end = source_x_begin + 1;
                    }
                    int red = 0;
                    int green = 0;
                    int blue = 0;
                    int count = 0;
                    for (int source_y = source_y_begin;
                        source_y < source_y_end; source_y++) {
                        for (int source_x = source_x_begin;
                            source_x < source_x_end; source_x++) {
                            int offset = (source_y * source_width + source_x) * 4;
                            red += rgba_bottom_up[offset];
                            green += rgba_bottom_up[offset + 1];
                            blue += rgba_bottom_up[offset + 2];
                            count++;
                        }
                    }
                    int output = (target_y * target_width + target_x) * 3;
                    rgb[output] = (uint8) (red / count);
                    rgb[output + 1] = (uint8) (green / count);
                    rgb[output + 2] = (uint8) (blue / count);
                }
            }
            return rgb;
        }

        public static bool save_rgb (string path, int width, int height,
            uint8[] rgb, out string error)
        {
            error = "";
            if (path.length == 0) {
                error = _("No file name was given.");
                return false;
            }
            if (width <= 0 || height <= 0 || rgb.length != width * height * 3) {
                error = _("The rendered image is incomplete.");
                return false;
            }
            // Cairo RGB24 is stored as B,G,R,x on the platforms Planly
            // targets; write PNG directly and go through GdkPixbuf only for
            // JPEG encoding.
            var bgrx = new uint8[width * height * 4];
            for (int pixel = 0; pixel < width * height; pixel++) {
                bgrx[pixel * 4] = rgb[pixel * 3 + 2];
                bgrx[pixel * 4 + 1] = rgb[pixel * 3 + 1];
                bgrx[pixel * 4 + 2] = rgb[pixel * 3];
                bgrx[pixel * 4 + 3] = 255;
            }
            var surface = new Cairo.ImageSurface.for_data (bgrx,
                Cairo.Format.RGB24, width, height, width * 4);
            if (!is_jpeg (path)) {
                if (surface.write_to_png (path) != Cairo.Status.SUCCESS) {
                    error = _("Could not write the rendered image.");
                    return false;
                }
                return true;
            }

            string temporary_path = Path.build_filename (
                Environment.get_tmp_dir (), "planly-render.png");
            if (surface.write_to_png (temporary_path) != Cairo.Status.SUCCESS) {
                error = _("Could not render the image.");
                return false;
            }
            bool saved = false;
            try {
                var pixbuf = new Gdk.Pixbuf.from_file (temporary_path);
                saved = pixbuf.save (path, "jpeg", "quality", "94", null);
            } catch (GLib.Error save_error) {
                error = _("Could not write the rendered image: %s").printf (
                    save_error.message);
            }
            FileUtils.unlink (temporary_path);
            if (!saved && error.length == 0) {
                error = _("Could not write the rendered image.");
            }
            return saved;
        }
    }
}
