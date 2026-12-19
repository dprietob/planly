using Planly.Domain;
using Planly.Editor;
using Planly.Project;

namespace PlanlyTests {

    private FloorPlan project_rich_plan ()
    {
        var plan = new FloorPlan ();
        plan.title = "Casa Ejemplo";
        plan.pixels_per_meter = 150.0;
        plan.orientation_degrees = 90.0;
        plan.default_thickness = 0.2;
        plan.default_height = 2.8;
        plan.floor_price_per_square_meter = 22.5;
        plan.wall_price_per_square_meter = 9.75;

        var graph = plan.walls;
        var n0 = graph.add_node (0.0, 0.0);
        var n1 = graph.add_node (4.0, 0.0);
        var n2 = graph.add_node (4.0, 3.0);
        var n3 = graph.add_node (0.0, 3.0);
        string? error = null;
        var bottom = graph.add_wall (n0, n1, 0.2, 2.8, out error);
        GLib.assert_true (error == null);
        var right = graph.add_wall (n1, n2, 0.2, 2.8, out error);
        GLib.assert_true (error == null);
        var top = graph.add_wall (n2, n3, 0.2, 2.8, out error);
        GLib.assert_true (error == null);
        var left = graph.add_wall (n3, n0, 0.2, 2.8, out error);
        GLib.assert_true (error == null);
        GLib.assert_cmpint (1, GLib.CompareOperator.EQ, bottom.length);
        GLib.assert_cmpint (1, GLib.CompareOperator.EQ, right.length);
        GLib.assert_cmpint (1, GLib.CompareOperator.EQ, top.length);
        GLib.assert_cmpint (1, GLib.CompareOperator.EQ, left.length);

        var door = graph.add_opening (bottom[0], OpeningKind.DOOR, 2.0, 0.9,
            2.1, 0.0, out error);
        GLib.assert_true (door != null);
        var window = graph.add_opening (right[0], OpeningKind.WINDOW, 1.5, 1.2,
            1.2, 0.9, out error);
        GLib.assert_true (window != null);

        plan.add_column (1.0, 1.0, 0.3, 0.4, 2.5);

        var rectangle = plan.add_furniture_with_dimensions (
            FurnitureKind.RECTANGLE, 2.0, 1.5, 1.2, 0.6);
        plan.rotate_furniture (rectangle, 45.0);
        plan.set_furniture_price (rectangle, 120.5);
        var polygon = plan.add_furniture_with_dimensions (
            FurnitureKind.POLYGON, 3.0, 2.0, 1.4, 0.8);
        plan.rotate_furniture (polygon, 270.0);
        plan.set_furniture_price (polygon, 0.0);
        var painting = plan.add_furniture_with_dimensions (
            FurnitureKind.PAINTING, 2.0, 0.1, 0.8, 0.04);
        plan.set_furniture_price (painting, 55.0);
        var shelf = plan.add_furniture_with_dimensions (
            FurnitureKind.SHELF, 1.0, 0.2, 0.9, 0.25);
        plan.set_furniture_price (shelf, 75.25);
        return plan;
    }

    private void project_assert_plans_equal (FloorPlan expected, FloorPlan actual)
    {
        var expected_state = expected.capture_state ();
        var actual_state = actual.capture_state ();
        GLib.assert_true (expected_state.equals (actual_state));
        GLib.assert_cmpuint (expected_state.next_node_id,
            GLib.CompareOperator.EQ, actual_state.next_node_id);
        GLib.assert_cmpuint (expected_state.next_wall_id,
            GLib.CompareOperator.EQ, actual_state.next_wall_id);
        GLib.assert_cmpuint (expected_state.next_opening_id,
            GLib.CompareOperator.EQ, actual_state.next_opening_id);
        GLib.assert_cmpuint (expected_state.next_column_id,
            GLib.CompareOperator.EQ, actual_state.next_column_id);
        GLib.assert_cmpuint (expected_state.next_furniture_id,
            GLib.CompareOperator.EQ, actual_state.next_furniture_id);
        GLib.assert_true (expected.title == actual.title);
        GLib.assert_true (doubles_close (expected.pixels_per_meter,
            actual.pixels_per_meter));
        GLib.assert_true (doubles_close (expected.orientation_degrees,
            actual.orientation_degrees));
        GLib.assert_true (doubles_close (expected.default_thickness,
            actual.default_thickness));
        GLib.assert_true (doubles_close (expected.default_height,
            actual.default_height));
        GLib.assert_true (doubles_close (expected.floor_price_per_square_meter,
            actual.floor_price_per_square_meter));
        GLib.assert_true (doubles_close (expected.wall_price_per_square_meter,
            actual.wall_price_per_square_meter));
    }

    private ProjectAsset? project_asset_by_hash (ProjectAsset[] assets,
        string hash)
    {
        foreach (var asset in assets) {
            if (asset.hash == hash) {
                return asset;
            }
        }
        return null;
    }

    private string project_empty_state_json ()
    {
        return "{\"nodes\":[],\"walls\":[],\"openings\":[],\"columns\":[],\"furniture\":[]}";
    }

    private string project_manifest_with (string state_json,
        string assets_json = "[]")
    {
        return "{\"format\":\"planly\",\"format_version\":1,"
            + "\"app_version\":\"test\","
            + "\"plan\":{\"title\":\"\",\"pixels_per_meter\":100.0,"
            + "\"orientation_degrees\":0.0,\"default_thickness\":0.12,"
            + "\"default_height\":2.5,"
            + "\"floor_price_per_square_meter\":0.0,"
            + "\"wall_price_per_square_meter\":0.0},"
            + "\"state\":" + state_json
            + ",\"assets\":" + assets_json + "}";
    }

    private string project_state_json (string nodes, string walls,
        string openings, string columns, string furniture, string extra = "")
    {
        return "{\"nodes\":" + nodes + ",\"walls\":" + walls
            + ",\"openings\":" + openings + ",\"columns\":" + columns
            + ",\"furniture\":" + furniture + extra + "}";
    }

    private string project_base_nodes_json ()
    {
        return "[{\"id\":1,\"x\":0.0,\"y\":0.0},"
            + "{\"id\":2,\"x\":4.0,\"y\":0.0}]";
    }

    private string project_base_walls_json ()
    {
        return "[{\"id\":10,\"start\":1,\"end\":2,"
            + "\"thickness\":0.2,\"height\":2.5}]";
    }

    private string project_base_openings_json ()
    {
        return "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
            + "\"offset\":2.0,\"width\":0.9,\"height\":2.1,\"sill\":0.0}]";
    }

    private string project_base_columns_json ()
    {
        return "[{\"id\":30,\"x\":1.0,\"y\":1.0,\"width\":0.3,"
            + "\"depth\":0.3,\"height\":2.5}]";
    }

    private string project_base_furniture_json ()
    {
        return "[{\"id\":40,\"kind\":\"rectangle\",\"x\":1.0,\"y\":1.0,"
            + "\"width\":1.2,\"depth\":0.6,\"rotation\":0.0,"
            + "\"price\":99.5}]";
    }

    private string project_base_state_json ()
    {
        return project_state_json (project_base_nodes_json (),
            project_base_walls_json (), project_base_openings_json (),
            project_base_columns_json (), project_base_furniture_json ());
    }

    private void project_assert_manifest_rejected (string manifest)
    {
        FloorPlan? plan = null;
        ProjectAssetRef[] refs = {};
        string error = "";
        bool loaded = ProjectSerializer.deserialize (manifest, out plan,
            out refs, out error);
        GLib.assert_false (loaded);
        GLib.assert_true (plan == null);
        GLib.assert_cmpint (0, GLib.CompareOperator.EQ, refs.length);
        GLib.assert_true (error.length > 0);
    }

    private void project_assert_manifest_accepted (string manifest)
    {
        FloorPlan? plan = null;
        ProjectAssetRef[] refs = {};
        string error = "";
        bool loaded = ProjectSerializer.deserialize (manifest, out plan,
            out refs, out error);
        GLib.assert_true (loaded);
        GLib.assert_true (plan != null);
        GLib.assert_true (error.length == 0);
    }

    private bool project_write_file (string path, uint8[] data, out string error)
    {
        error = "";
        try {
            if (!FileUtils.set_data (path, data)) {
                error = "could not write " + path;
                return false;
            }
        } catch (GLib.Error write_error) {
            error = write_error.message;
            return false;
        }
        return true;
    }

    private bool project_write_manifest_zip (string path, string manifest,
        out string error)
    {
        var writer = ZipArchive.create_writer ();
        if (!writer.add_file (ProjectStore.MANIFEST_ENTRY,
            project_string_bytes (manifest), true, out error)) {
            return false;
        }
        uint8[]? bytes = writer.to_bytes (out error);
        if (bytes == null) {
            return false;
        }
        return project_write_file (path, bytes, out error);
    }

    private bool project_write_project_zip (string path, string manifest,
        ProjectAsset[] assets, out string error)
    {
        var writer = ZipArchive.create_writer ();
        if (!writer.add_file (ProjectStore.MANIFEST_ENTRY,
            project_string_bytes (manifest), true, out error)) {
            return false;
        }
        foreach (var asset in assets) {
            if (!writer.add_file (ProjectStore.asset_entry_name (asset.hash),
                asset.data, true, out error)) {
                return false;
            }
        }
        uint8[]? bytes = writer.to_bytes (out error);
        if (bytes == null) {
            return false;
        }
        return project_write_file (path, bytes, out error);
    }

    private string project_archive_manifest (string path)
    {
        string error = "";
        var archive = ZipArchive.load (path, out error);
        GLib.assert_true (archive != null);
        if (archive == null) {
            return "";
        }
        uint8[] data = {};
        GLib.assert_true (archive.read (ProjectStore.MANIFEST_ENTRY,
            out data, out error));
        GLib.assert_true (ProjectSerializer.is_valid_utf8 (data));
        return ProjectSerializer.bytes_to_string (data);
    }

    public void add_project_store_tests ()
    {
        GLib.Test.add_func ("/project/asset_hash_and_validation", () => {
            GLib.assert_true (ProjectAsset.sha256_hex (new uint8[0])
                == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
            GLib.assert_true (ProjectAsset.sha256_hex (
                project_string_bytes ("hello"))
                == "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824");

            GLib.assert_true (ProjectAsset.is_valid_hash (
                "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"));
            GLib.assert_false (ProjectAsset.is_valid_hash ("abc"));
            GLib.assert_false (ProjectAsset.is_valid_hash (
                "2CF24DBA5FB0A30E26E83B2AC5B9E29E1B161E5C1FA7425E73043362938B9824"));
            GLib.assert_false (ProjectAsset.is_valid_hash (
                "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b982g"));

            uint8[] data = project_string_bytes ("model data");
            var asset = new ProjectAsset ("", data);
            GLib.assert_true (asset.file_name == "asset");
            GLib.assert_true (asset.hash == ProjectAsset.sha256_hex (data));
            GLib.assert_true (asset.size == (uint64) data.length);
        });

        GLib.Test.add_func ("/project/store_default_library_path", () => {
            var store = new ProjectStore ();
            string expected = Path.build_filename (
                Environment.get_user_data_dir (),
                ProjectStore.APPLICATION_ID, "library");
            GLib.assert_true (store.library_directory == expected);
            GLib.assert_true (ProjectStore.ensure_extension ("/tmp/casa")
                == "/tmp/casa.planly");
            GLib.assert_true (ProjectStore.ensure_extension ("/tmp/casa.planly")
                == "/tmp/casa.planly");
            GLib.assert_true (ProjectStore.ensure_extension ("/tmp/casa.PLANLY")
                == "/tmp/casa.PLANLY");
        });

        GLib.Test.add_func ("/project/serializer_round_trip_rich_plan", () => {
            var plan = project_rich_plan ();
            ProjectAsset[] no_assets = {};
            string manifest = ProjectSerializer.serialize (plan, no_assets);

            var parser = new Json.Parser ();
            bool parsed = false;
            try {
                parsed = parser.load_from_data (manifest);
            } catch (GLib.Error parse_error) {
                parsed = false;
            }
            GLib.assert_true (parsed);
            var root_node = parser.get_root ();
            GLib.assert_true (root_node != null
                && root_node.get_node_type () == Json.NodeType.OBJECT);
            if (root_node == null) {
                return;
            }
            var root = root_node.get_object ();
            GLib.assert_true (root.get_string_member ("format") == "planly");
            GLib.assert_true (root.get_int_member ("format_version") == 1);
            GLib.assert_true (root.get_string_member ("app_version")
                == Config.VERSION);
            var plan_object = root.get_object_member ("plan");
            GLib.assert_true (plan_object != null);
            if (plan_object != null) {
                GLib.assert_true (plan_object.get_string_member ("title")
                    == "Casa Ejemplo");
                GLib.assert_true (doubles_close (150.0,
                    plan_object.get_double_member ("pixels_per_meter")));
                GLib.assert_true (doubles_close (90.0,
                    plan_object.get_double_member ("orientation_degrees")));
                GLib.assert_true (doubles_close (0.2,
                    plan_object.get_double_member ("default_thickness")));
                GLib.assert_true (doubles_close (2.8,
                    plan_object.get_double_member ("default_height")));
                GLib.assert_true (doubles_close (22.5,
                    plan_object.get_double_member ("floor_price_per_square_meter")));
                GLib.assert_true (doubles_close (9.75,
                    plan_object.get_double_member ("wall_price_per_square_meter")));
            }
            var state_object = root.get_object_member ("state");
            GLib.assert_true (state_object != null);
            if (state_object != null) {
                var nodes = state_object.get_array_member ("nodes");
                var walls = state_object.get_array_member ("walls");
                var openings = state_object.get_array_member ("openings");
                var columns = state_object.get_array_member ("columns");
                var furniture = state_object.get_array_member ("furniture");
                GLib.assert_true (nodes != null && nodes.get_length () == 4);
                GLib.assert_true (walls != null && walls.get_length () == 4);
                GLib.assert_true (openings != null
                    && openings.get_length () == 2);
                GLib.assert_true (columns != null
                    && columns.get_length () == 1);
                GLib.assert_true (furniture != null
                    && furniture.get_length () == 4);
                if (openings != null && openings.get_length () == 2) {
                    GLib.assert_true (openings.get_element (0).get_object ()
                        .get_string_member ("kind") == "door");
                    GLib.assert_true (openings.get_element (1).get_object ()
                        .get_string_member ("kind") == "window");
                }
                if (furniture != null && furniture.get_length () == 4) {
                    GLib.assert_true (furniture.get_element (0).get_object ()
                        .get_string_member ("kind") == "rectangle");
                    GLib.assert_true (furniture.get_element (1).get_object ()
                        .get_string_member ("kind") == "polygon");
                    GLib.assert_true (furniture.get_element (2).get_object ()
                        .get_string_member ("kind") == "painting");
                    GLib.assert_true (furniture.get_element (3).get_object ()
                        .get_string_member ("kind") == "shelf");
                }
                var next_ids = state_object.get_object_member ("next_ids");
                var state = plan.capture_state ();
                GLib.assert_true (next_ids != null);
                if (next_ids != null) {
                    GLib.assert_true (next_ids.get_int_member ("node")
                        == (int64) state.next_node_id);
                    GLib.assert_true (next_ids.get_int_member ("wall")
                        == (int64) state.next_wall_id);
                    GLib.assert_true (next_ids.get_int_member ("opening")
                        == (int64) state.next_opening_id);
                    GLib.assert_true (next_ids.get_int_member ("column")
                        == (int64) state.next_column_id);
                    GLib.assert_true (next_ids.get_int_member ("furniture")
                        == (int64) state.next_furniture_id);
                }
            }
            var assets = root.get_array_member ("assets");
            GLib.assert_true (assets != null && assets.get_length () == 0);

            FloorPlan? loaded = null;
            ProjectAssetRef[] refs = {};
            string error = "";
            GLib.assert_true (ProjectSerializer.deserialize (manifest,
                out loaded, out refs, out error));
            GLib.assert_true (error.length == 0);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, refs.length);
            GLib.assert_true (loaded != null);
            if (loaded != null) {
                project_assert_plans_equal (plan, loaded);
                GLib.assert_true (doubles_close (12.0,
                    loaded.total_room_area ()));
            }
        });

        GLib.Test.add_func ("/project/serializer_assets_deduplicate_and_sort", () => {
            var plan = new FloorPlan ();
            var first = new ProjectAsset ("first.obj",
                project_string_bytes ("model one"));
            var second = new ProjectAsset ("second.obj",
                project_string_bytes ("model two"));
            ProjectAsset[] assets = { second, first, second };
            string manifest = ProjectSerializer.serialize (plan, assets);

            var parser = new Json.Parser ();
            bool parsed = false;
            try {
                parsed = parser.load_from_data (manifest);
            } catch (GLib.Error parse_error) {
                parsed = false;
            }
            GLib.assert_true (parsed);
            var root = parser.get_root ().get_object ();
            var array = root.get_array_member ("assets");
            GLib.assert_true (array != null && array.get_length () == 2);
            if (array != null && array.get_length () == 2) {
                string first_hash = array.get_element (0).get_object ()
                    .get_string_member ("hash");
                string second_hash = array.get_element (1).get_object ()
                    .get_string_member ("hash");
                GLib.assert_true (strcmp (first_hash, second_hash) < 0);
                GLib.assert_true (first_hash == first.hash
                    || first_hash == second.hash);
                GLib.assert_true (second_hash == first.hash
                    || second_hash == second.hash);
            }
            ProjectAssetRef[] refs = {};
            FloorPlan? loaded = null;
            string error = "";
            GLib.assert_true (ProjectSerializer.deserialize (manifest,
                out loaded, out refs, out error));
            GLib.assert_true (loaded != null);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, refs.length);
        });

        GLib.Test.add_func ("/project/serializer_accepts_minimal_manifest", () => {
            string manifest = project_manifest_with (project_empty_state_json ());
            var parser = new Json.Parser ();
            bool parsed = false;
            try {
                parsed = parser.load_from_data (manifest);
            } catch (GLib.Error parse_error) {
                parsed = false;
            }
            GLib.assert_true (parsed);
            project_assert_manifest_accepted (manifest);
            project_assert_manifest_accepted (project_manifest_with (
                project_base_state_json ()));
        });

        GLib.Test.add_func ("/project/serializer_rejects_invalid_headers", () => {
            project_assert_manifest_rejected ("not json");
            project_assert_manifest_rejected ("[]");
            project_assert_manifest_rejected ("{}");
            string valid = project_manifest_with (project_base_state_json ());

            string wrong_format = valid.replace ("\"format\":\"planly\"",
                "\"format\":\"other\"");
            GLib.assert_true (wrong_format != valid);
            project_assert_manifest_rejected (wrong_format);

            string newer_version = valid.replace ("\"format_version\":1",
                "\"format_version\":2");
            GLib.assert_true (newer_version != valid);
            project_assert_manifest_rejected (newer_version);

            string old_version = valid.replace ("\"format_version\":1",
                "\"format_version\":0");
            GLib.assert_true (old_version != valid);
            project_assert_manifest_rejected (old_version);

            string string_version = valid.replace ("\"format_version\":1",
                "\"format_version\":\"1\"");
            GLib.assert_true (string_version != valid);
            project_assert_manifest_rejected (string_version);

            string missing_plan = valid.replace ("\"plan\":", "\"planning\":");
            project_assert_manifest_rejected (missing_plan);

            string bad_scale = valid.replace ("\"pixels_per_meter\":100.0",
                "\"pixels_per_meter\":5.0");
            GLib.assert_true (bad_scale != valid);
            project_assert_manifest_rejected (bad_scale);

            string huge_scale = valid.replace ("\"pixels_per_meter\":100.0",
                "\"pixels_per_meter\":5000.0");
            project_assert_manifest_rejected (huge_scale);

            string thin_default = valid.replace ("\"default_thickness\":0.12",
                "\"default_thickness\":0.001");
            GLib.assert_true (thin_default != valid);
            project_assert_manifest_rejected (thin_default);

            string huge_thickness = valid.replace ("\"default_thickness\":0.12",
                "\"default_thickness\":3.0");
            project_assert_manifest_rejected (huge_thickness);

            string low_default = valid.replace ("\"default_height\":2.5",
                "\"default_height\":0.01");
            GLib.assert_true (low_default != valid);
            project_assert_manifest_rejected (low_default);

            string high_default = valid.replace ("\"default_height\":2.5",
                "\"default_height\":30.0");
            project_assert_manifest_rejected (high_default);

            string negative_floor = valid.replace (
                "\"floor_price_per_square_meter\":0.0",
                "\"floor_price_per_square_meter\":-1.0");
            GLib.assert_true (negative_floor != valid);
            project_assert_manifest_rejected (negative_floor);

            string negative_wall = valid.replace (
                "\"wall_price_per_square_meter\":0.0",
                "\"wall_price_per_square_meter\":-0.5");
            GLib.assert_true (negative_wall != valid);
            project_assert_manifest_rejected (negative_wall);

            string missing_title = valid.replace ("\"title\":\"\",", "");
            GLib.assert_true (missing_title != valid);
            project_assert_manifest_rejected (missing_title);

            string bad_assets = project_manifest_with (
                project_empty_state_json (), "{}");
            project_assert_manifest_rejected (bad_assets);

            string bad_asset_hash = project_manifest_with (
                project_empty_state_json (),
                "[{\"hash\":\"abc\",\"name\":\"m.obj\",\"size\":1}]");
            project_assert_manifest_rejected (bad_asset_hash);

            string duplicate_asset = project_manifest_with (
                project_empty_state_json (),
                "[{\"hash\":\"" + ProjectAsset.sha256_hex (
                    project_string_bytes ("dup"))
                + "\",\"name\":\"a.obj\",\"size\":3},"
                + "{\"hash\":\"" + ProjectAsset.sha256_hex (
                    project_string_bytes ("dup"))
                + "\",\"name\":\"b.obj\",\"size\":3}]");
            project_assert_manifest_rejected (duplicate_asset);

            string empty_asset_name = project_manifest_with (
                project_empty_state_json (),
                "[{\"hash\":\"" + ProjectAsset.sha256_hex (
                    project_string_bytes ("name"))
                + "\",\"name\":\"\",\"size\":4}]");
            project_assert_manifest_rejected (empty_asset_name);

            string negative_asset_size = project_manifest_with (
                project_empty_state_json (),
                "[{\"hash\":\"" + ProjectAsset.sha256_hex (
                    project_string_bytes ("size"))
                + "\",\"name\":\"a.obj\",\"size\":-1}]");
            project_assert_manifest_rejected (negative_asset_size);
        });

        GLib.Test.add_func ("/project/serializer_rejects_invalid_walls_and_nodes", () => {
            string nodes = project_base_nodes_json ();
            string walls = project_base_walls_json ();
            string openings = project_base_openings_json ();
            string columns = project_base_columns_json ();
            string furniture = project_base_furniture_json ();

            project_assert_manifest_rejected (project_manifest_with (
                project_base_state_json ().replace (
                    "\"y\":0.0}", "\"z\":0.0}")));

            // Missing coordinate.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json ("[{\"id\":1,\"x\":0.0}]", walls,
                    openings, columns, furniture)));

            // Duplicate node id.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json ("[{\"id\":1,\"x\":0.0,\"y\":0.0},"
                    + "{\"id\":1,\"x\":4.0,\"y\":0.0}]", walls, openings,
                    columns, furniture)));

            // Zero id.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json ("[{\"id\":0,\"x\":0.0,\"y\":0.0},"
                    + "{\"id\":2,\"x\":4.0,\"y\":0.0}]", walls, openings,
                    columns, furniture)));

            // Wall referencing a missing node.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json (nodes,
                    "[{\"id\":10,\"start\":1,\"end\":99,"
                    + "\"thickness\":0.2,\"height\":2.5}]",
                    openings, columns, furniture)));

            // Wall whose ends coincide.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json (nodes,
                    "[{\"id\":10,\"start\":1,\"end\":1,"
                    + "\"thickness\":0.2,\"height\":2.5}]",
                    openings, columns, furniture)));

            // Duplicate wall id.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json (nodes,
                    "[{\"id\":10,\"start\":1,\"end\":2,\"thickness\":0.2,\"height\":2.5},"
                    + "{\"id\":10,\"start\":2,\"end\":1,\"thickness\":0.2,\"height\":2.5}]",
                    openings, columns, furniture)));

            // Too thin and too low.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json (nodes,
                    "[{\"id\":10,\"start\":1,\"end\":2,"
                    + "\"thickness\":0.001,\"height\":2.5}]",
                    openings, columns, furniture)));
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json (nodes,
                    "[{\"id\":10,\"start\":1,\"end\":2,"
                    + "\"thickness\":0.2,\"height\":0.05}]",
                    openings, columns, furniture)));

            // Too short: 5 mm between nodes.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json ("[{\"id\":1,\"x\":0.0,\"y\":0.0},"
                    + "{\"id\":2,\"x\":0.005,\"y\":0.0}]",
                    "[{\"id\":10,\"start\":1,\"end\":2,"
                    + "\"thickness\":0.2,\"height\":2.5}]",
                    "[]", "[]", "[]")));

            // Missing wall field.
            project_assert_manifest_rejected (project_manifest_with (
                project_state_json (nodes,
                    "[{\"id\":10,\"start\":1,\"end\":2,"
                    + "\"thickness\":0.2}]",
                    openings, columns, furniture)));
        });

        GLib.Test.add_func ("/project/serializer_rejects_invalid_openings", () => {
            string nodes = project_base_nodes_json ();
            string walls = project_base_walls_json ();
            string columns = project_base_columns_json ();
            string furniture = project_base_furniture_json ();

            string two_openings = "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                + "\"offset\":2.0,\"width\":0.9,\"height\":2.1,\"sill\":0.0},"
                + "{\"id\":21,\"wall\":10,\"kind\":\"window\","
                + "\"offset\":3.05,\"width\":1.2,\"height\":1.2,\"sill\":0.9}]";
            project_assert_manifest_accepted (project_manifest_with (
                project_state_json (nodes, walls, two_openings, columns,
                    furniture)));

            string overlapping = "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                + "\"offset\":2.0,\"width\":0.9,\"height\":2.1,\"sill\":0.0},"
                + "{\"id\":21,\"wall\":10,\"kind\":\"window\","
                + "\"offset\":2.2,\"width\":1.2,\"height\":1.2,\"sill\":0.9}]";

            string[] invalid = {
                "[{\"id\":20,\"wall\":10,\"kind\":\"garage\","
                    + "\"offset\":2.0,\"width\":0.9,\"height\":2.1,\"sill\":0.0}]",
                "[{\"id\":20,\"wall\":99,\"kind\":\"door\","
                    + "\"offset\":2.0,\"width\":0.9,\"height\":2.1,\"sill\":0.0}]",
                "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                    + "\"offset\":2.0,\"width\":0.05,\"height\":2.1,\"sill\":0.0}]",
                "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                    + "\"offset\":2.0,\"width\":0.9,\"height\":0.05,\"sill\":0.0}]",
                "[{\"id\":20,\"wall\":10,\"kind\":\"window\","
                    + "\"offset\":2.0,\"width\":0.9,\"height\":1.2,\"sill\":-0.1}]",
                "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                    + "\"offset\":0.2,\"width\":0.9,\"height\":2.1,\"sill\":0.0}]",
                "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                    + "\"offset\":3.8,\"width\":0.9,\"height\":2.1,\"sill\":0.0}]",
                "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                    + "\"offset\":2.0,\"width\":0.9,\"height\":3.0,\"sill\":0.0}]",
                "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                    + "\"offset\":2.0,\"width\":0.9,\"height\":2.1,\"sill\":0.5}]",
                "[{\"id\":20,\"wall\":10,\"kind\":\"door\","
                    + "\"offset\":2.0,\"width\":0.9,\"height\":2.1,\"sill\":0.0},"
                    + "{\"id\":20,\"wall\":10,\"kind\":\"window\","
                    + "\"offset\":3.05,\"width\":1.2,\"height\":1.2,\"sill\":0.9}]",
                overlapping
            };
            foreach (string openings in invalid) {
                project_assert_manifest_rejected (project_manifest_with (
                    project_state_json (nodes, walls, openings, columns,
                        furniture)));
            }
        });

        GLib.Test.add_func ("/project/serializer_rejects_invalid_columns_and_furniture", () => {
            string nodes = project_base_nodes_json ();
            string walls = project_base_walls_json ();
            string openings = project_base_openings_json ();
            string columns = project_base_columns_json ();
            string furniture = project_base_furniture_json ();

            string[] invalid_columns = {
                "[{\"id\":30,\"x\":1.0,\"y\":1.0,\"width\":0.01,"
                    + "\"depth\":0.3,\"height\":2.5}]",
                "[{\"id\":30,\"x\":1.0,\"y\":1.0,\"width\":0.3,"
                    + "\"depth\":11.0,\"height\":2.5}]",
                "[{\"id\":30,\"x\":1.0,\"y\":1.0,\"width\":0.3,"
                    + "\"depth\":0.3,\"height\":0.05}]",
                "[{\"id\":30,\"x\":1.0,\"y\":1.0,\"width\":0.3,"
                    + "\"depth\":0.3,\"height\":21.0}]",
                "[{\"id\":0,\"x\":1.0,\"y\":1.0,\"width\":0.3,"
                    + "\"depth\":0.3,\"height\":2.5}]",
                "[{\"id\":30,\"x\":1.0,\"y\":1.0,\"width\":0.3,\"depth\":0.3,"
                    + "\"height\":2.5},{\"id\":30,\"x\":2.0,\"y\":2.0,"
                    + "\"width\":0.3,\"depth\":0.3,\"height\":2.5}]"
            };
            foreach (string column_json in invalid_columns) {
                project_assert_manifest_rejected (project_manifest_with (
                    project_state_json (nodes, walls, openings, column_json,
                        furniture)));
            }

            string[] invalid_furniture = {
                "[{\"id\":40,\"kind\":\"bed\",\"x\":1.0,\"y\":1.0,"
                    + "\"width\":1.2,\"depth\":0.6,\"rotation\":0.0,\"price\":0.0}]",
                "[{\"id\":40,\"kind\":\"rectangle\",\"x\":1.0,\"y\":1.0,"
                    + "\"width\":0.01,\"depth\":0.6,\"rotation\":0.0,\"price\":0.0}]",
                "[{\"id\":40,\"kind\":\"rectangle\",\"x\":1.0,\"y\":1.0,"
                    + "\"width\":1.2,\"depth\":21.0,\"rotation\":0.0,\"price\":0.0}]",
                "[{\"id\":40,\"kind\":\"rectangle\",\"x\":1.0,\"y\":1.0,"
                    + "\"width\":1.2,\"depth\":0.6,\"rotation\":0.0,\"price\":-1.0}]",
                "[{\"id\":0,\"kind\":\"rectangle\",\"x\":1.0,\"y\":1.0,"
                    + "\"width\":1.2,\"depth\":0.6,\"rotation\":0.0,\"price\":0.0}]",
                "[{\"id\":40,\"kind\":\"rectangle\",\"x\":1.0,\"y\":1.0,"
                    + "\"width\":1.2,\"depth\":0.6,\"rotation\":0.0,\"price\":0.0},"
                    + "{\"id\":40,\"kind\":\"shelf\",\"x\":2.0,\"y\":2.0,"
                    + "\"width\":0.9,\"depth\":0.25,\"rotation\":0.0,\"price\":0.0}]"
            };
            foreach (string furniture_json in invalid_furniture) {
                project_assert_manifest_rejected (project_manifest_with (
                    project_state_json (nodes, walls, openings, columns,
                        furniture_json)));
            }

            // Invalid next ids.
            string bad_next = project_state_json (nodes, walls, openings,
                columns, furniture, ",\"next_ids\":{\"node\":0}");
            project_assert_manifest_rejected (project_manifest_with (bad_next));
        });

        GLib.Test.add_func ("/project/store_round_trip_rich_plan", () => {
            string directory = project_temp_directory ("planly-store-XXXXXX");
            string library = Path.build_filename (directory, "library");
            string path = Path.build_filename (directory, "plans",
                "casa.planly");
            var plan = project_rich_plan ();

            uint8[] model_data = project_string_bytes (
                "# model\nv 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n");
            uint8[] texture_data = new uint8[257];
            for (int index = 0; index < texture_data.length; index++) {
                texture_data[index] = (uint8) (index % 251);
                if (index == 10 || index == 200) {
                    texture_data[index] = 0;
                }
            }
            var model = new ProjectAsset ("chair.obj", model_data);
            var texture = new ProjectAsset ("oak.png", texture_data);
            ProjectAsset[] assets = { model, texture, model };

            var store = new ProjectStore (library);
            string error = "";
            GLib.assert_true (store.save (path, plan, assets, out error));
            GLib.assert_true (error.length == 0);
            GLib.assert_true (FileUtils.test (path, FileTest.EXISTS));
            GLib.assert_true (FileUtils.test (Path.get_dirname (path),
                FileTest.IS_DIR));

            // The archive is a plain ZIP with the manifest and deduplicated
            // assets addressed by hash.
            var archive = ZipArchive.load (path, out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                project_remove_tree (directory);
                return;
            }
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ,
                archive.entry_count);
            GLib.assert_true (archive.contains (ProjectStore.MANIFEST_ENTRY));
            GLib.assert_true (archive.contains (
                ProjectStore.asset_entry_name (model.hash)));
            GLib.assert_true (archive.contains (
                ProjectStore.asset_entry_name (texture.hash)));

            string manifest = project_archive_manifest (path);
            var parser = new Json.Parser ();
            bool parsed = false;
            try {
                parsed = parser.load_from_data (manifest);
            } catch (GLib.Error parse_error) {
                parsed = false;
            }
            GLib.assert_true (parsed);
            var array = parser.get_root ().get_object ()
                .get_array_member ("assets");
            GLib.assert_true (array != null && array.get_length () == 2);
            if (array != null && array.get_length () == 2) {
                string first_hash = array.get_element (0).get_object ()
                    .get_string_member ("hash");
                string second_hash = array.get_element (1).get_object ()
                    .get_string_member ("hash");
                GLib.assert_true (strcmp (first_hash, second_hash) < 0);
                GLib.assert_true (first_hash == model.hash
                    || second_hash == model.hash);
                GLib.assert_true (first_hash == texture.hash
                    || second_hash == texture.hash);
            }

            uint8[] file_bytes;
            GLib.assert_true (FileUtils.get_data (path, out file_bytes));
            GLib.assert_cmpuint (0x50, GLib.CompareOperator.EQ,
                file_bytes[0]);
            GLib.assert_cmpuint (0x4b, GLib.CompareOperator.EQ,
                file_bytes[1]);

            // Loading installs the embedded assets into an empty library.
            FloorPlan? loaded_plan = null;
            ProjectAsset[] loaded_assets = {};
            GLib.assert_true (store.load (path, out loaded_plan,
                out loaded_assets, out error));
            GLib.assert_true (error.length == 0);
            GLib.assert_true (loaded_plan != null);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                loaded_assets.length);
            if (loaded_plan != null) {
                project_assert_plans_equal (plan, loaded_plan);
                GLib.assert_true (doubles_close (12.0,
                    loaded_plan.total_room_area ()));
                GLib.assert_true (Math.fabs (CostEstimator.estimate (plan).total
                    - CostEstimator.estimate (loaded_plan).total) <= 1e-6);
            }
            var loaded_model = project_asset_by_hash (loaded_assets,
                model.hash);
            var loaded_texture = project_asset_by_hash (loaded_assets,
                texture.hash);
            GLib.assert_true (loaded_model != null);
            GLib.assert_true (loaded_texture != null);
            if (loaded_model != null) {
                GLib.assert_true (loaded_model.file_name == "chair.obj");
                GLib.assert_true (project_bytes_equal (model_data,
                    loaded_model.data));
            }
            if (loaded_texture != null) {
                GLib.assert_true (loaded_texture.file_name == "oak.png");
                GLib.assert_true (project_bytes_equal (texture_data,
                    loaded_texture.data));
            }
            string model_library_path = Path.build_filename (library,
                model.hash);
            string texture_library_path = Path.build_filename (library,
                texture.hash);
            GLib.assert_true (FileUtils.test (model_library_path,
                FileTest.EXISTS));
            GLib.assert_true (FileUtils.test (texture_library_path,
                FileTest.EXISTS));
            uint8[] library_model;
            uint8[] library_texture;
            GLib.assert_true (FileUtils.get_data (model_library_path,
                out library_model));
            GLib.assert_true (FileUtils.get_data (texture_library_path,
                out library_texture));
            GLib.assert_true (project_bytes_equal (model_data, library_model));
            GLib.assert_true (project_bytes_equal (texture_data,
                library_texture));
            project_remove_tree (directory);
        });

        GLib.Test.add_func ("/project/store_overwrite_is_atomic_and_cleans_up", () => {
            string directory = project_temp_directory ("planly-atomic-XXXXXX");
            string library = Path.build_filename (directory, "library");
            string plans = Path.build_filename (directory, "plans");
            string path = Path.build_filename (plans, "home.planly");
            var store = new ProjectStore (library);
            string error = "";

            var first_plan = new FloorPlan ();
            first_plan.title = "First";
            ProjectAsset[] no_assets = {};
            GLib.assert_true (store.save (path, first_plan, no_assets,
                out error));

            var second_plan = project_rich_plan ();
            GLib.assert_true (store.save (path, second_plan, no_assets,
                out error));
            FloorPlan? loaded = null;
            ProjectAsset[] loaded_assets = {};
            GLib.assert_true (store.load (path, out loaded, out loaded_assets,
                out error));
            GLib.assert_true (loaded != null);
            if (loaded != null) {
                project_assert_plans_equal (second_plan, loaded);
            }

            // No temporary file survives a successful save.
            try {
                var dir = Dir.open (plans);
                string? name;
                int entries = 0;
                while ((name = dir.read_name ()) != null) {
                    entries++;
                    GLib.assert_false (name.has_prefix (".planly-"));
                }
                GLib.assert_cmpint (1, GLib.CompareOperator.EQ, entries);
            } catch (GLib.FileError open_error) {
                GLib.assert_not_reached ();
            }

            // A failing save must not destroy the existing project.
            var bad_asset = new ProjectAsset.with_hash (
                "0000000000000000000000000000000000000000000000000000000000000000",
                "bad.obj", project_string_bytes ("bad"));
            ProjectAsset[] bad_assets = { bad_asset };
            GLib.assert_false (store.save (path, first_plan, bad_assets,
                out error));
            GLib.assert_true (error.length > 0);
            loaded = null;
            GLib.assert_true (store.load (path, out loaded, out loaded_assets,
                out error));
            GLib.assert_true (loaded != null);
            if (loaded != null) {
                project_assert_plans_equal (second_plan, loaded);
            }

            // Saving under a regular file cannot create its directory.
            string blocker = Path.build_filename (directory, "blocker");
            try {
                GLib.assert_true (FileUtils.set_contents (blocker, "x"));
            } catch (GLib.Error write_error) {
                GLib.assert_not_reached ();
            }
            string impossible = Path.build_filename (blocker, "out.planly");
            GLib.assert_false (store.save (impossible, first_plan, no_assets,
                out error));
            GLib.assert_true (error.length > 0);
            project_remove_tree (directory);
        });

        GLib.Test.add_func ("/project/store_asset_library_reuse_and_repair", () => {
            string directory = project_temp_directory ("planly-library-XXXXXX");
            string library = Path.build_filename (directory, "library");
            string path = Path.build_filename (directory, "project.planly");
            var store = new ProjectStore (library);
            string error = "";

            var plan = new FloorPlan ();
            plan.title = "Library";
            uint8[] payload = project_string_bytes ("custom mesh payload");
            var asset = new ProjectAsset ("custom.obj", payload);
            ProjectAsset[] assets = { asset };
            GLib.assert_true (store.save (path, plan, assets, out error));
            string manifest = project_archive_manifest (path);

            // Put a valid copy in the global library and remove the embedded
            // asset from the project: loading must prefer the library.
            DirUtils.create_with_parents (library, 0755);
            string library_path = Path.build_filename (library, asset.hash);
            GLib.assert_true (project_write_file (library_path, payload,
                out error));
            string manifest_only = Path.build_filename (directory,
                "manifest-only.planly");
            GLib.assert_true (project_write_manifest_zip (manifest_only,
                manifest, out error));
            FloorPlan? loaded = null;
            ProjectAsset[] loaded_assets = {};
            GLib.assert_true (store.load (manifest_only, out loaded,
                out loaded_assets, out error));
            GLib.assert_true (loaded != null);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                loaded_assets.length);
            if (loaded_assets.length == 1) {
                GLib.assert_true (loaded_assets[0].hash == asset.hash);
                GLib.assert_true (project_bytes_equal (payload,
                    loaded_assets[0].data));
            }

            // A corrupt library copy is ignored and repaired from the zip.
            GLib.assert_true (project_write_file (library_path,
                project_string_bytes ("corrupted"), out error));
            loaded = null;
            loaded_assets = {};
            GLib.assert_true (store.load (path, out loaded,
                out loaded_assets, out error));
            GLib.assert_true (loaded != null);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                loaded_assets.length);
            uint8[] repaired;
            GLib.assert_true (FileUtils.get_data (library_path, out repaired));
            GLib.assert_true (project_bytes_equal (payload, repaired));

            // Without either source the asset is reported as missing.
            FileUtils.unlink (library_path);
            loaded = null;
            loaded_assets = {};
            GLib.assert_false (store.load (manifest_only, out loaded,
                out loaded_assets, out error));
            GLib.assert_true (loaded == null);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                loaded_assets.length);
            GLib.assert_true (error.length > 0);

            // An embedded payload that does not match the manifest hash is
            // rejected and never installed.
            string corrupt_zip = Path.build_filename (directory,
                "corrupt-asset.planly");
            var writer = ZipArchive.create_writer ();
            GLib.assert_true (writer.add_file (ProjectStore.MANIFEST_ENTRY,
                project_string_bytes (manifest), true, out error));
            GLib.assert_true (writer.add_file (
                ProjectStore.asset_entry_name (asset.hash),
                project_string_bytes ("tampered payload"), true, out error));
            uint8[]? corrupt_bytes = writer.to_bytes (out error);
            GLib.assert_true (corrupt_bytes != null);
            if (corrupt_bytes != null) {
                GLib.assert_true (project_write_file (corrupt_zip,
                    corrupt_bytes, out error));
                loaded = null;
                loaded_assets = {};
                GLib.assert_false (store.load (corrupt_zip, out loaded,
                    out loaded_assets, out error));
                GLib.assert_true (loaded == null);
                GLib.assert_true (error.length > 0);
                GLib.assert_false (FileUtils.test (library_path,
                    FileTest.EXISTS));
            }

            // A manifest size that disagrees with the embedded payload is
            // rejected as well.
            string wrong_size_manifest = project_manifest_with (
                project_empty_state_json (),
                "[{\"hash\":\"" + asset.hash
                + "\",\"name\":\"custom.obj\",\"size\":99}]");
            string wrong_size_zip = Path.build_filename (directory,
                "wrong-size.planly");
            GLib.assert_true (project_write_project_zip (wrong_size_zip,
                wrong_size_manifest, assets, out error));
            loaded = null;
            loaded_assets = {};
            GLib.assert_false (store.load (wrong_size_zip, out loaded,
                out loaded_assets, out error));
            GLib.assert_true (loaded == null);
            GLib.assert_true (error.length > 0);
            project_remove_tree (directory);
        });

        GLib.Test.add_func ("/project/store_rejects_invalid_archives", () => {
            string directory = project_temp_directory ("planly-invalid-XXXXXX");
            string library = Path.build_filename (directory, "library");
            string path = Path.build_filename (directory, "bad.planly");
            var store = new ProjectStore (library);
            string error = "";
            FloorPlan? plan = null;
            ProjectAsset[] assets = {};

            GLib.assert_false (store.load (Path.build_filename (directory,
                "missing.planly"), out plan, out assets, out error));
            GLib.assert_true (plan == null);
            GLib.assert_true (error.length > 0);

            GLib.assert_true (project_write_file (path,
                project_string_bytes ("this is not a zip"), out error));
            GLib.assert_false (store.load (path, out plan, out assets,
                out error));
            GLib.assert_true (error.length > 0);

            // ZIP without manifest.json.
            var no_manifest = ZipArchive.create_writer ();
            GLib.assert_true (no_manifest.add_file ("readme.txt",
                project_string_bytes ("hi"), true, out error));
            uint8[]? bytes = no_manifest.to_bytes (out error);
            GLib.assert_true (bytes != null);
            if (bytes != null) {
                GLib.assert_true (project_write_file (path, bytes, out error));
                GLib.assert_false (store.load (path, out plan, out assets,
                    out error));
                GLib.assert_true (error.length > 0);
            }

            // Manifest bytes must be UTF-8.
            var bad_utf8 = ZipArchive.create_writer ();
            uint8[] invalid_utf8 = { 0xff, 0xfe, 0xfd };
            GLib.assert_true (bad_utf8.add_file (ProjectStore.MANIFEST_ENTRY,
                invalid_utf8, false, out error));
            bytes = bad_utf8.to_bytes (out error);
            GLib.assert_true (bytes != null);
            if (bytes != null) {
                GLib.assert_true (project_write_file (path, bytes, out error));
                GLib.assert_false (store.load (path, out plan, out assets,
                    out error));
                GLib.assert_true (error.length > 0);
            }

            // Wrong format.
            string wrong_format = project_manifest_with (
                project_empty_state_json ()).replace ("\"format\":\"planly\"",
                "\"format\":\"other\"");
            GLib.assert_true (project_write_manifest_zip (path, wrong_format,
                out error));
            GLib.assert_false (store.load (path, out plan, out assets,
                out error));
            GLib.assert_true (error.length > 0);

            // Newer format version.
            string newer = project_manifest_with (
                project_empty_state_json ()).replace ("\"format_version\":1",
                "\"format_version\":9");
            GLib.assert_true (project_write_manifest_zip (path, newer,
                out error));
            GLib.assert_false (store.load (path, out plan, out assets,
                out error));
            GLib.assert_true (error.length > 0);

            // Dangling asset reference.
            string dangling = project_manifest_with (
                project_empty_state_json (),
                "[{\"hash\":\"" + ProjectAsset.sha256_hex (
                    project_string_bytes ("dangling"))
                + "\",\"name\":\"missing.obj\",\"size\":8}]");
            GLib.assert_true (project_write_manifest_zip (path, dangling,
                out error));
            GLib.assert_false (store.load (path, out plan, out assets,
                out error));
            GLib.assert_true (error.length > 0);
            project_remove_tree (directory);
        });

        GLib.Test.add_func ("/project/controller_session_state", () => {
            var controller = new EditorController ();
            GLib.assert_false (controller.modified);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.project_assets ().length);

            int modifications = 0;
            controller.modified_changed.connect (() => {
                modifications++;
            });

            controller.set_title ("Casa");
            GLib.assert_true (controller.modified);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, modifications);
            controller.set_title ("Casa");
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, modifications);
            controller.mark_saved ();
            GLib.assert_false (controller.modified);
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, modifications);
            controller.mark_saved ();
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ, modifications);

            // Drawing creates an undo entry and marks the document dirty.
            controller.tool = EditorTool.WALL;
            GLib.assert_true (controller.start_wall (0.0, 0.0));
            GLib.assert_true (controller.update_draft (4.0, 0.0, false));
            GLib.assert_true (controller.commit_draft () != null);
            controller.end_wall_chain ();
            GLib.assert_true (controller.modified);
            GLib.assert_true (controller.can_undo);
            controller.mark_saved ();
            controller.undo ();
            GLib.assert_true (controller.modified);
            GLib.assert_true (controller.can_redo);
            controller.mark_saved ();
            controller.redo ();
            GLib.assert_true (controller.modified);

            // Project settings mark the document modified only when changed.
            controller.mark_saved ();
            modifications = 0;
            controller.set_orientation (90.0);
            GLib.assert_true (controller.modified);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, modifications);
            controller.mark_saved ();
            modifications = 0;
            controller.set_orientation (90.0);
            GLib.assert_false (controller.modified);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, modifications);

            controller.set_floor_price_per_square_meter (12.5);
            GLib.assert_true (controller.modified);
            controller.mark_saved ();
            controller.set_floor_price_per_square_meter (12.5);
            GLib.assert_false (controller.modified);

            controller.set_wall_price_per_square_meter (8.0);
            GLib.assert_true (controller.modified);
            controller.mark_saved ();
            controller.set_wall_price_per_square_meter (8.0);
            GLib.assert_false (controller.modified);

            controller.set_default_thickness (0.25);
            GLib.assert_true (controller.modified);
            controller.mark_saved ();
            controller.set_default_thickness (0.25);
            GLib.assert_false (controller.modified);

            controller.set_default_height (2.7);
            GLib.assert_true (controller.modified);
            controller.mark_saved ();
            controller.set_default_height (2.7);
            GLib.assert_false (controller.modified);

            controller.set_pixels_per_meter (200.0);
            GLib.assert_true (controller.modified);
            GLib.assert_true (doubles_close (200.0,
                controller.plan.pixels_per_meter));
            controller.mark_saved ();
            controller.set_pixels_per_meter (200.0);
            GLib.assert_false (controller.modified);

            var asset = new ProjectAsset ("model.obj",
                project_string_bytes ("asset content"));
            controller.add_project_asset (asset);
            GLib.assert_true (controller.modified);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.project_assets ().length);
            controller.add_project_asset (asset);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                controller.project_assets ().length);

            // Loading a project replaces the document and resets all
            // transient state.
            var loaded_plan = project_rich_plan ();
            var second_asset = new ProjectAsset ("second.obj",
                project_string_bytes ("second asset"));
            ProjectAsset[] loaded_assets = { second_asset, asset, second_asset };
            controller.pan_by (30.0, -20.0);
            controller.camera.set_zoom (2.0);
            controller.load_plan (loaded_plan, loaded_assets);

            GLib.assert_true (controller.plan == loaded_plan);
            GLib.assert_false (controller.modified);
            GLib.assert_false (controller.can_undo);
            GLib.assert_false (controller.can_redo);
            GLib.assert_true (controller.selected_wall == null);
            GLib.assert_true (controller.selected_node == null);
            GLib.assert_true (controller.draft == null);
            GLib.assert_true (doubles_close (1.0, controller.camera.zoom));
            GLib.assert_true (doubles_close (0.0, controller.camera.pan_x));
            GLib.assert_true (doubles_close (0.0, controller.camera.pan_y));
            GLib.assert_true (doubles_close (150.0,
                controller.camera.plan_scale));
            GLib.assert_cmpint (2, GLib.CompareOperator.EQ,
                controller.project_assets ().length);

            // Loading a null plan is ignored.
            controller.load_plan (null);
            GLib.assert_true (controller.plan == loaded_plan);

            controller.new_document ();
            GLib.assert_false (controller.modified);
            GLib.assert_true (controller.plan != loaded_plan);
            GLib.assert_true (controller.plan.title == "");
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.plan.walls.wall_count);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                controller.project_assets ().length);
            GLib.assert_true (doubles_close (1.0, controller.camera.zoom));
            GLib.assert_true (doubles_close (100.0,
                controller.camera.plan_scale));
        });
    }
}
