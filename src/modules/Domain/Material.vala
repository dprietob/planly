namespace Planly.Domain {

    // Surface a finish belongs to. Floors and walls are priced per square
    // meter; skirting boards and crown mouldings are priced per linear
    // meter.
    public enum FinishCategory
    {
        FLOOR = 0,
        WALL = 1,
        SKIRTING = 2,
        CROWN = 3
    }

    // Procedural surface pattern understood by the renderer and the 2D
    // painter. Finishes are described by a color and one of these patterns
    // instead of bundled bitmap atlases, so they stay sharp at every zoom
    // and always travel inside a .planly project without extra libraries.
    public enum FinishPattern
    {
        PLAIN = 0,
        PLANKS = 1,
        MARBLE = 2,
        TILES = 3,
        STRIPES = 4,
        WEAVE = 5
    }

    // One selectable finish material from the built-in catalogue. Colors
    // are stored in sRGB 0..1, matching authored palettes and CSS; the
    // renderer converts them to linear space before shading.
    public class FinishMaterial : Object
    {

        public string id { get; construct; }
        public FinishCategory category { get; construct; }
        public float red { get; construct; }
        public float green { get; construct; }
        public float blue { get; construct; }
        public FinishPattern pattern { get; construct; }
        public double price_per_unit { get; construct; }
        public string display_name { get; construct; default = ""; }

        public FinishMaterial (string id, FinishCategory category, float red,
            float green, float blue, FinishPattern pattern,
            double price_per_unit, string display_name = "")
        {
            Object (id: id, category: category, red: red, green: green,
                blue: blue, pattern: pattern, price_per_unit: price_per_unit,
                display_name: display_name);
        }

        public bool priced_per_area {
            get {
                return category == FinishCategory.FLOOR
                    || category == FinishCategory.WALL;
            }
        }

        public string label {
            owned get {
                if (display_name.length > 0) {
                    return display_name;
                }
                return FinishCatalog.label (id);
            }
        }
    }

    // Built-in finishes plus the rules the project uses to resolve fallback
    // ids loaded from older project files. Kept pure and static so the
    // catalogue can be tested and used by the serializer without a display.
    public class FinishCatalog : Object
    {

        public const string DEFAULT_FLOOR = "oak";
        public const string DEFAULT_WALL = "paint_white";
        public const string DEFAULT_SKIRTING = "skirting_white";
        public const string DEFAULT_CROWN = "crown_white";

        public static FinishMaterial[] all ()
        {
            FinishMaterial[] materials = {
                new FinishMaterial ("oak", FinishCategory.FLOOR,
                    0.72f, 0.52f, 0.32f, FinishPattern.PLANKS, 28.0),
                new FinishMaterial ("walnut", FinishCategory.FLOOR,
                    0.42f, 0.27f, 0.16f, FinishPattern.PLANKS, 42.0),
                new FinishMaterial ("marble", FinishCategory.FLOOR,
                    0.88f, 0.87f, 0.84f, FinishPattern.MARBLE, 65.0),
                new FinishMaterial ("porcelain", FinishCategory.FLOOR,
                    0.76f, 0.74f, 0.69f, FinishPattern.TILES, 35.0),
                new FinishMaterial ("laminate_grey", FinishCategory.FLOOR,
                    0.58f, 0.59f, 0.60f, FinishPattern.PLANKS, 19.0),
                new FinishMaterial ("paint_white", FinishCategory.WALL,
                    0.94f, 0.93f, 0.90f, FinishPattern.PLAIN, 6.0),
                new FinishMaterial ("paint_warm", FinishCategory.WALL,
                    0.91f, 0.84f, 0.72f, FinishPattern.PLAIN, 7.0),
                new FinishMaterial ("paint_sage", FinishCategory.WALL,
                    0.66f, 0.73f, 0.62f, FinishPattern.PLAIN, 7.0),
                new FinishMaterial ("wallpaper_linen", FinishCategory.WALL,
                    0.83f, 0.79f, 0.70f, FinishPattern.WEAVE, 15.0),
                new FinishMaterial ("wallpaper_stripes", FinishCategory.WALL,
                    0.74f, 0.78f, 0.84f, FinishPattern.STRIPES, 18.0),
                new FinishMaterial ("wall_tile_white", FinishCategory.WALL,
                    0.90f, 0.92f, 0.93f, FinishPattern.TILES, 24.0),
                new FinishMaterial ("skirting_white", FinishCategory.SKIRTING,
                    0.92f, 0.91f, 0.88f, FinishPattern.PLAIN, 6.0),
                new FinishMaterial ("skirting_oak", FinishCategory.SKIRTING,
                    0.66f, 0.46f, 0.27f, FinishPattern.PLANKS, 9.0),
                new FinishMaterial ("skirting_grey", FinishCategory.SKIRTING,
                    0.50f, 0.52f, 0.55f, FinishPattern.PLAIN, 5.0),
                new FinishMaterial ("crown_white", FinishCategory.CROWN,
                    0.94f, 0.93f, 0.90f, FinishPattern.PLAIN, 5.0),
                new FinishMaterial ("crown_oak", FinishCategory.CROWN,
                    0.66f, 0.46f, 0.27f, FinishPattern.PLANKS, 8.0)
            };
            return materials;
        }

        public static FinishMaterial[] for_category (FinishCategory category)
        {
            FinishMaterial[] matches = {};
            foreach (var material in all ()) {
                if (material.category == category) {
                    matches += material;
                }
            }
            return matches;
        }

        public static FinishMaterial? lookup (string id)
        {
            if (id.length == 0) {
                return null;
            }
            foreach (var material in all ()) {
                if (material.id == id) {
                    return material;
                }
            }
            return null;
        }

        public static string default_id (FinishCategory category)
        {
            switch (category) {
            case FinishCategory.WALL:
                return DEFAULT_WALL;
            case FinishCategory.SKIRTING:
                return DEFAULT_SKIRTING;
            case FinishCategory.CROWN:
                return DEFAULT_CROWN;
            default:
                return DEFAULT_FLOOR;
            }
        }

        public static FinishMaterial material_or_default (string id,
            FinishCategory category)
        {
            var material = lookup (id);
            if (material != null && material.category == category) {
                return material;
            }
            var fallback = lookup (default_id (category));
            if (fallback != null) {
                return fallback;
            }
            return all ()[0];
        }

        public static bool is_valid_for (string id, FinishCategory category)
        {
            var material = lookup (id);
            return material != null && material.category == category;
        }

        public static string label (string id)
        {
            switch (id) {
            case "oak":
                return _("Oak");
            case "walnut":
                return _("Walnut");
            case "marble":
                return _("Marble");
            case "porcelain":
                return _("Porcelain");
            case "laminate_grey":
                return _("Grey laminate");
            case "paint_white":
                return _("White paint");
            case "paint_warm":
                return _("Warm paint");
            case "paint_sage":
                return _("Sage paint");
            case "wallpaper_linen":
                return _("Linen wallpaper");
            case "wallpaper_stripes":
                return _("Striped wallpaper");
            case "wall_tile_white":
                return _("White wall tiles");
            case "skirting_white":
                return _("White skirting");
            case "skirting_oak":
                return _("Oak skirting");
            case "skirting_grey":
                return _("Grey skirting");
            case "crown_white":
                return _("White crown moulding");
            case "crown_oak":
                return _("Oak crown moulding");
            default:
                return id;
            }
        }
    }
}
