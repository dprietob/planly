using Planly.Rendering3D;

namespace PlanlyTests {

    public void add_photo_export_tests ()
    {
        GLib.Test.add_func ("/photo/downsample_averages_and_flips", () => {
            // Two source rows, bottom-up: bottom is red, top is blue.
            uint8[] source = {
                255, 0, 0, 255, 255, 0, 0, 255,
                0, 0, 255, 255, 0, 0, 255, 255
            };
            uint8[] result = PhotoExporter.downsample_rgb (source, 2, 2, 1, 2);
            GLib.assert_cmpint (6, GLib.CompareOperator.EQ, result.length);
            // Top target row comes from the top source row (blue).
            GLib.assert_cmpuint (0, GLib.CompareOperator.EQ, result[0]);
            GLib.assert_cmpuint (0, GLib.CompareOperator.EQ, result[1]);
            GLib.assert_cmpuint (255, GLib.CompareOperator.EQ, result[2]);
            // Bottom target row comes from the bottom source row (red).
            GLib.assert_cmpuint (255, GLib.CompareOperator.EQ, result[3]);
            GLib.assert_cmpuint (0, GLib.CompareOperator.EQ, result[4]);
            GLib.assert_cmpuint (0, GLib.CompareOperator.EQ, result[5]);

            uint8[] averaged = PhotoExporter.downsample_rgb (source, 2, 2, 1, 1);
            GLib.assert_cmpuint (127, GLib.CompareOperator.EQ, averaged[0]);
            GLib.assert_cmpuint (0, GLib.CompareOperator.EQ, averaged[1]);
            GLib.assert_cmpuint (127, GLib.CompareOperator.EQ, averaged[2]);

            uint8[] bad = PhotoExporter.downsample_rgb (source, 2, 2, 0, 1);
            GLib.assert_true (bad.length == 0);
        });

        GLib.Test.add_func ("/photo/save_png_and_jpeg", () => {
            int width = 8;
            int height = 6;
            var rgb = new uint8[width * height * 3];
            for (int index = 0; index < width * height; index++) {
                rgb[index * 3] = 200;
                rgb[index * 3 + 1] = 40;
                rgb[index * 3 + 2] = 20;
            }
            string png_path = Path.build_filename (
                Environment.get_tmp_dir (), "planly-photo-test.png");
            string jpg_path = Path.build_filename (
                Environment.get_tmp_dir (), "planly-photo-test.jpg");
            string error = "";
            GLib.assert_true (PhotoExporter.save_rgb (png_path, width, height,
                rgb, out error));
            GLib.assert_true (error.length == 0);
            uint8[] contents;
            GLib.assert_true (FileUtils.get_data (png_path, out contents));
            GLib.assert_cmpuint (0x89, GLib.CompareOperator.EQ, contents[0]);
            GLib.assert_cmpuint ((uint8) 'P', GLib.CompareOperator.EQ,
                contents[1]);

            GLib.assert_true (PhotoExporter.save_rgb (jpg_path, width, height,
                rgb, out error));
            GLib.assert_true (error.length == 0);
            GLib.assert_true (FileUtils.get_data (jpg_path, out contents));
            GLib.assert_cmpuint (0xFF, GLib.CompareOperator.EQ, contents[0]);
            GLib.assert_cmpuint (0xD8, GLib.CompareOperator.EQ, contents[1]);

            GLib.assert_false (PhotoExporter.save_rgb (png_path, width, height,
                new uint8[1], out error));
            GLib.assert_true (error.length > 0);
            GLib.assert_false (PhotoExporter.save_rgb ("", width, height, rgb,
                out error));

            FileUtils.unlink (png_path);
            FileUtils.unlink (jpg_path);
        });

        GLib.Test.add_func ("/photo/format_and_name", () => {
            GLib.assert_true (PhotoExporter.is_jpeg ("view.JPG"));
            GLib.assert_true (PhotoExporter.is_jpeg ("view.jpeg"));
            GLib.assert_false (PhotoExporter.is_jpeg ("view.png"));
            GLib.assert_true (PhotoExporter.suggested_name ("Casa Ejemplo")
                == "casa-ejemplo-render.png");
        });
    }
}
