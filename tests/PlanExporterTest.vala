using Planly.Editor;
using Planly.Domain;

namespace PlanlyTests {

    private EditorController exporter_room_controller ()
    {
        var controller = new EditorController ();
        controller.plan.title = "Casa Ejemplo";

        controller.tool = EditorTool.WALL;
        var corners = new double[] { 0.0, 0.0, 4.0, 0.0, 4.0, 3.0, 0.0, 3.0, 0.0, 0.0 };
        for (int index = 0; index < corners.length - 2; index += 2) {
            controller.start_wall (corners[index], corners[index + 1]);
            controller.update_draft (corners[index + 2], corners[index + 3], false);
            controller.commit_draft ();
            controller.end_wall_chain ();
        }

        controller.tool = EditorTool.FURNITURE;
        controller.auto_fit_furniture = false;
        controller.place_at (2.0, 1.5);
        return controller;
    }

    public void add_exporter_tests ()
    {
        GLib.Test.add_func ("/export/format_from_extension", () => {
            GLib.assert_true (PlanExporter.format_from_extension ("a.pdf")
                == ExportFormat.PDF);
            GLib.assert_true (PlanExporter.format_from_extension ("a.JPG")
                == ExportFormat.JPG);
            GLib.assert_true (PlanExporter.format_from_extension ("a.jpeg")
                == ExportFormat.JPG);
            GLib.assert_true (PlanExporter.format_from_extension ("a")
                == ExportFormat.PDF);
        });

        GLib.Test.add_func ("/export/suggested_name", () => {
            GLib.assert_true (PlanExporter.suggested_name ("") == "plan");
            GLib.assert_true (PlanExporter.suggested_name ("Casa Ejemplo")
                == "casa-ejemplo");
            GLib.assert_true (PlanExporter.suggested_name ("Piso 2º (centro)!")
                == "piso-2º-centro");
            GLib.assert_true (PlanExporter.suggested_name ("!!!") == "plan");
        });

        GLib.Test.add_func ("/export/scale_math", () => {
            // 72 units per meter at 72 units per inch is a 1:39.37 drawing.
            double denominator = PlanExporter.scale_denominator (72.0, 72.0);
            GLib.assert_true (doubles_close (39.3701, denominator, 0.001));
            GLib.assert_true (doubles_close (0.0,
                PlanExporter.scale_denominator (0.0, 72.0)));

            GLib.assert_true (doubles_close (1.0, PlanExporter.nice_length (1.9)));
            GLib.assert_true (doubles_close (2.0, PlanExporter.nice_length (2.5)));
            GLib.assert_true (doubles_close (5.0, PlanExporter.nice_length (9.9)));
            GLib.assert_true (doubles_close (0.5, PlanExporter.nice_length (0.7)));
            GLib.assert_true (doubles_close (0.0, PlanExporter.nice_length (0.0)));
        });

        GLib.Test.add_func ("/export/pdf_writes_a_document", () => {
            var controller = exporter_room_controller ();
            var exporter = new PlanExporter (controller, new ColorTheme ());
            string path = Path.build_filename (Environment.get_tmp_dir (),
                "planly-export-test.pdf");

            string error_message = "";
            GLib.assert_true (exporter.export_pdf (path, out error_message));
            GLib.assert_true (error_message.length == 0);
            GLib.assert_true (FileUtils.test (path, FileTest.EXISTS));

            uint8[] contents;
            GLib.assert_true (FileUtils.get_data (path, out contents));
            GLib.assert_cmpuint (contents.length, GLib.CompareOperator.GT, 3000);
            GLib.assert_cmpuint ((uint8) '%', GLib.CompareOperator.EQ, contents[0]);
            GLib.assert_cmpuint ((uint8) 'P', GLib.CompareOperator.EQ, contents[1]);

            FileUtils.unlink (path);
        });

        GLib.Test.add_func ("/export/jpg_writes_an_image", () => {
            var controller = exporter_room_controller ();
            var exporter = new PlanExporter (controller, new ColorTheme ());
            string path = Path.build_filename (Environment.get_tmp_dir (),
                "planly-export-test.jpg");

            string error_message = "";
            GLib.assert_true (exporter.export_jpg (path, out error_message));
            GLib.assert_true (FileUtils.test (path, FileTest.EXISTS));

            uint8[] contents;
            GLib.assert_true (FileUtils.get_data (path, out contents));
            GLib.assert_cmpuint (contents.length, GLib.CompareOperator.GT, 4000);
            // JPEG start-of-image marker.
            GLib.assert_cmpuint (0xFF, GLib.CompareOperator.EQ, contents[0]);
            GLib.assert_cmpuint (0xD8, GLib.CompareOperator.EQ, contents[1]);

            FileUtils.unlink (path);
        });

        GLib.Test.add_func ("/export/empty_plan_still_exports", () => {
            var controller = new EditorController ();
            var exporter = new PlanExporter (controller, new ColorTheme ());
            string path = Path.build_filename (Environment.get_tmp_dir (),
                "planly-export-empty.pdf");

            string error_message = "";
            GLib.assert_true (exporter.export_to_file (path, out error_message));

            string contents;
            GLib.assert_true (FileUtils.get_contents (path, out contents));
            GLib.assert_true (contents.has_prefix ("%PDF"));

            FileUtils.unlink (path);
        });

        GLib.Test.add_func ("/export/invalid_path_reports_error", () => {
            var controller = exporter_room_controller ();
            var exporter = new PlanExporter (controller, new ColorTheme ());

            string error_message = "";
            GLib.assert_false (exporter.export_jpg (
                "/nonexistent-planly-dir/plan.jpg", out error_message));
            GLib.assert_true (error_message.length > 0);
        });
    }
}
