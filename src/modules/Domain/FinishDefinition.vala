namespace Planly.Domain {

    // Self-describing custom finish asset. The payload is a small JSON
    // document whose SHA-256 is the asset identity; imported finishes are
    // installed in the global asset library like imported models and travel
    // embedded in .planly projects. A finish is procedural: a colour and a
    // pattern that the 2D painter and the 3D renderer already understand, so
    // it stays sharp at every zoom without external texture files.
    public class FinishDefinition : Object
    {

        public const string PAYLOAD_FORMAT = "planly-finish";
        public const int PAYLOAD_VERSION = 1;

        public string hash { get; private set; default = ""; }
        public string name { get; private set; default = ""; }
        public FinishCategory category { get; private set; default = FinishCategory.FLOOR; }
        public float red { get; private set; default = 0.5f; }
        public float green { get; private set; default = 0.5f; }
        public float blue { get; private set; default = 0.5f; }
        public FinishPattern pattern { get; private set; default = FinishPattern.PLAIN; }
        public double price_per_unit { get; private set; default = 0.0; }

        private uint8[] payload_cache = {};

        private FinishDefinition ()
        {
        }

        public FinishMaterial to_material ()
        {
            return new FinishMaterial (hash, category, red, green, blue,
                pattern, price_per_unit, name);
        }

        public uint8[] to_payload ()
        {
            uint8[] copy = new uint8[payload_cache.length];
            for (int index = 0; index < payload_cache.length; index++) {
                copy[index] = payload_cache[index];
            }
            return copy;
        }

        public static string category_key (FinishCategory category)
        {
            switch (category) {
            case FinishCategory.WALL:
                return "wall";
            case FinishCategory.SKIRTING:
                return "skirting";
            case FinishCategory.CROWN:
                return "crown";
            default:
                return "floor";
            }
        }

        public static bool parse_category (string text,
            out FinishCategory category)
        {
            switch (text) {
            case "floor":
                category = FinishCategory.FLOOR;
                return true;
            case "wall":
                category = FinishCategory.WALL;
                return true;
            case "skirting":
                category = FinishCategory.SKIRTING;
                return true;
            case "crown":
                category = FinishCategory.CROWN;
                return true;
            default:
                category = FinishCategory.FLOOR;
                return false;
            }
        }

        public static string pattern_key (FinishPattern pattern)
        {
            switch (pattern) {
            case FinishPattern.PLANKS:
                return "planks";
            case FinishPattern.MARBLE:
                return "marble";
            case FinishPattern.TILES:
                return "tiles";
            case FinishPattern.STRIPES:
                return "stripes";
            case FinishPattern.WEAVE:
                return "weave";
            default:
                return "plain";
            }
        }

        public static bool parse_pattern (string text,
            out FinishPattern pattern)
        {
            switch (text) {
            case "plain":
                pattern = FinishPattern.PLAIN;
                return true;
            case "planks":
                pattern = FinishPattern.PLANKS;
                return true;
            case "marble":
                pattern = FinishPattern.MARBLE;
                return true;
            case "tiles":
                pattern = FinishPattern.TILES;
                return true;
            case "stripes":
                pattern = FinishPattern.STRIPES;
                return true;
            case "weave":
                pattern = FinishPattern.WEAVE;
                return true;
            default:
                pattern = FinishPattern.PLAIN;
                return false;
            }
        }

        public static FinishDefinition? from_values (string name,
            FinishCategory category, float red, float green, float blue,
            FinishPattern pattern, double price_per_unit, out string? error)
        {
            error = null;
            string trimmed = name.strip ();
            if (trimmed.length == 0) {
                error = _("The finish needs a name.");
                return null;
            }
            if (trimmed.length > 120) {
                error = _("The finish name is too long.");
                return null;
            }
            if ((int) category < (int) FinishCategory.FLOOR
                || (int) category > (int) FinishCategory.CROWN) {
                error = _("The finish category is not supported.");
                return null;
            }
            if ((int) pattern < (int) FinishPattern.PLAIN
                || (int) pattern > (int) FinishPattern.WEAVE) {
                error = _("The finish pattern is not supported.");
                return null;
            }
            if (!valid_color_component (red) || !valid_color_component (green)
                || !valid_color_component (blue)) {
                error = _("The finish color must be in the 0..1 range.");
                return null;
            }
            if (price_per_unit != price_per_unit || price_per_unit < 0.0
                || price_per_unit > 1000000000.0) {
                error = _("The finish price must be a non-negative number.");
                return null;
            }

            var definition = new FinishDefinition ();
            definition.name = trimmed;
            definition.category = category;
            definition.red = red;
            definition.green = green;
            definition.blue = blue;
            definition.pattern = pattern;
            definition.price_per_unit = price_per_unit;
            definition.payload_cache = definition.encode_payload ();
            definition.hash = ProjectHash.sha256_hex (definition.payload_cache);
            return definition;
        }

        public static FinishDefinition? from_file (string path,
            out string? error)
        {
            error = null;
            string contents;
            try {
                if (!FileUtils.get_contents (path, out contents)) {
                    error = _("Could not read the finish file.");
                    return null;
                }
            } catch (FileError file_error) {
                error = _("Could not read the finish file: %s").printf (
                    file_error.message);
                return null;
            }
            return from_text (contents, out error);
        }

        public static FinishDefinition? from_text (string json,
            out string? error)
        {
            error = null;
            var parser = new Json.Parser ();
            try {
                parser.load_from_data (json);
            } catch (GLib.Error parse_error) {
                error = _("The finish file is not valid JSON: %s").printf (
                    parse_error.message);
                return null;
            }
            var root_node = parser.get_root ();
            if (root_node == null
                || root_node.get_node_type () != Json.NodeType.OBJECT) {
                error = _("The finish file is not a JSON object.");
                return null;
            }
            var root = root_node.get_object ();

            string format = "";
            if (!payload_string (root, "format", out format)
                || format != PAYLOAD_FORMAT) {
                error = _("The finish file has an unknown format.");
                return null;
            }
            double version = 0.0;
            if (!payload_number (root, "format_version", out version)
                || Math.fabs (version - PAYLOAD_VERSION) > 1e-9) {
                error = _("The finish file has an unsupported format version.");
                return null;
            }
            string name = "";
            string category_text = "";
            string pattern_text = "";
            if (!payload_string (root, "name", out name)
                || !payload_string (root, "category", out category_text)
                || !payload_string (root, "pattern", out pattern_text)) {
                error = _("The finish file is missing required fields.");
                return null;
            }
            FinishCategory category;
            if (!parse_category (category_text, out category)) {
                error = _("The finish file has an unknown category.");
                return null;
            }
            FinishPattern pattern;
            if (!parse_pattern (pattern_text, out pattern)) {
                error = _("The finish file has an unknown pattern.");
                return null;
            }
            if (!root.has_member ("color")) {
                error = _("The finish file is missing its color.");
                return null;
            }
            var color_node = root.get_member ("color");
            if (color_node == null
                || color_node.get_node_type () != Json.NodeType.ARRAY) {
                error = _("The finish color must be an array of three numbers.");
                return null;
            }
            var color_array = color_node.get_array ();
            if (color_array.get_length () != 3) {
                error = _("The finish color must have three components.");
                return null;
            }
            double[] components = new double[3];
            for (uint index = 0; index < 3; index++) {
                var item = color_array.get_element (index);
                if (item == null || item.get_node_type () != Json.NodeType.VALUE) {
                    error = _("The finish color must be an array of three numbers.");
                    return null;
                }
                var type = item.get_value_type ();
                if (type == typeof (double)) {
                    components[index] = item.get_double ();
                } else if (type == typeof (int64)) {
                    components[index] = (double) item.get_int ();
                } else {
                    error = _("The finish color must be an array of three numbers.");
                    return null;
                }
            }
            double price = 0.0;
            if (!payload_number (root, "price_per_unit", out price)) {
                error = _("The finish file is missing its price.");
                return null;
            }
            return from_values (name, category, (float) components[0],
                (float) components[1], (float) components[2], pattern, price,
                out error);
        }

        public static FinishDefinition? from_payload (uint8[] data,
            out string? error)
        {
            error = null;
            if (data.length == 0) {
                error = _("The finish asset is empty.");
                return null;
            }
            var buffer = new uint8[data.length + 1];
            for (int index = 0; index < data.length; index++) {
                buffer[index] = data[index];
            }
            string text = (string) buffer;
            var definition = from_text (text, out error);
            if (definition == null) {
                return null;
            }
            // Keep the exact stored bytes: reserialising could reorder
            // floating point formatting and change the expected hash.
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
            builder.set_member_name ("pattern");
            builder.add_string_value (pattern_key (pattern));
            builder.set_member_name ("color");
            builder.begin_array ();
            builder.add_double_value (red);
            builder.add_double_value (green);
            builder.add_double_value (blue);
            builder.end_array ();
            builder.set_member_name ("price_per_unit");
            builder.add_double_value (price_per_unit);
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

        private static bool valid_color_component (float value)
        {
            return value == value && value >= 0.0f && value <= 1.0f;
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
}
