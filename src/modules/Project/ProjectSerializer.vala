using Planly.Domain;

namespace Planly.Project {

    // Reference to an embedded asset as described by the project manifest.
    // The payload itself lives in the ZIP container under assets/<hash>.
    public class ProjectAssetRef : Object
    {
        public string hash;
        public string name;
        public uint64 size;

        public ProjectAssetRef (string hash, string name, uint64 size)
        {
            this.hash = hash;
            this.name = name;
            this.size = size;
        }
    }

    // Reads and writes manifest.json, the versioned JSON description of a
    // .planly project. The format is deliberately explicit and strict:
    // unknown future versions are rejected with a clear message, while
    // malformed fields, dangling references and overlapping openings are
    // reported as validation errors.
    public class ProjectSerializer : Object
    {

        public const string FORMAT_NAME = "planly";
        public const int FORMAT_VERSION = 1;

        // Builds the manifest JSON for a plan and its custom assets.
        public static string serialize (FloorPlan plan, ProjectAsset[] assets)
        {
            var builder = new Json.Builder ();
            builder.begin_object ();

            builder.set_member_name ("format");
            builder.add_string_value (FORMAT_NAME);
            builder.set_member_name ("format_version");
            builder.add_int_value (FORMAT_VERSION);
            builder.set_member_name ("app_version");
            builder.add_string_value (Config.VERSION);

            builder.set_member_name ("plan");
            builder.begin_object ();
            builder.set_member_name ("title");
            builder.add_string_value (plan.title);
            builder.set_member_name ("pixels_per_meter");
            builder.add_double_value (plan.pixels_per_meter);
            builder.set_member_name ("orientation_degrees");
            builder.add_double_value (plan.orientation_degrees);
            builder.set_member_name ("default_thickness");
            builder.add_double_value (plan.default_thickness);
            builder.set_member_name ("default_height");
            builder.add_double_value (plan.default_height);
            builder.set_member_name ("floor_price_per_square_meter");
            builder.add_double_value (plan.floor_price_per_square_meter);
            builder.set_member_name ("wall_price_per_square_meter");
            builder.add_double_value (plan.wall_price_per_square_meter);
            builder.set_member_name ("floor_material_id");
            builder.add_string_value (plan.floor_material_id);
            builder.set_member_name ("wall_material_id");
            builder.add_string_value (plan.wall_material_id);
            builder.set_member_name ("skirting_enabled");
            builder.add_boolean_value (plan.skirting_enabled);
            builder.set_member_name ("skirting_material_id");
            builder.add_string_value (plan.skirting_material_id);
            builder.set_member_name ("skirting_height");
            builder.add_double_value (plan.skirting_height);
            builder.set_member_name ("skirting_price_per_meter");
            builder.add_double_value (plan.skirting_price_per_meter);
            builder.set_member_name ("crown_enabled");
            builder.add_boolean_value (plan.crown_enabled);
            builder.set_member_name ("crown_material_id");
            builder.add_string_value (plan.crown_material_id);
            builder.set_member_name ("crown_height");
            builder.add_double_value (plan.crown_height);
            builder.set_member_name ("crown_price_per_meter");
            builder.add_double_value (plan.crown_price_per_meter);
            builder.set_member_name ("sun_hour");
            builder.add_double_value (plan.sun_hour);
            builder.set_member_name ("custom_finishes");
            builder.begin_array ();
            foreach (var material in plan.custom_finishes ()) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_string_value (material.id);
                builder.set_member_name ("name");
                builder.add_string_value (material.display_name);
                builder.set_member_name ("category");
                builder.add_string_value (
                    FinishDefinition.category_key (material.category));
                builder.set_member_name ("pattern");
                builder.add_string_value (
                    FinishDefinition.pattern_key (material.pattern));
                builder.set_member_name ("red");
                builder.add_double_value (material.red);
                builder.set_member_name ("green");
                builder.add_double_value (material.green);
                builder.set_member_name ("blue");
                builder.add_double_value (material.blue);
                builder.set_member_name ("price_per_unit");
                builder.add_double_value (material.price_per_unit);
                builder.end_object ();
            }
            builder.end_array ();
            builder.end_object ();

            var state = plan.capture_state ();
            builder.set_member_name ("state");
            builder.begin_object ();

            builder.set_member_name ("nodes");
            builder.begin_array ();
            foreach (var node in state.nodes) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_int_value (node.id);
                builder.set_member_name ("x");
                builder.add_double_value (node.x);
                builder.set_member_name ("y");
                builder.add_double_value (node.y);
                builder.end_object ();
            }
            builder.end_array ();

            builder.set_member_name ("walls");
            builder.begin_array ();
            foreach (var wall in state.walls) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_int_value (wall.id);
                builder.set_member_name ("start");
                builder.add_int_value (wall.start_id);
                builder.set_member_name ("end");
                builder.add_int_value (wall.end_id);
                builder.set_member_name ("thickness");
                builder.add_double_value (wall.thickness);
                builder.set_member_name ("height");
                builder.add_double_value (wall.height);
                builder.end_object ();
            }
            builder.end_array ();

            builder.set_member_name ("openings");
            builder.begin_array ();
            foreach (var opening in state.openings) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_int_value (opening.id);
                builder.set_member_name ("wall");
                builder.add_int_value (opening.wall_id);
                builder.set_member_name ("kind");
                builder.add_string_value (
                    opening.kind == OpeningKind.WINDOW ? "window" : "door");
                builder.set_member_name ("offset");
                builder.add_double_value (opening.offset);
                builder.set_member_name ("width");
                builder.add_double_value (opening.width);
                builder.set_member_name ("height");
                builder.add_double_value (opening.height);
                builder.set_member_name ("sill");
                builder.add_double_value (opening.sill);
                builder.set_member_name ("model_id");
                builder.add_string_value (opening.model_id);
                builder.end_object ();
            }
            builder.end_array ();

            builder.set_member_name ("columns");
            builder.begin_array ();
            foreach (var column in state.columns) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_int_value (column.id);
                builder.set_member_name ("x");
                builder.add_double_value (column.x);
                builder.set_member_name ("y");
                builder.add_double_value (column.y);
                builder.set_member_name ("width");
                builder.add_double_value (column.width);
                builder.set_member_name ("depth");
                builder.add_double_value (column.depth);
                builder.set_member_name ("height");
                builder.add_double_value (column.height);
                builder.end_object ();
            }
            builder.end_array ();

            builder.set_member_name ("furniture");
            builder.begin_array ();
            foreach (var item in state.furniture) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_int_value (item.id);
                builder.set_member_name ("kind");
                builder.add_string_value (furniture_kind_to_string (
                    (FurnitureKind) item.kind));
                builder.set_member_name ("x");
                builder.add_double_value (item.x);
                builder.set_member_name ("y");
                builder.add_double_value (item.y);
                builder.set_member_name ("width");
                builder.add_double_value (item.width);
                builder.set_member_name ("depth");
                builder.add_double_value (item.depth);
                builder.set_member_name ("rotation");
                builder.add_double_value (item.rotation_degrees);
                builder.set_member_name ("price");
                builder.add_double_value (item.price);
                builder.set_member_name ("model_id");
                builder.add_string_value (item.model_id);
                builder.end_object ();
            }
            builder.end_array ();

            builder.set_member_name ("installation_points");
            builder.begin_array ();
            foreach (var point in plan.installation_points ()) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_int_value (point.id);
                builder.set_member_name ("kind");
                builder.add_string_value (point_kind_to_string (point.kind));
                builder.set_member_name ("mount");
                builder.add_string_value (point_mount_to_string (point.mount));
                builder.set_member_name ("x");
                builder.add_double_value (point.x);
                builder.set_member_name ("y");
                builder.add_double_value (point.y);
                builder.set_member_name ("height");
                builder.add_double_value (point.height);
                builder.set_member_name ("price");
                builder.add_double_value (point.price);
                builder.set_member_name ("model_id");
                builder.add_string_value (point.model_id);
                builder.end_object ();
            }
            builder.end_array ();

            builder.set_member_name ("installation_routes");
            builder.begin_array ();
            foreach (var route in plan.installation_routes ()) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_int_value (route.id);
                builder.set_member_name ("system");
                builder.add_string_value (route_system_to_string (route.system));
                builder.set_member_name ("radius");
                builder.add_double_value (route.radius);
                builder.set_member_name ("price_per_meter");
                builder.add_double_value (route.price_per_meter);
                builder.set_member_name ("vertices");
                builder.begin_array ();
                foreach (var vertex in route.vertices ()) {
                    builder.begin_object ();
                    builder.set_member_name ("x");
                    builder.add_double_value (vertex.x);
                    builder.set_member_name ("y");
                    builder.add_double_value (vertex.y);
                    builder.set_member_name ("height");
                    builder.add_double_value (vertex.height);
                    builder.end_object ();
                }
                builder.end_array ();
                builder.end_object ();
            }
            builder.end_array ();

            builder.set_member_name ("next_ids");
            builder.begin_object ();
            builder.set_member_name ("node");
            builder.add_int_value (state.next_node_id);
            builder.set_member_name ("wall");
            builder.add_int_value (state.next_wall_id);
            builder.set_member_name ("opening");
            builder.add_int_value (state.next_opening_id);
            builder.set_member_name ("column");
            builder.add_int_value (state.next_column_id);
            builder.set_member_name ("furniture");
            builder.add_int_value (state.next_furniture_id);
            builder.set_member_name ("installation_point");
            builder.add_int_value (state.next_installation_point_id);
            builder.set_member_name ("installation_route");
            builder.add_int_value (state.next_installation_route_id);
            builder.end_object ();

            builder.end_object ();

            // Assets are sorted by hash and deduplicated so saving the same
            // model twice never bloats the project or makes manifests
            // depend on reference order.
            var unique_assets = new GLib.GenericArray<ProjectAsset> ();
            var seen = new GLib.HashTable<string, bool> (str_hash, str_equal);
            foreach (var asset in assets) {
                if (asset == null || seen.contains (asset.hash)) {
                    continue;
                }
                seen.insert (asset.hash, true);
                unique_assets.add (asset);
            }
            unique_assets.sort ((a, b) => strcmp (a.hash, b.hash));

            builder.set_member_name ("assets");
            builder.begin_array ();
            foreach (var asset in unique_assets) {
                builder.begin_object ();
                builder.set_member_name ("hash");
                builder.add_string_value (asset.hash);
                builder.set_member_name ("name");
                builder.add_string_value (asset.file_name);
                builder.set_member_name ("size");
                builder.add_int_value ((int64) asset.size);
                builder.end_object ();
            }
            builder.end_array ();

            builder.end_object ();

            var generator = new Json.Generator ();
            generator.set_root (builder.get_root ());
            generator.set_pretty (true);
            size_t length;
            string text = generator.to_data (out length);
            return text;
        }

        // Parses and validates a manifest. On failure the outputs are left
        // empty and error explains what was wrong.
        public static bool deserialize (string json, out FloorPlan? plan,
            out ProjectAssetRef[] asset_refs, out string error)
        {
            plan = null;
            asset_refs = {};
            error = "";

            var parser = new Json.Parser ();
            try {
                parser.load_from_data (json);
            } catch (GLib.Error parse_error) {
                error = _("The project manifest is not valid JSON: %s").printf (
                    parse_error.message);
                return false;
            }

            var root_node = parser.get_root ();
            if (root_node == null
                || root_node.get_node_type () != Json.NodeType.OBJECT) {
                error = _("The project manifest is not a JSON object.");
                return false;
            }
            var root = root_node.get_object ();
            if (root == null) {
                error = _("The project manifest is not a JSON object.");
                return false;
            }

            string format;
            if (!read_string (root, "format", out format, out error)) {
                return false;
            }
            if (format != FORMAT_NAME) {
                error = _("The file is not a Planly project.");
                return false;
            }

            int64 version;
            if (!read_int (root, "format_version", out version, out error)) {
                return false;
            }
            if (version > FORMAT_VERSION) {
                error = _("This project was created by a newer version of Planly (format %lld).").printf (
                    version);
                return false;
            }
            if (version < 1) {
                error = _("This project uses an unsupported format version (%lld).").printf (
                    version);
                return false;
            }

            Json.Object plan_object;
            if (!read_object (root, "plan", out plan_object, out error)) {
                return false;
            }
            string title;
            if (!read_string (plan_object, "title", out title, out error)) {
                return false;
            }
            double pixels_per_meter;
            if (!read_number (plan_object, "pixels_per_meter",
                out pixels_per_meter, out error)) {
                return false;
            }
            if (pixels_per_meter < FloorPlan.MINIMUM_PIXELS_PER_METER
                || pixels_per_meter > FloorPlan.MAXIMUM_PIXELS_PER_METER) {
                error = _("The drawing scale is outside the supported range.");
                return false;
            }
            double orientation;
            if (!read_number (plan_object, "orientation_degrees",
                out orientation, out error)) {
                return false;
            }
            double default_thickness;
            if (!read_number (plan_object, "default_thickness",
                out default_thickness, out error)) {
                return false;
            }
            if (default_thickness < WallGraph.MINIMUM_THICKNESS
                || default_thickness > 2.0) {
                error = _("The default wall thickness is outside the supported range.");
                return false;
            }
            double default_height;
            if (!read_number (plan_object, "default_height",
                out default_height, out error)) {
                return false;
            }
            if (default_height < WallGraph.MINIMUM_HEIGHT
                || default_height > 20.0) {
                error = _("The default wall height is outside the supported range.");
                return false;
            }
            double floor_price;
            if (!read_number (plan_object, "floor_price_per_square_meter",
                out floor_price, out error)) {
                return false;
            }
            if (floor_price < 0.0) {
                error = _("The floor finish price cannot be negative.");
                return false;
            }
            double wall_price;
            if (!read_number (plan_object, "wall_price_per_square_meter",
                out wall_price, out error)) {
                return false;
            }
            if (wall_price < 0.0) {
                error = _("The wall finish price cannot be negative.");
                return false;
            }

            FinishMaterial[] custom_finishes;
            if (!read_custom_finishes (plan_object, out custom_finishes,
                out error)) {
                return false;
            }

            string floor_material = FinishCatalog.DEFAULT_FLOOR;
            if (plan_object.has_member ("floor_material_id")) {
                if (!read_string (plan_object, "floor_material_id",
                    out floor_material, out error)) {
                    return false;
                }
                if (!is_known_finish (floor_material, FinishCategory.FLOOR,
                    custom_finishes)) {
                    error = _("The project uses an unknown floor finish.");
                    return false;
                }
            }
            string wall_material = FinishCatalog.DEFAULT_WALL;
            if (plan_object.has_member ("wall_material_id")) {
                if (!read_string (plan_object, "wall_material_id",
                    out wall_material, out error)) {
                    return false;
                }
                if (!is_known_finish (wall_material, FinishCategory.WALL,
                    custom_finishes)) {
                    error = _("The project uses an unknown wall finish.");
                    return false;
                }
            }
            bool skirting_enabled = false;
            if (plan_object.has_member ("skirting_enabled")
                && !read_bool (plan_object, "skirting_enabled",
                    out skirting_enabled, out error)) {
                return false;
            }
            string skirting_material = FinishCatalog.DEFAULT_SKIRTING;
            if (plan_object.has_member ("skirting_material_id")) {
                if (!read_string (plan_object, "skirting_material_id",
                    out skirting_material, out error)) {
                    return false;
                }
                if (!is_known_finish (skirting_material,
                    FinishCategory.SKIRTING, custom_finishes)) {
                    error = _("The project uses an unknown skirting finish.");
                    return false;
                }
            }
            double skirting_height = 0.08;
            if (plan_object.has_member ("skirting_height")) {
                if (!read_number (plan_object, "skirting_height",
                    out skirting_height, out error)) {
                    return false;
                }
                if (skirting_height < 0.02 || skirting_height > 0.50) {
                    error = _("The skirting height is outside the supported range.");
                    return false;
                }
            }
            double skirting_price = 0.0;
            if (plan_object.has_member ("skirting_price_per_meter")) {
                if (!read_number (plan_object, "skirting_price_per_meter",
                    out skirting_price, out error)) {
                    return false;
                }
                if (skirting_price < 0.0) {
                    error = _("The skirting price cannot be negative.");
                    return false;
                }
            }
            bool crown_enabled = false;
            if (plan_object.has_member ("crown_enabled")
                && !read_bool (plan_object, "crown_enabled",
                    out crown_enabled, out error)) {
                return false;
            }
            string crown_material = FinishCatalog.DEFAULT_CROWN;
            if (plan_object.has_member ("crown_material_id")) {
                if (!read_string (plan_object, "crown_material_id",
                    out crown_material, out error)) {
                    return false;
                }
                if (!is_known_finish (crown_material,
                    FinishCategory.CROWN, custom_finishes)) {
                    error = _("The project uses an unknown crown finish.");
                    return false;
                }
            }
            double crown_height = 0.06;
            if (plan_object.has_member ("crown_height")) {
                if (!read_number (plan_object, "crown_height",
                    out crown_height, out error)) {
                    return false;
                }
                if (crown_height < 0.02 || crown_height > 0.50) {
                    error = _("The crown moulding height is outside the supported range.");
                    return false;
                }
            }
            double crown_price = 0.0;
            if (plan_object.has_member ("crown_price_per_meter")) {
                if (!read_number (plan_object, "crown_price_per_meter",
                    out crown_price, out error)) {
                    return false;
                }
                if (crown_price < 0.0) {
                    error = _("The crown moulding price cannot be negative.");
                    return false;
                }
            }
            double sun_hour = 12.0;
            if (plan_object.has_member ("sun_hour")) {
                if (!read_number (plan_object, "sun_hour", out sun_hour,
                    out error)) {
                    return false;
                }
                if (sun_hour < 0.0 || sun_hour > 24.0) {
                    error = _("The solar hour is outside the supported range.");
                    return false;
                }
            }

            Json.Object state_object;
            if (!read_object (root, "state", out state_object, out error)) {
                return false;
            }

            PlanState state;
            if (!read_state (state_object, out state, out error)) {
                return false;
            }

            if (!read_assets (root, out asset_refs, out error)) {
                return false;
            }
            var asset_hashes = new GLib.HashTable<string, bool> (
                str_hash, str_equal);
            foreach (var asset_ref in asset_refs) {
                asset_hashes.insert (asset_ref.hash, true);
            }
            foreach (var item in state.furniture) {
                if (item.model_id.length == 0
                    || ModelDefinition.is_builtin_id (item.model_id)) {
                    continue;
                }
                if (!asset_hashes.contains (item.model_id)) {
                    error = _("Furniture %u references a model that is not embedded in the project.").printf (
                        item.id);
                    return false;
                }
            }
            foreach (var opening in state.openings) {
                if (opening.model_id.length == 0
                    || ModelDefinition.is_builtin_id (opening.model_id)) {
                    continue;
                }
                if (!asset_hashes.contains (opening.model_id)) {
                    error = _("Opening %u references a model that is not embedded in the project.").printf (
                        opening.id);
                    return false;
                }
            }
            foreach (var point in state.installation_points) {
                if (point.model_id.length == 0
                    || ModelDefinition.is_builtin_id (point.model_id)) {
                    continue;
                }
                if (!asset_hashes.contains (point.model_id)) {
                    error = _("Installation point %u references a model that is not embedded in the project.").printf (
                        point.id);
                    return false;
                }
            }

            var result = new FloorPlan ();
            result.title = title;
            result.pixels_per_meter = pixels_per_meter;
            result.orientation_degrees = orientation;
            result.default_thickness = default_thickness;
            result.default_height = default_height;
            result.floor_price_per_square_meter = floor_price;
            result.wall_price_per_square_meter = wall_price;
            foreach (var material in custom_finishes) {
                result.register_custom_finish (material);
            }
            result.floor_material_id = floor_material;
            result.wall_material_id = wall_material;
            result.skirting_enabled = skirting_enabled;
            result.skirting_material_id = skirting_material;
            result.skirting_height = skirting_height;
            result.skirting_price_per_meter = skirting_price;
            result.crown_enabled = crown_enabled;
            result.crown_material_id = crown_material;
            result.crown_height = crown_height;
            result.crown_price_per_meter = crown_price;
            result.sun_hour = sun_hour;
            result.restore_state (state);

            plan = result;
            return true;
        }

        // Converts UTF-8 bytes from an archive entry to a NUL-terminated
        // Vala string.
        public static string bytes_to_string (uint8[] data)
        {
            var buffer = new uint8[data.length + 1];
            for (int index = 0; index < data.length; index++) {
                buffer[index] = data[index];
            }
            buffer[data.length] = 0;
            return (string) buffer;
        }

        public static bool is_valid_utf8 (uint8[] data)
        {
            if (data.length == 0) {
                return true;
            }
            var buffer = new uint8[data.length + 1];
            for (int index = 0; index < data.length; index++) {
                buffer[index] = data[index];
            }
            buffer[data.length] = 0;
            string text = (string) buffer;
            return text.validate ((ssize_t) data.length);
        }

        private static string furniture_kind_to_string (FurnitureKind kind)
        {
            switch (kind) {
            case FurnitureKind.POLYGON:
                return "polygon";
            case FurnitureKind.PAINTING:
                return "painting";
            case FurnitureKind.SHELF:
                return "shelf";
            default:
                return "rectangle";
            }
        }

        private static string point_kind_to_string (InstallationPointKind kind)
        {
            switch (kind) {
            case InstallationPointKind.PANEL:
                return "panel";
            case InstallationPointKind.CEILING_LAMP:
                return "ceiling_lamp";
            case InstallationPointKind.SOCKET:
                return "socket";
            case InstallationPointKind.SWITCH:
                return "switch";
            case InstallationPointKind.JUNCTION_BOX:
                return "junction_box";
            case InstallationPointKind.NETWORK_OUTLET:
                return "network_outlet";
            case InstallationPointKind.WATER_INLET:
                return "water_inlet";
            case InstallationPointKind.VALVE:
                return "valve";
            case InstallationPointKind.FAUCET:
                return "faucet";
            case InstallationPointKind.DRAIN:
                return "drain";
            case InstallationPointKind.PLUMBING_FIXTURE:
                return "plumbing_fixture";
            default:
                return "socket";
            }
        }

        private static bool parse_point_kind (string text,
            out InstallationPointKind kind)
        {
            switch (text) {
            case "panel":
                kind = InstallationPointKind.PANEL;
                return true;
            case "ceiling_lamp":
                kind = InstallationPointKind.CEILING_LAMP;
                return true;
            case "socket":
                kind = InstallationPointKind.SOCKET;
                return true;
            case "switch":
                kind = InstallationPointKind.SWITCH;
                return true;
            case "junction_box":
                kind = InstallationPointKind.JUNCTION_BOX;
                return true;
            case "network_outlet":
                kind = InstallationPointKind.NETWORK_OUTLET;
                return true;
            case "water_inlet":
                kind = InstallationPointKind.WATER_INLET;
                return true;
            case "valve":
                kind = InstallationPointKind.VALVE;
                return true;
            case "faucet":
                kind = InstallationPointKind.FAUCET;
                return true;
            case "drain":
                kind = InstallationPointKind.DRAIN;
                return true;
            case "plumbing_fixture":
                kind = InstallationPointKind.PLUMBING_FIXTURE;
                return true;
            default:
                kind = InstallationPointKind.SOCKET;
                return false;
            }
        }

        private static string point_mount_to_string (InstallationMount mount)
        {
            switch (mount) {
            case InstallationMount.CEILING:
                return "ceiling";
            case InstallationMount.FLOOR:
                return "floor";
            default:
                return "wall";
            }
        }

        private static bool parse_point_mount (string text,
            out InstallationMount mount)
        {
            switch (text) {
            case "wall":
                mount = InstallationMount.WALL;
                return true;
            case "ceiling":
                mount = InstallationMount.CEILING;
                return true;
            case "floor":
                mount = InstallationMount.FLOOR;
                return true;
            default:
                mount = InstallationMount.WALL;
                return false;
            }
        }

        private static string route_system_to_string (InstallationSystem system)
        {
            switch (system) {
            case InstallationSystem.NETWORK:
                return "network";
            case InstallationSystem.PLUMBING:
                return "plumbing";
            case InstallationSystem.DRAINAGE:
                return "drainage";
            default:
                return "electrical";
            }
        }

        private static bool parse_route_system (string text,
            out InstallationSystem system)
        {
            switch (text) {
            case "electrical":
                system = InstallationSystem.ELECTRICAL;
                return true;
            case "network":
                system = InstallationSystem.NETWORK;
                return true;
            case "plumbing":
                system = InstallationSystem.PLUMBING;
                return true;
            case "drainage":
                system = InstallationSystem.DRAINAGE;
                return true;
            default:
                system = InstallationSystem.ELECTRICAL;
                return false;
            }
        }

        private static bool read_state (Json.Object state_object,
            out PlanState state, out string error)
        {
            state = null;
            error = "";

            Json.Array nodes_array;
            if (!read_array (state_object, "nodes", out nodes_array, out error)) {
                return false;
            }
            NodeState[] nodes = new NodeState[nodes_array.get_length ()];
            var node_index = new GLib.HashTable<uint, uint> (
                direct_hash, direct_equal);
            var seen_node_ids = new GLib.HashTable<uint, bool> (
                direct_hash, direct_equal);
            for (uint index = 0; index < nodes_array.get_length (); index++) {
                Json.Object item;
                if (!array_object (nodes_array, index, "node",
                    out item, out error)) {
                    return false;
                }
                uint id = 0;
                double x = 0.0;
                double y = 0.0;
                if (!read_id (item, "id", out id, out error)
                    || !read_number (item, "x", out x, out error)
                    || !read_number (item, "y", out y, out error)) {
                    error = _("Node %u: %s").printf (index, error);
                    return false;
                }
                if (seen_node_ids.contains (id)) {
                    error = _("Duplicate node id %u.").printf (id);
                    return false;
                }
                seen_node_ids.insert (id, true);
                node_index.insert (id, index);
                nodes[index] = NodeState () { id = id, x = x, y = y };
            }

            Json.Array walls_array;
            if (!read_array (state_object, "walls", out walls_array, out error)) {
                return false;
            }
            WallState[] walls = new WallState[walls_array.get_length ()];
            var wall_index = new GLib.HashTable<uint, uint> (
                direct_hash, direct_equal);
            var seen_wall_ids = new GLib.HashTable<uint, bool> (
                direct_hash, direct_equal);
            double[] wall_lengths = new double[walls_array.get_length ()];
            double[] wall_heights = new double[walls_array.get_length ()];
            for (uint index = 0; index < walls_array.get_length (); index++) {
                Json.Object item;
                if (!array_object (walls_array, index, "wall",
                    out item, out error)) {
                    return false;
                }
                uint id = 0;
                uint start_id = 0;
                uint end_id = 0;
                double thickness = 0.0;
                double height = 0.0;
                if (!read_id (item, "id", out id, out error)
                    || !read_id (item, "start", out start_id, out error)
                    || !read_id (item, "end", out end_id, out error)
                    || !read_number (item, "thickness", out thickness, out error)
                    || !read_number (item, "height", out height, out error)) {
                    error = _("Wall %u: %s").printf (index, error);
                    return false;
                }
                if (seen_wall_ids.contains (id)) {
                    error = _("Duplicate wall id %u.").printf (id);
                    return false;
                }
                if (!node_index.contains (start_id)
                    || !node_index.contains (end_id)) {
                    error = _("Wall %u references a node that does not exist.").printf (id);
                    return false;
                }
                if (start_id == end_id) {
                    error = _("Wall %u starts and ends at the same node.").printf (id);
                    return false;
                }
                if (thickness < WallGraph.MINIMUM_THICKNESS) {
                    error = _("Wall %u is thinner than the minimum.").printf (id);
                    return false;
                }
                if (height < WallGraph.MINIMUM_HEIGHT) {
                    error = _("Wall %u is lower than the minimum.").printf (id);
                    return false;
                }
                uint start_pos = node_index.lookup (start_id);
                uint end_pos = node_index.lookup (end_id);
                double length = point_distance (nodes[start_pos].x,
                    nodes[start_pos].y, nodes[end_pos].x, nodes[end_pos].y);
                if (length < WallGraph.MINIMUM_SEGMENT_LENGTH) {
                    error = _("Wall %u is too short.").printf (id);
                    return false;
                }
                seen_wall_ids.insert (id, true);
                wall_index.insert (id, index);
                wall_lengths[index] = length;
                wall_heights[index] = height;
                walls[index] = WallState () {
                    id = id,
                    start_id = start_id,
                    end_id = end_id,
                    thickness = thickness,
                    height = height
                };
            }

            Json.Array openings_array;
            if (!read_array (state_object, "openings", out openings_array,
                out error)) {
                return false;
            }
            OpeningState[] openings = new OpeningState[openings_array.get_length ()];
            var seen_opening_ids = new GLib.HashTable<uint, bool> (
                direct_hash, direct_equal);
            uint[] opening_wall_ids = {};
            double[] opening_starts = {};
            double[] opening_ends = {};
            for (uint index = 0; index < openings_array.get_length (); index++) {
                Json.Object item;
                if (!array_object (openings_array, index, "opening",
                    out item, out error)) {
                    return false;
                }
                uint id = 0;
                uint wall_id = 0;
                string kind_text = "";
                double offset = 0.0;
                double width = 0.0;
                double height = 0.0;
                double sill = 0.0;
                string model_id = "";
                if (!read_id (item, "id", out id, out error)
                    || !read_id (item, "wall", out wall_id, out error)
                    || !read_string (item, "kind", out kind_text, out error)
                    || !read_number (item, "offset", out offset, out error)
                    || !read_number (item, "width", out width, out error)
                    || !read_number (item, "height", out height, out error)
                    || !read_number (item, "sill", out sill, out error)) {
                    error = _("Opening %u: %s").printf (index, error);
                    return false;
                }
                if (item.has_member ("model_id")
                    && !read_string (item, "model_id", out model_id, out error)) {
                    error = _("Opening %u: %s").printf (index, error);
                    return false;
                }
                if (seen_opening_ids.contains (id)) {
                    error = _("Duplicate opening id %u.").printf (id);
                    return false;
                }
                int kind;
                if (kind_text == "door") {
                    kind = (int) OpeningKind.DOOR;
                } else if (kind_text == "window") {
                    kind = (int) OpeningKind.WINDOW;
                } else {
                    error = _("Opening %u has unknown kind \"%s\".").printf (
                        id, kind_text);
                    return false;
                }
                if (!wall_index.contains (wall_id)) {
                    error = _("Opening %u references a wall that does not exist.").printf (
                        id);
                    return false;
                }
                if (width < Opening.MINIMUM_WIDTH) {
                    error = _("Opening %u is too narrow.").printf (id);
                    return false;
                }
                if (height < Opening.MINIMUM_HEIGHT) {
                    error = _("Opening %u is too low.").printf (id);
                    return false;
                }
                if (sill < Opening.MINIMUM_SILL) {
                    error = _("Opening %u has a negative sill.").printf (id);
                    return false;
                }
                if (kind == (int) OpeningKind.DOOR
                    && Math.fabs (sill) > 1e-9) {
                    error = _("Door %u must start at the floor.").printf (id);
                    return false;
                }
                uint wall_pos = wall_index.lookup (wall_id);
                double start = offset - width / 2.0;
                double end = offset + width / 2.0;
                if (start < -1e-7 || end > wall_lengths[wall_pos] + 1e-7) {
                    error = _("Opening %u does not fit along its wall.").printf (id);
                    return false;
                }
                if (sill + height > wall_heights[wall_pos] + 1e-7) {
                    error = _("Opening %u is taller than its wall.").printf (id);
                    return false;
                }
                if (model_id.length > 0
                    && !ModelDefinition.is_builtin_id (model_id)
                    && !ProjectAsset.is_valid_hash (model_id)) {
                    error = _("Opening %u has an invalid model reference.").printf (
                        id);
                    return false;
                }
                for (int previous = 0; previous < opening_wall_ids.length; previous++) {
                    if (opening_wall_ids[previous] != wall_id) {
                        continue;
                    }
                    if (start < opening_ends[previous] - 1e-7
                        && end > opening_starts[previous] + 1e-7) {
                        error = _("Opening %u overlaps another opening on the same wall.").printf (
                            id);
                        return false;
                    }
                }
                seen_opening_ids.insert (id, true);
                opening_wall_ids += wall_id;
                opening_starts += start;
                opening_ends += end;
                openings[index] = OpeningState () {
                    id = id,
                    wall_id = wall_id,
                    kind = kind,
                    offset = offset,
                    width = width,
                    height = height,
                    sill = sill,
                    model_id = model_id
                };
            }

            Json.Array columns_array;
            if (!read_array (state_object, "columns", out columns_array,
                out error)) {
                return false;
            }
            ColumnState[] columns = new ColumnState[columns_array.get_length ()];
            var seen_column_ids = new GLib.HashTable<uint, bool> (
                direct_hash, direct_equal);
            for (uint index = 0; index < columns_array.get_length (); index++) {
                Json.Object item;
                if (!array_object (columns_array, index, "column",
                    out item, out error)) {
                    return false;
                }
                uint id = 0;
                double x = 0.0;
                double y = 0.0;
                double width = 0.0;
                double depth = 0.0;
                double height = 0.0;
                if (!read_id (item, "id", out id, out error)
                    || !read_number (item, "x", out x, out error)
                    || !read_number (item, "y", out y, out error)
                    || !read_number (item, "width", out width, out error)
                    || !read_number (item, "depth", out depth, out error)
                    || !read_number (item, "height", out height, out error)) {
                    error = _("Column %u: %s").printf (index, error);
                    return false;
                }
                if (seen_column_ids.contains (id)) {
                    error = _("Duplicate column id %u.").printf (id);
                    return false;
                }
                if (width < Column.MINIMUM_SIZE || width > Column.MAXIMUM_SIZE
                    || depth < Column.MINIMUM_SIZE || depth > Column.MAXIMUM_SIZE
                    || height < Column.MINIMUM_HEIGHT
                    || height > Column.MAXIMUM_HEIGHT) {
                    error = _("Column %u has dimensions outside the supported range.").printf (
                        id);
                    return false;
                }
                seen_column_ids.insert (id, true);
                columns[index] = ColumnState () {
                    id = id,
                    x = x,
                    y = y,
                    width = width,
                    depth = depth,
                    height = height
                };
            }

            Json.Array furniture_array;
            if (!read_array (state_object, "furniture", out furniture_array,
                out error)) {
                return false;
            }
            FurnitureState[] furniture = new FurnitureState[furniture_array.get_length ()];
            var seen_furniture_ids = new GLib.HashTable<uint, bool> (
                direct_hash, direct_equal);
            for (uint index = 0; index < furniture_array.get_length (); index++) {
                Json.Object item;
                if (!array_object (furniture_array, index, "furniture",
                    out item, out error)) {
                    return false;
                }
                uint id = 0;
                string kind_text = "";
                double x = 0.0;
                double y = 0.0;
                double width = 0.0;
                double depth = 0.0;
                double rotation = 0.0;
                double price = 0.0;
                string model_id = "";
                if (!read_id (item, "id", out id, out error)
                    || !read_string (item, "kind", out kind_text, out error)
                    || !read_number (item, "x", out x, out error)
                    || !read_number (item, "y", out y, out error)
                    || !read_number (item, "width", out width, out error)
                    || !read_number (item, "depth", out depth, out error)
                    || !read_number (item, "rotation", out rotation, out error)
                    || !read_number (item, "price", out price, out error)) {
                    error = _("Furniture %u: %s").printf (index, error);
                    return false;
                }
                if (item.has_member ("model_id")
                    && !read_string (item, "model_id", out model_id,
                        out error)) {
                    error = _("Furniture %u: %s").printf (index, error);
                    return false;
                }
                if (seen_furniture_ids.contains (id)) {
                    error = _("Duplicate furniture id %u.").printf (id);
                    return false;
                }
                int kind;
                if (kind_text == "rectangle") {
                    kind = (int) FurnitureKind.RECTANGLE;
                } else if (kind_text == "polygon") {
                    kind = (int) FurnitureKind.POLYGON;
                } else if (kind_text == "painting") {
                    kind = (int) FurnitureKind.PAINTING;
                } else if (kind_text == "shelf") {
                    kind = (int) FurnitureKind.SHELF;
                } else {
                    error = _("Furniture %u has unknown kind \"%s\".").printf (
                        id, kind_text);
                    return false;
                }
                if (width < Furniture.MINIMUM_SIZE
                    || width > Furniture.MAXIMUM_SIZE
                    || depth < Furniture.MINIMUM_SIZE
                    || depth > Furniture.MAXIMUM_SIZE) {
                    error = _("Furniture %u has dimensions outside the supported range.").printf (
                        id);
                    return false;
                }
                if (price < 0.0) {
                    error = _("Furniture %u has a negative price.").printf (id);
                    return false;
                }
                if (model_id.length > 0
                    && !ModelDefinition.is_builtin_id (model_id)
                    && !ProjectAsset.is_valid_hash (model_id)) {
                    error = _("Furniture %u has an invalid model reference.").printf (
                        id);
                    return false;
                }
                seen_furniture_ids.insert (id, true);
                furniture[index] = FurnitureState () {
                    id = id,
                    kind = kind,
                    x = x,
                    y = y,
                    width = width,
                    depth = depth,
                    rotation_degrees = rotation,
                    price = price,
                    model_id = model_id
                };
            }

            InstallationPointState[] installation_points = {};
            if (state_object.has_member ("installation_points")) {
                Json.Array points_array;
                if (!read_array (state_object, "installation_points",
                    out points_array, out error)) {
                    return false;
                }
                installation_points =
                    new InstallationPointState[points_array.get_length ()];
                var seen_point_ids = new GLib.HashTable<uint, bool> (
                    direct_hash, direct_equal);
                for (uint index = 0; index < points_array.get_length (); index++) {
                    Json.Object item;
                    if (!array_object (points_array, index, "point",
                        out item, out error)) {
                        return false;
                    }
                    uint id = 0;
                    string kind_text = "";
                    string mount_text = "";
                    double x = 0.0;
                    double y = 0.0;
                    double height = 0.0;
                    double price = 0.0;
                    string model_id = "";
                    if (!read_id (item, "id", out id, out error)
                        || !read_string (item, "kind", out kind_text, out error)
                        || !read_string (item, "mount", out mount_text, out error)
                        || !read_number (item, "x", out x, out error)
                        || !read_number (item, "y", out y, out error)
                        || !read_number (item, "height", out height, out error)
                        || !read_number (item, "price", out price, out error)) {
                        error = _("Installation point %u: %s").printf (
                            index, error);
                        return false;
                    }
                    if (item.has_member ("model_id")
                        && !read_string (item, "model_id", out model_id,
                            out error)) {
                        error = _("Installation point %u: %s").printf (
                            index, error);
                        return false;
                    }
                    if (seen_point_ids.contains (id)) {
                        error = _("Duplicate installation point id %u.").printf (id);
                        return false;
                    }
                    InstallationPointKind kind;
                    if (!parse_point_kind (kind_text, out kind)) {
                        error = _("Installation point %u has unknown kind \"%s\".").printf (
                            id, kind_text);
                        return false;
                    }
                    InstallationMount mount;
                    if (!parse_point_mount (mount_text, out mount)) {
                        error = _("Installation point %u has unknown mount \"%s\".").printf (
                            id, mount_text);
                        return false;
                    }
                    if (height < InstallationPoint.MINIMUM_HEIGHT
                        || height > InstallationPoint.MAXIMUM_HEIGHT) {
                        error = _("Installation point %u has a height outside the supported range.").printf (
                            id);
                        return false;
                    }
                    if (price < 0.0) {
                        error = _("Installation point %u has a negative price.").printf (
                            id);
                        return false;
                    }
                    if (model_id.length > 0
                        && !ModelDefinition.is_builtin_id (model_id)
                        && !ProjectAsset.is_valid_hash (model_id)) {
                        error = _("Installation point %u has an invalid model reference.").printf (
                            id);
                        return false;
                    }
                    seen_point_ids.insert (id, true);
                    installation_points[index] = InstallationPointState () {
                        id = id,
                        kind = (int) kind,
                        mount = (int) mount,
                        x = x,
                        y = y,
                        height = height,
                        price = price,
                        model_id = model_id
                    };
                }
            }

            InstallationRouteState[] installation_routes = {};
            if (state_object.has_member ("installation_routes")) {
                Json.Array routes_array;
                if (!read_array (state_object, "installation_routes",
                    out routes_array, out error)) {
                    return false;
                }
                installation_routes =
                    new InstallationRouteState[routes_array.get_length ()];
                var seen_route_ids = new GLib.HashTable<uint, bool> (
                    direct_hash, direct_equal);
                for (uint index = 0; index < routes_array.get_length (); index++) {
                    Json.Object item;
                    if (!array_object (routes_array, index, "route",
                        out item, out error)) {
                        return false;
                    }
                    uint id = 0;
                    string system_text = "";
                    double radius = 0.0;
                    double price_per_meter = 0.0;
                    if (!read_id (item, "id", out id, out error)
                        || !read_string (item, "system", out system_text, out error)
                        || !read_number (item, "radius", out radius, out error)
                        || !read_number (item, "price_per_meter",
                            out price_per_meter, out error)) {
                        error = _("Installation route %u: %s").printf (
                            index, error);
                        return false;
                    }
                    if (seen_route_ids.contains (id)) {
                        error = _("Duplicate installation route id %u.").printf (id);
                        return false;
                    }
                    InstallationSystem system;
                    if (!parse_route_system (system_text, out system)) {
                        error = _("Installation route %u has unknown system \"%s\".").printf (
                            id, system_text);
                        return false;
                    }
                    if (radius < InstallationRoute.MINIMUM_RADIUS
                        || radius > InstallationRoute.MAXIMUM_RADIUS) {
                        error = _("Installation route %u has a radius outside the supported range.").printf (
                            id);
                        return false;
                    }
                    if (price_per_meter < 0.0) {
                        error = _("Installation route %u has a negative price.").printf (
                            id);
                        return false;
                    }
                    Json.Array vertices_array;
                    if (!read_array (item, "vertices", out vertices_array,
                        out error)) {
                        error = _("Installation route %u: %s").printf (id, error);
                        return false;
                    }
                    if (vertices_array.get_length ()
                        < InstallationRoute.MINIMUM_VERTICES) {
                        error = _("Installation route %u needs at least two vertices.").printf (
                            id);
                        return false;
                    }
                    InstallationVertex[] vertices =
                        new InstallationVertex[vertices_array.get_length ()];
                    for (uint vertex_index = 0;
                        vertex_index < vertices_array.get_length ();
                        vertex_index++) {
                        Json.Object vertex_object;
                        if (!array_object (vertices_array, vertex_index,
                            "route vertex", out vertex_object, out error)) {
                            return false;
                        }
                        double x = 0.0;
                        double y = 0.0;
                        double height = 0.0;
                        if (!read_number (vertex_object, "x", out x, out error)
                            || !read_number (vertex_object, "y", out y, out error)
                            || !read_number (vertex_object, "height",
                                out height, out error)) {
                            error = _("Installation route %u vertex %u: %s").printf (
                                id, vertex_index, error);
                            return false;
                        }
                        if (height < InstallationPoint.MINIMUM_HEIGHT
                            || height > InstallationPoint.MAXIMUM_HEIGHT) {
                            error = _("Installation route %u has a vertex height outside the supported range.").printf (
                                id);
                            return false;
                        }
                        vertices[vertex_index] = InstallationVertex () {
                            x = x,
                            y = y,
                            height = height
                        };
                    }
                    seen_route_ids.insert (id, true);
                    installation_routes[index] = InstallationRouteState () {
                        id = id,
                        system = (int) system,
                        radius = radius,
                        price_per_meter = price_per_meter,
                        vertices = vertices
                    };
                }
            }

            uint max_node = 0;
            uint max_wall = 0;
            uint max_opening = 0;
            uint max_column = 0;
            uint max_furniture = 0;
            uint max_point = 0;
            uint max_route = 0;
            foreach (var node in nodes) {
                max_node = uint.max (max_node, node.id);
            }
            foreach (var wall in walls) {
                max_wall = uint.max (max_wall, wall.id);
            }
            foreach (var opening in openings) {
                max_opening = uint.max (max_opening, opening.id);
            }
            foreach (var column in columns) {
                max_column = uint.max (max_column, column.id);
            }
            foreach (var item in furniture) {
                max_furniture = uint.max (max_furniture, item.id);
            }
            foreach (var point in installation_points) {
                max_point = uint.max (max_point, point.id);
            }
            foreach (var route in installation_routes) {
                max_route = uint.max (max_route, route.id);
            }

            uint next_node = max_node + 1;
            uint next_wall = max_wall + 1;
            uint next_opening = max_opening + 1;
            uint next_column = max_column + 1;
            uint next_furniture = max_furniture + 1;
            uint next_point = max_point + 1;
            uint next_route = max_route + 1;

            if (state_object.has_member ("next_ids")) {
                Json.Object next_object;
                if (!read_object (state_object, "next_ids",
                    out next_object, out error)) {
                    return false;
                }
                if (next_object.has_member ("node")
                    && (!read_id (next_object, "node", out next_node, out error))) {
                    return false;
                }
                if (next_object.has_member ("wall")
                    && (!read_id (next_object, "wall", out next_wall, out error))) {
                    return false;
                }
                if (next_object.has_member ("opening")
                    && (!read_id (next_object, "opening", out next_opening, out error))) {
                    return false;
                }
                if (next_object.has_member ("column")
                    && (!read_id (next_object, "column", out next_column, out error))) {
                    return false;
                }
                if (next_object.has_member ("furniture")
                    && (!read_id (next_object, "furniture", out next_furniture, out error))) {
                    return false;
                }
                if (next_object.has_member ("installation_point")
                    && (!read_id (next_object, "installation_point",
                        out next_point, out error))) {
                    return false;
                }
                if (next_object.has_member ("installation_route")
                    && (!read_id (next_object, "installation_route",
                        out next_route, out error))) {
                    return false;
                }
            }

            state = new PlanState (nodes, walls, openings, columns, furniture);
            state.installation_points = installation_points;
            state.installation_routes = installation_routes;
            state.next_node_id = uint.max (next_node, max_node + 1);
            state.next_wall_id = uint.max (next_wall, max_wall + 1);
            state.next_opening_id = uint.max (next_opening, max_opening + 1);
            state.next_column_id = uint.max (next_column, max_column + 1);
            state.next_furniture_id = uint.max (next_furniture,
                max_furniture + 1);
            state.next_installation_point_id = uint.max (next_point,
                max_point + 1);
            state.next_installation_route_id = uint.max (next_route,
                max_route + 1);
            return true;
        }

        private static bool read_custom_finishes (Json.Object plan_object,
            out FinishMaterial[] materials, out string error)
        {
            materials = {};
            error = "";
            if (!plan_object.has_member ("custom_finishes")) {
                return true;
            }
            Json.Array array;
            if (!read_array (plan_object, "custom_finishes", out array,
                out error)) {
                return false;
            }
            var parsed = new GLib.GenericArray<FinishMaterial> ();
            var seen = new GLib.HashTable<string, bool> (str_hash, str_equal);
            for (uint index = 0; index < array.get_length (); index++) {
                Json.Object item;
                if (!array_object (array, index, "custom finish", out item,
                    out error)) {
                    return false;
                }
                string id = "";
                string name = "";
                string category_text = "";
                string pattern_text = "";
                double red = 0.0;
                double green = 0.0;
                double blue = 0.0;
                double price = 0.0;
                if (!read_string (item, "id", out id, out error)
                    || !read_string (item, "name", out name, out error)
                    || !read_string (item, "category", out category_text,
                        out error)
                    || !read_string (item, "pattern", out pattern_text,
                        out error)
                    || !read_number (item, "red", out red, out error)
                    || !read_number (item, "green", out green, out error)
                    || !read_number (item, "blue", out blue, out error)
                    || !read_number (item, "price_per_unit", out price,
                        out error)) {
                    error = _("Custom finish %u: %s").printf (index, error);
                    return false;
                }
                if (!ProjectAsset.is_valid_hash (id)) {
                    error = _("Custom finish %u has an invalid id.").printf (index);
                    return false;
                }
                if (seen.contains (id)) {
                    error = _("Duplicate custom finish %s.").printf (id);
                    return false;
                }
                FinishCategory category;
                FinishPattern pattern;
                if (!FinishDefinition.parse_category (category_text,
                    out category)) {
                    error = _("Custom finish %u has an unknown category.").printf (
                        index);
                    return false;
                }
                if (!FinishDefinition.parse_pattern (pattern_text,
                    out pattern)) {
                    error = _("Custom finish %u has an unknown pattern.").printf (
                        index);
                    return false;
                }
                if (name.strip ().length == 0 || name.length > 120) {
                    error = _("Custom finish %u has an invalid name.").printf (index);
                    return false;
                }
                if (red < 0.0 || red > 1.0 || green < 0.0 || green > 1.0
                    || blue < 0.0 || blue > 1.0) {
                    error = _("Custom finish %u has a color outside the 0..1 range.").printf (
                        index);
                    return false;
                }
                if (price < 0.0) {
                    error = _("Custom finish %u has a negative price.").printf (index);
                    return false;
                }
                seen.insert (id, true);
                parsed.add (new FinishMaterial (id, category,
                    (float) red, (float) green, (float) blue, pattern,
                    price, name));
            }
            materials = new FinishMaterial[parsed.length];
            for (uint index = 0; index < parsed.length; index++) {
                materials[index] = parsed[index];
            }
            return true;
        }

        private static bool is_known_finish (string id,
            FinishCategory category, FinishMaterial[] custom)
        {
            if (FinishCatalog.is_valid_for (id, category)) {
                return true;
            }
            foreach (var material in custom) {
                if (material.id == id) {
                    return material.category == category;
                }
            }
            return false;
        }

        private static bool read_assets (Json.Object root,
            out ProjectAssetRef[] asset_refs, out string error)
        {
            asset_refs = {};
            error = "";
            Json.Array array;
            if (!read_array (root, "assets", out array, out error)) {
                return false;
            }
            ProjectAssetRef[] refs = {};
            var seen = new GLib.HashTable<string, bool> (str_hash, str_equal);
            for (uint index = 0; index < array.get_length (); index++) {
                Json.Object item;
                if (!array_object (array, index, "asset", out item, out error)) {
                    return false;
                }
                string hash = "";
                string name = "";
                int64 size = 0;
                if (!read_string (item, "hash", out hash, out error)
                    || !read_string (item, "name", out name, out error)
                    || !read_int (item, "size", out size, out error)) {
                    error = _("Asset %u: %s").printf (index, error);
                    return false;
                }
                if (!ProjectAsset.is_valid_hash (hash)) {
                    error = _("Asset %u has an invalid SHA-256 hash.").printf (index);
                    return false;
                }
                if (name.length == 0) {
                    error = _("Asset %u has an empty name.").printf (index);
                    return false;
                }
                if (size < 0) {
                    error = _("Asset %u has a negative size.").printf (index);
                    return false;
                }
                if (seen.contains (hash)) {
                    error = _("Duplicate asset %s in the manifest.").printf (hash);
                    return false;
                }
                seen.insert (hash, true);
                refs += new ProjectAssetRef (hash, name, (uint64) size);
            }
            asset_refs = refs;
            return true;
        }

        private static bool read_string (Json.Object obj, string name,
            out string value, out string error)
        {
            value = "";
            error = "";
            if (!obj.has_member (name)) {
                error = _("Missing field \"%s\".").printf (name);
                return false;
            }
            var node = obj.get_member (name);
            if (node == null || node.get_node_type () != Json.NodeType.VALUE
                || node.get_value_type () != typeof (string)) {
                error = _("Field \"%s\" must be a string.").printf (name);
                return false;
            }
            value = node.get_string ();
            return true;
        }

        private static bool read_bool (Json.Object obj, string name,
            out bool value, out string error)
        {
            value = false;
            error = "";
            if (!obj.has_member (name)) {
                error = _("Missing field \"%s\".").printf (name);
                return false;
            }
            var node = obj.get_member (name);
            if (node == null || node.get_node_type () != Json.NodeType.VALUE
                || node.get_value_type () != typeof (bool)) {
                error = _("Field \"%s\" must be a boolean.").printf (name);
                return false;
            }
            value = node.get_boolean ();
            return true;
        }

        private static bool read_int (Json.Object obj, string name,
            out int64 value, out string error)
        {
            value = 0;
            error = "";
            if (!obj.has_member (name)) {
                error = _("Missing field \"%s\".").printf (name);
                return false;
            }
            var node = obj.get_member (name);
            if (node == null || node.get_node_type () != Json.NodeType.VALUE
                || node.get_value_type () != typeof (int64)) {
                error = _("Field \"%s\" must be an integer.").printf (name);
                return false;
            }
            value = node.get_int ();
            return true;
        }

        private static bool read_id (Json.Object obj, string name,
            out uint value, out string error)
        {
            value = 0;
            error = "";
            int64 raw;
            if (!read_int (obj, name, out raw, out error)) {
                return false;
            }
            if (raw <= 0 || raw > (int64) uint32.MAX) {
                error = _("Field \"%s\" must be a positive id.").printf (name);
                return false;
            }
            value = (uint) raw;
            return true;
        }

        private static bool read_number (Json.Object obj, string name,
            out double value, out string error)
        {
            value = 0.0;
            error = "";
            if (!obj.has_member (name)) {
                error = _("Missing field \"%s\".").printf (name);
                return false;
            }
            var node = obj.get_member (name);
            if (node == null || node.get_node_type () != Json.NodeType.VALUE) {
                error = _("Field \"%s\" must be a number.").printf (name);
                return false;
            }
            var value_type = node.get_value_type ();
            if (value_type == typeof (int64)) {
                value = (double) node.get_int ();
            } else if (value_type == typeof (double)) {
                value = node.get_double ();
            } else {
                error = _("Field \"%s\" must be a number.").printf (name);
                return false;
            }
            if (!value.is_finite ()) {
                error = _("Field \"%s\" must be a finite number.").printf (name);
                return false;
            }
            return true;
        }

        private static bool read_object (Json.Object obj, string name,
            out Json.Object value, out string error)
        {
            value = null;
            error = "";
            if (!obj.has_member (name)) {
                error = _("Missing field \"%s\".").printf (name);
                return false;
            }
            var node = obj.get_member (name);
            if (node == null || node.get_node_type () != Json.NodeType.OBJECT) {
                error = _("Field \"%s\" must be an object.").printf (name);
                return false;
            }
            value = node.get_object ();
            if (value == null) {
                error = _("Field \"%s\" must be an object.").printf (name);
                return false;
            }
            return true;
        }

        private static bool read_array (Json.Object obj, string name,
            out Json.Array value, out string error)
        {
            value = null;
            error = "";
            if (!obj.has_member (name)) {
                error = _("Missing field \"%s\".").printf (name);
                return false;
            }
            var node = obj.get_member (name);
            if (node == null || node.get_node_type () != Json.NodeType.ARRAY) {
                error = _("Field \"%s\" must be an array.").printf (name);
                return false;
            }
            value = node.get_array ();
            if (value == null) {
                error = _("Field \"%s\" must be an array.").printf (name);
                return false;
            }
            return true;
        }

        private static bool array_object (Json.Array array, uint index,
            string kind, out Json.Object value, out string error)
        {
            value = null;
            error = "";
            var node = array.get_element (index);
            if (node.get_node_type () != Json.NodeType.OBJECT) {
                error = _("Each %s must be an object.").printf (kind);
                return false;
            }
            value = node.get_object ();
            if (value == null) {
                error = _("Each %s must be an object.").printf (kind);
                return false;
            }
            return true;
        }

        private static double point_distance (double x1, double y1,
            double x2, double y2)
        {
            double dx = x2 - x1;
            double dy = y2 - y1;
            return Math.sqrt (dx * dx + dy * dy);
        }
    }
}
