using Planly.AssetImport;
using Planly.Geometry;

namespace Planly.Domain {

    // Kind of object an imported OBJ model represents. The category selects
    // where the model can be used: furniture in the plan, device models on
    // installation points, and door or window models on wall openings.
    public enum ModelCategory
    {
        FURNITURE = 0,
        SOCKET = 1,
        SWITCH = 2,
        FAUCET = 3,
        WINDOW = 4,
        DOOR = 5
    }

    // One imported 3D model travelling as a self-describing asset. The OBJ
    // source and every referenced MTL file are embedded in a small JSON
    // payload whose SHA-256 is the asset identity. Derived geometry metrics
    // (bounds and a normalized top-view footprint) are recomputed from the
    // source, which keeps them out of the manifest and makes the library
    // format compact and deterministic.
    public class ModelDefinition : Object
    {

        public const string PAYLOAD_FORMAT = "planly-model";
        public const int PAYLOAD_VERSION = 1;
        public const string BUILTIN_STOOL_ID = "builtin:stool";

        public string hash { get; private set; default = ""; }
        public string name { get; private set; default = ""; }
        public ModelCategory category { get; private set; default = ModelCategory.FURNITURE; }
        public double price { get; private set; default = 0.0; }

        public double width { get; private set; default = 0.05; }
        public double depth { get; private set; default = 0.05; }
        public double height { get; private set; default = 0.05; }

        public Geometry.Vec3 model_min { get; private set; default = Geometry.Vec3.zero (); }
        public Geometry.Vec3 model_max { get; private set; default = Geometry.Vec3.zero (); }

        // Normalized top-view convex hull in model space: X and Z become
        // plan X and Y, centered on the origin, in [-0.5, 0.5] per axis.
        public PlanPoint[] footprint { get; private set; default = {}; }

        private string obj_source = "";
        private GLib.HashTable<string, string> materials =
            new GLib.HashTable<string, string> (str_hash, str_equal);
        private uint8[] payload_cache = {};
        private ObjModel? parsed_cache = null;

        private ModelDefinition ()
        {
        }

        public bool is_installation_model {
            get {
                return category == ModelCategory.SOCKET
                    || category == ModelCategory.SWITCH
                    || category == ModelCategory.FAUCET;
            }
        }

        public bool is_opening_model {
            get {
                return category == ModelCategory.WINDOW
                    || category == ModelCategory.DOOR;
            }
        }

        public static string category_key (ModelCategory category)
        {
            switch (category) {
            case ModelCategory.SOCKET:
                return "socket";
            case ModelCategory.SWITCH:
                return "switch";
            case ModelCategory.FAUCET:
                return "faucet";
            case ModelCategory.WINDOW:
                return "window";
            case ModelCategory.DOOR:
                return "door";
            default:
                return "furniture";
            }
        }

        public static bool parse_category (string text, out ModelCategory category)
        {
            switch (text) {
            case "furniture":
                category = ModelCategory.FURNITURE;
                return true;
            case "socket":
                category = ModelCategory.SOCKET;
                return true;
            case "switch":
                category = ModelCategory.SWITCH;
                return true;
            case "faucet":
                category = ModelCategory.FAUCET;
                return true;
            case "window":
                category = ModelCategory.WINDOW;
                return true;
            case "door":
                category = ModelCategory.DOOR;
                return true;
            default:
                category = ModelCategory.FURNITURE;
                return false;
            }
        }

        public static string category_label (ModelCategory category)
        {
            switch (category) {
            case ModelCategory.SOCKET:
                return _("Socket");
            case ModelCategory.SWITCH:
                return _("Switch");
            case ModelCategory.FAUCET:
                return _("Faucet");
            case ModelCategory.WINDOW:
                return _("Window");
            case ModelCategory.DOOR:
                return _("Door");
            default:
                return _("Furniture");
            }
        }

        public static ModelCategory category_for_point (InstallationPointKind kind)
        {
            switch (kind) {
            case InstallationPointKind.SOCKET:
                return ModelCategory.SOCKET;
            case InstallationPointKind.SWITCH:
                return ModelCategory.SWITCH;
            case InstallationPointKind.FAUCET:
                return ModelCategory.FAUCET;
            default:
                return ModelCategory.FURNITURE;
            }
        }

        public static ModelCategory category_for_opening (OpeningKind kind)
        {
            return kind == OpeningKind.DOOR ? ModelCategory.DOOR
                : ModelCategory.WINDOW;
        }

        public static bool point_accepts_model (InstallationPointKind kind,
            ModelCategory category)
        {
            return (kind == InstallationPointKind.SOCKET
                    && category == ModelCategory.SOCKET)
                || (kind == InstallationPointKind.SWITCH
                    && category == ModelCategory.SWITCH)
                || (kind == InstallationPointKind.FAUCET
                    && category == ModelCategory.FAUCET);
        }

        public string[] material_names ()
        {
            var names = new GLib.GenericArray<string> ();
            foreach (var key in materials.get_keys ()) {
                names.add (key);
            }
            names.sort ((a, b) => strcmp (a, b));
            string[] result = new string[names.length];
            for (uint index = 0; index < names.length; index++) {
                result[index] = names[index];
            }
            return result;
        }

        public string? material_text (string file_name)
        {
            return materials.lookup (file_name);
        }

        public ObjModel? parse_model (out string? error)
        {
            error = null;
            if (parsed_cache != null) {
                return parsed_cache;
            }
            var model = ObjModel.parse_with_materials (obj_source, materials,
                out error);
            if (model != null) {
                parsed_cache = model;
            }
            return model;
        }

        // Loads the bundled sample model. Built-in models travel in the
        // application resources and therefore never need to be embedded in
        // a project file.
        public static ModelDefinition? from_builtin (string id,
            out string? error)
        {
            error = null;
            if (id == BUILTIN_STOOL_ID) {
                GLib.Bytes? obj_bytes = null;
                GLib.Bytes? mtl_bytes = null;
                try {
                    obj_bytes = GLib.resources_lookup_data (
                        "/io/github/dprietob/planly/models/stool.obj",
                        GLib.ResourceLookupFlags.NONE);
                    mtl_bytes = GLib.resources_lookup_data (
                        "/io/github/dprietob/planly/models/stool.mtl",
                        GLib.ResourceLookupFlags.NONE);
                } catch (GLib.Error resource_error) {
                    error = _("The bundled model could not be loaded.");
                    return null;
                }
                var materials = new GLib.HashTable<string, string> (
                    str_hash, str_equal);
                materials.insert ("stool.mtl",
                    bytes_to_string (mtl_bytes.get_data ()));
                return from_obj ("Stool", ModelCategory.FURNITURE, 25.0,
                    bytes_to_string (obj_bytes.get_data ()), materials,
                    out error);
            }
            error = _("The built-in model \"%s\" does not exist.").printf (id);
            return null;
        }

        public static bool is_builtin_id (string id)
        {
            return id == BUILTIN_STOOL_ID;
        }

        private static string bytes_to_string (uint8[] data)
        {
            var buffer = new uint8[data.length + 1];
            for (int index = 0; index < data.length; index++) {
                buffer[index] = data[index];
            }
            buffer[data.length] = 0;
            return (string) buffer;
        }

        public uint8[] to_payload ()
        {
            uint8[] copy = new uint8[payload_cache.length];
            for (int index = 0; index < payload_cache.length; index++) {
                copy[index] = payload_cache[index];
            }
            return copy;
        }

        public static ModelDefinition? from_obj (string name,
            ModelCategory category, double price, string obj_source,
            GLib.HashTable<string, string>? material_sources,
            out string? error)
        {
            error = null;
            string trimmed_name = name.strip ();
            if (trimmed_name.length == 0) {
                error = _("The model needs a name.");
                return null;
            }
            if ((int) category < (int) ModelCategory.FURNITURE
                || (int) category > (int) ModelCategory.DOOR) {
                error = _("The model category is not supported.");
                return null;
            }
            if (price != price || price < 0.0 || price > 1000000000.0) {
                error = _("The model price must be a non-negative number.");
                return null;
            }
            if (obj_source.strip ().length == 0) {
                error = _("The OBJ file is empty.");
                return null;
            }

            var definition = new ModelDefinition ();
            definition.name = trimmed_name;
            definition.category = category;
            definition.price = price;
            definition.obj_source = obj_source;
            if (material_sources != null) {
                foreach (var key in material_sources.get_keys ()) {
                    if (key == null || key.length == 0) {
                        continue;
                    }
                    string? text = material_sources.lookup (key);
                    if (text != null) {
                        definition.materials.insert (key, text);
                    }
                }
            }
            if (!definition.compute_geometry (out error)) {
                return null;
            }
            definition.payload_cache = definition.encode_payload ();
            definition.hash = ProjectHash.sha256_hex (definition.payload_cache);
            return definition;
        }

        // Reads an OBJ file and embeds every existing MTL file referenced by
        // its mtllib lines, so the resulting asset is self-contained.
        public static ModelDefinition? from_file (string path,
            string? display_name, ModelCategory category, double price,
            out string? error)
        {
            error = null;
            string obj_source;
            try {
                if (!FileUtils.get_contents (path, out obj_source)) {
                    error = _("Could not read the model file.");
                    return null;
                }
            } catch (FileError file_error) {
                error = _("Could not read the model file: %s").printf (
                    file_error.message);
                return null;
            }

            var material_sources = new GLib.HashTable<string, string> (
                str_hash, str_equal);
            string directory = Path.get_dirname (path);
            foreach (var file_name in collect_mtllib_names (obj_source)) {
                if (material_sources.contains (file_name)) {
                    continue;
                }
                string material_path = Path.build_filename (directory,
                    file_name);
                if (!FileUtils.test (material_path, FileTest.EXISTS)) {
                    continue;
                }
                try {
                    string text;
                    if (FileUtils.get_contents (material_path, out text)) {
                        material_sources.insert (file_name, text);
                    }
                } catch (FileError material_error) {
                    // A missing or unreadable companion MTL is ignored like
                    // the standalone parser does: the model still imports
                    // with its fallback diffuse colour.
                }
            }

            string name = display_name != null ? display_name.strip () : "";
            if (name.length == 0) {
                name = Path.get_basename (path);
                if (name.down ().has_suffix (".obj")) {
                    name = name.substring (0, name.length - 4);
                }
            }
            return from_obj (name, category, price, obj_source,
                material_sources, out error);
        }

        public static ModelDefinition? from_payload (uint8[] data,
            out string? error)
        {
            error = null;
            if (data.length == 0) {
                error = _("The model asset is empty.");
                return null;
            }

            var parser = new Json.Parser ();
            try {
                parser.load_from_data (payload_to_string (data));
            } catch (GLib.Error parse_error) {
                error = _("The model asset is not valid JSON: %s").printf (
                    parse_error.message);
                return null;
            }
            var root_node = parser.get_root ();
            if (root_node == null
                || root_node.get_node_type () != Json.NodeType.OBJECT) {
                error = _("The model asset is not a JSON object.");
                return null;
            }
            var root = root_node.get_object ();

            string format = "";
            if (!payload_string (root, "format", out format)
                || format != PAYLOAD_FORMAT) {
                error = _("The model asset has an unknown format.");
                return null;
            }
            double version = 0.0;
            if (!payload_number (root, "format_version", out version)
                || Math.fabs (version - PAYLOAD_VERSION) > 1e-9) {
                error = _("The model asset has an unsupported format version.");
                return null;
            }
            string name = "";
            string category_text = "";
            string obj_source = "";
            double price = 0.0;
            if (!payload_string (root, "name", out name)
                || !payload_string (root, "category", out category_text)
                || !payload_number (root, "price", out price)
                || !payload_string (root, "obj", out obj_source)) {
                error = _("The model asset is missing required fields.");
                return null;
            }
            ModelCategory category;
            if (!parse_category (category_text, out category)) {
                error = _("The model asset has an unknown category.");
                return null;
            }

            var material_sources = new GLib.HashTable<string, string> (
                str_hash, str_equal);
            if (root.has_member ("materials")) {
                var materials_node = root.get_member ("materials");
                if (materials_node == null
                    || materials_node.get_node_type () != Json.NodeType.OBJECT) {
                    error = _("The model asset materials must be an object.");
                    return null;
                }
                var materials_object = materials_node.get_object ();
                foreach (var key in materials_object.get_members ()) {
                    var value_node = materials_object.get_member (key);
                    if (value_node == null
                        || value_node.get_node_type () != Json.NodeType.VALUE
                        || value_node.get_value_type () != typeof (string)) {
                        error = _("The model asset materials must be strings.");
                        return null;
                    }
                    material_sources.insert (key, value_node.get_string ());
                }
            }

            var definition = from_obj (name, category, price, obj_source,
                material_sources, out error);
            if (definition == null) {
                return null;
            }
            definition.payload_cache = new uint8[data.length];
            for (int index = 0; index < data.length; index++) {
                definition.payload_cache[index] = data[index];
            }
            definition.hash = ProjectHash.sha256_hex (definition.payload_cache);
            return definition;
        }

        private uint8[] encode_payload ()
        {
            var builder = new Json.Builder ();
            builder.begin_object ();
            builder.set_member_name ("format");
            builder.add_string_value (PAYLOAD_FORMAT);
            builder.set_member_name ("format_version");
            builder.add_int_value (PAYLOAD_VERSION);
            builder.set_member_name ("name");
            builder.add_string_value (name);
            builder.set_member_name ("category");
            builder.add_string_value (category_key (category));
            builder.set_member_name ("price");
            builder.add_double_value (price);
            builder.set_member_name ("obj");
            builder.add_string_value (obj_source);
            builder.set_member_name ("materials");
            builder.begin_object ();
            foreach (var material_name in material_names ()) {
                builder.set_member_name (material_name);
                builder.add_string_value (materials.lookup (material_name) ?? "");
            }
            builder.end_object ();
            builder.end_object ();

            var generator = new Json.Generator ();
            generator.set_root (builder.get_root ());
            generator.set_pretty (false);
            size_t length;
            string text = generator.to_data (out length);
            uint8[] bytes = new uint8[length];
            for (int index = 0; index < (int) length; index++) {
                bytes[index] = (uint8) text[index];
            }
            return bytes;
        }

        private static string payload_to_string (uint8[] data)
        {
            var buffer = new uint8[data.length + 1];
            for (int index = 0; index < data.length; index++) {
                buffer[index] = data[index];
            }
            buffer[data.length] = 0;
            return (string) buffer;
        }

        private bool compute_geometry (out string? error)
        {
            error = null;
            var model = ObjModel.parse_with_materials (obj_source, materials,
                out error);
            if (model == null || model.is_empty) {
                if (error == null) {
                    error = _("The model does not contain any faces.");
                }
                return false;
            }
            Vec3 minimum;
            Vec3 maximum;
            model.bounds (out minimum, out maximum);
            model_min = minimum;
            model_max = maximum;

            double raw_width = maximum.x - minimum.x;
            double raw_depth = maximum.z - minimum.z;
            double raw_height = maximum.y - minimum.y;
            width = raw_width > 1e-4 ? raw_width : 0.05;
            depth = raw_depth > 1e-4 ? raw_depth : 0.05;
            height = raw_height > 1e-4 ? raw_height : 0.05;

            var hull = convex_hull_xz (model);
            bool usable_hull = hull.length >= 3
                && raw_width > 1e-4 && raw_depth > 1e-4;
            if (usable_hull) {
                PlanPoint[] normalized = new PlanPoint[hull.length];
                for (int index = 0; index < hull.length; index++) {
                    normalized[index] = {
                        (hull[index].x - minimum.x) / raw_width - 0.5,
                        (hull[index].y - minimum.z) / raw_depth - 0.5
                    };
                }
                footprint = normalized;
            } else {
                footprint = {
                    { -0.5, -0.5 },
                    { 0.5, -0.5 },
                    { 0.5, 0.5 },
                    { -0.5, 0.5 }
                };
            }
            return true;
        }

        private static string[] collect_mtllib_names (string obj_source)
        {
            string[] names = {};
            foreach (var raw_line in obj_source.split ("\n")) {
                string line = raw_line.replace ("\t", " ").strip ();
                if (line.length == 0 || line.has_prefix ("#")) {
                    continue;
                }
                var tokens = line.split (" ");
                string first = "";
                var cleaned = new GLib.GenericArray<string> ();
                foreach (var token in tokens) {
                    if (token.length == 0) {
                        continue;
                    }
                    if (first.length == 0) {
                        first = token;
                    } else {
                        cleaned.add (token);
                    }
                }
                if (first == "mtllib" && cleaned.length > 0) {
                    foreach (var name in cleaned) {
                        if (!names_contains (names, name)) {
                            names += name;
                        }
                    }
                }
            }
            return names;
        }

        private static bool names_contains (string[] names, string candidate)
        {
            foreach (var name in names) {
                if (name == candidate) {
                    return true;
                }
            }
            return false;
        }

        private static PlanPoint[] convex_hull_xz (ObjModel model)
        {
            PlanPoint[] points = {};
            foreach (var part in model.parts) {
                var mesh = part.mesh;
                for (int vertex = 0; vertex < mesh.vertex_count; vertex++) {
                    var position = mesh.position_at (vertex);
                    var projected = PlanPoint () {
                        x = position.x,
                        y = position.z
                    };
                    bool duplicate = false;
                    foreach (var existing in points) {
                        if (Math.fabs (existing.x - projected.x) < 1e-6
                            && Math.fabs (existing.y - projected.y) < 1e-6) {
                            duplicate = true;
                            break;
                        }
                    }
                    if (!duplicate) {
                        points += projected;
                    }
                }
            }
            if (points.length < 3) {
                return {};
            }
            points = sorted_plan_points (points);

            PlanPoint[] lower = {};
            foreach (var point in points) {
                while (lower.length >= 2
                    && hull_cross (lower[lower.length - 2],
                        lower[lower.length - 1], point) <= 1e-12) {
                    lower = lower[0:lower.length - 1];
                }
                lower += point;
            }
            PlanPoint[] upper = {};
            for (int index = points.length - 1; index >= 0; index--) {
                var point = points[index];
                while (upper.length >= 2
                    && hull_cross (upper[upper.length - 2],
                        upper[upper.length - 1], point) <= 1e-12) {
                    upper = upper[0:upper.length - 1];
                }
                upper += point;
            }
            if (lower.length < 2 || upper.length < 2) {
                return {};
            }
            PlanPoint[] hull = new PlanPoint[lower.length + upper.length - 2];
            int cursor = 0;
            for (int index = 0; index + 1 < lower.length; index++) {
                hull[cursor++] = lower[index];
            }
            for (int index = 0; index + 1 < upper.length; index++) {
                hull[cursor++] = upper[index];
            }
            return hull;
        }

        private static PlanPoint[] sorted_plan_points (PlanPoint[] input)
        {
            PlanPoint[] points = new PlanPoint[input.length];
            for (int index = 0; index < input.length; index++) {
                points[index] = input[index];
            }
            for (int index = 1; index < points.length; index++) {
                var current = points[index];
                int slot = index - 1;
                while (slot >= 0 && compare_plan_points (points[slot],
                    current) > 0) {
                    points[slot + 1] = points[slot];
                    slot--;
                }
                points[slot + 1] = current;
            }
            return points;
        }

        private static int compare_plan_points (PlanPoint a, PlanPoint b)
        {
            if (a.x < b.x) {
                return -1;
            }
            if (a.x > b.x) {
                return 1;
            }
            if (a.y < b.y) {
                return -1;
            }
            if (a.y > b.y) {
                return 1;
            }
            return 0;
        }

        private static double hull_cross (PlanPoint origin, PlanPoint first,
            PlanPoint second)
        {
            return (first.x - origin.x) * (second.y - origin.y)
                - (first.y - origin.y) * (second.x - origin.x);
        }

        private static bool payload_string (Json.Object root, string name,
            out string value)
        {
            value = "";
            if (!root.has_member (name)) {
                return false;
            }
            var node = root.get_member (name);
            if (node == null || node.get_node_type () != Json.NodeType.VALUE
                || node.get_value_type () != typeof (string)) {
                return false;
            }
            value = node.get_string ();
            return true;
        }

        private static bool payload_number (Json.Object root, string name,
            out double value)
        {
            value = 0.0;
            if (!root.has_member (name)) {
                return false;
            }
            var node = root.get_member (name);
            if (node == null || node.get_node_type () != Json.NodeType.VALUE) {
                return false;
            }
            var type = node.get_value_type ();
            if (type == typeof (double)) {
                value = node.get_double ();
                return true;
            }
            if (type == typeof (int64)) {
                value = (double) node.get_int ();
                return true;
            }
            return false;
        }
    }

    // SHA-256 helper kept in the domain so model identities and project
    // assets use the same implementation without a dependency cycle.
    public class ProjectHash : Object
    {
        public static string sha256_hex (uint8[] data)
        {
            return GLib.Checksum.compute_for_data (
                GLib.ChecksumType.SHA256, data);
        }
    }
}
