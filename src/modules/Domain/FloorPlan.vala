namespace Planly.Domain {

    // A floor plan document: the wall graph plus the settings that belong
    // to the plan itself. Units are not stored here on purpose — metric or
    // imperial is a global application preference, not project data.
    public class FloorPlan : Object
    {

        public const double DEFAULT_PIXELS_PER_METER = 100.0;
        public const double MINIMUM_PIXELS_PER_METER = 10.0;
        public const double MAXIMUM_PIXELS_PER_METER = 1000.0;

        // A wall-mounted item is considered fitted when its back face lies on
        // a wall face and its orientation is parallel to that wall. The
        // tolerances leave room for grid rounding while still catching a
        // piece that has been moved or rotated away.
        public const double FURNITURE_WALL_TOLERANCE = 0.03;
        public const double FURNITURE_WALL_ANGLE_TOLERANCE = 3.0;

        private double pixels_per_meter_value = DEFAULT_PIXELS_PER_METER;
        private double orientation_value = 0.0;
        private double default_thickness_value = WallSegment.DEFAULT_THICKNESS;
        private double default_height_value = WallSegment.DEFAULT_HEIGHT;
        private double floor_price_value = 0.0;
        private double wall_price_value = 0.0;
        private string floor_material_value = FinishCatalog.DEFAULT_FLOOR;
        private string wall_material_value = FinishCatalog.DEFAULT_WALL;
        private bool skirting_enabled_value = false;
        private string skirting_material_value = FinishCatalog.DEFAULT_SKIRTING;
        private double skirting_height_value = 0.08;
        private double skirting_price_value = 0.0;
        private bool crown_enabled_value = false;
        private string crown_material_value = FinishCatalog.DEFAULT_CROWN;
        private double crown_height_value = 0.06;
        private double crown_price_value = 0.0;
        private double sun_hour_value = 12.0;

        private GLib.HashTable<string, FinishMaterial> custom_finish_table =
            new GLib.HashTable<string, FinishMaterial> (str_hash, str_equal);
        private GLib.HashTable<string, ModelDefinition> model_table =
            new GLib.HashTable<string, ModelDefinition> (str_hash, str_equal);

        private GLib.GenericArray<Column> column_list = new GLib.GenericArray<Column> ();
        private GLib.GenericArray<Furniture> furniture_list = new GLib.GenericArray<Furniture> ();
        private GLib.GenericArray<InstallationPoint> point_list =
            new GLib.GenericArray<InstallationPoint> ();
        private GLib.GenericArray<InstallationRoute> route_list =
            new GLib.GenericArray<InstallationRoute> ();
        private uint next_column_id = 1;
        private uint next_furniture_id = 1;
        private uint next_installation_point_id = 1;
        private uint next_installation_route_id = 1;

        public WallGraph walls { get; private set; }

        public string title { get; set; default = ""; }

        // Documents the drawing scale of the plan (how many pixels one meter
        // occupies at 100 % zoom). Zoom is a view concern on top of it.
        public double pixels_per_meter {
            get {
                return pixels_per_meter_value;
            }
            set {
                pixels_per_meter_value = value.clamp (MINIMUM_PIXELS_PER_METER,
                    MAXIMUM_PIXELS_PER_METER);
            }
        }

        // Bearing of the plan's up axis in degrees: 0 means the top of the
        // screen points north, 90 means it points east. Used by the north
        // arrow and by the solar lighting simulation.
        public double orientation_degrees {
            get {
                return orientation_value;
            }
            set {
                orientation_value = WallSegment.normalize_degrees (value);
            }
        }

        public FloorPlan ()
        {
            walls = new WallGraph ();
        }

        // Dimensions given to a new wall. They are part of the project so a
        // plan opened on another device keeps drawing the same walls.
        public double default_thickness {
            get {
                return default_thickness_value;
            }
            set {
                default_thickness_value = value.clamp (WallGraph.MINIMUM_THICKNESS, 2.0);
            }
        }

        public double default_height {
            get {
                return default_height_value;
            }
            set {
                default_height_value = value.clamp (WallGraph.MINIMUM_HEIGHT, 20.0);
            }
        }

        // Price per square meter used by the cost estimate for floor finishes
        // and wall finishes. Materials arrive in a later phase and will feed
        // these project-level rates.
        public double floor_price_per_square_meter {
            get {
                return floor_price_value;
            }
            set {
                if (value != value) {
                    return;
                }
                floor_price_value = Math.fmax (0.0, value);
            }
        }

        public double wall_price_per_square_meter {
            get {
                return wall_price_value;
            }
            set {
                if (value != value) {
                    return;
                }
                wall_price_value = Math.fmax (0.0, value);
            }
        }

        // Selected finishes. The ids are stored in the project so a plan
        // reopened elsewhere keeps its materials; their unit prices are the
        // separate project rates above.
        public string floor_material_id {
            get {
                return floor_material_value;
            }
            set {
                if (is_finish_valid (value, FinishCategory.FLOOR)) {
                    floor_material_value = value;
                }
            }
        }

        public string wall_material_id {
            get {
                return wall_material_value;
            }
            set {
                if (is_finish_valid (value, FinishCategory.WALL)) {
                    wall_material_value = value;
                }
            }
        }

        public FinishMaterial floor_material {
            owned get {
                return finish_material_or_default (floor_material_value,
                    FinishCategory.FLOOR);
            }
        }

        public FinishMaterial wall_material {
            owned get {
                return finish_material_or_default (wall_material_value,
                    FinishCategory.WALL);
            }
        }

        public bool skirting_enabled {
            get {
                return skirting_enabled_value;
            }
            set {
                skirting_enabled_value = value;
            }
        }

        public string skirting_material_id {
            get {
                return skirting_material_value;
            }
            set {
                if (is_finish_valid (value, FinishCategory.SKIRTING)) {
                    skirting_material_value = value;
                }
            }
        }

        public double skirting_height {
            get {
                return skirting_height_value;
            }
            set {
                if (value == value) {
                    skirting_height_value = value.clamp (0.02, 0.50);
                }
            }
        }

        public double skirting_price_per_meter {
            get {
                return skirting_price_value;
            }
            set {
                if (value == value) {
                    skirting_price_value = Math.fmax (0.0, value);
                }
            }
        }

        public bool crown_enabled {
            get {
                return crown_enabled_value;
            }
            set {
                crown_enabled_value = value;
            }
        }

        public string crown_material_id {
            get {
                return crown_material_value;
            }
            set {
                if (is_finish_valid (value, FinishCategory.CROWN)) {
                    crown_material_value = value;
                }
            }
        }

        public double crown_height {
            get {
                return crown_height_value;
            }
            set {
                if (value == value) {
                    crown_height_value = value.clamp (0.02, 0.50);
                }
            }
        }

        public double crown_price_per_meter {
            get {
                return crown_price_value;
            }
            set {
                if (value == value) {
                    crown_price_value = Math.fmax (0.0, value);
                }
            }
        }

        // Local solar time used by the lighting simulation, in hours from
        // 0 to 24. Noon is the reference used for the day path.
        public double sun_hour {
            get {
                return sun_hour_value;
            }
            set {
                if (value == value) {
                    sun_hour_value = value.clamp (0.0, 24.0);
                }
            }
        }

        public FinishMaterial skirting_material {
            owned get {
                return finish_material_or_default (skirting_material_value,
                    FinishCategory.SKIRTING);
            }
        }

        public FinishMaterial crown_material {
            owned get {
                return finish_material_or_default (crown_material_value,
                    FinishCategory.CROWN);
            }
        }

        // ---- Custom finishes and models -------------------------------

        // Registers an imported finish in this project. Imported finishes
        // use their payload SHA-256 as id, so the same file always maps to
        // the same material in the library and in project files.
        public void register_custom_finish (FinishMaterial material)
        {
            if (material == null || material.id.length == 0) {
                return;
            }
            custom_finish_table.insert (material.id, material);
        }

        public FinishMaterial[] custom_finishes ()
        {
            var list = new GLib.GenericArray<FinishMaterial> ();
            foreach (var material in custom_finish_table.get_values ()) {
                list.add (material);
            }
            list.sort ((a, b) => strcmp (a.id, b.id));
            FinishMaterial[] result = new FinishMaterial[list.length];
            for (uint index = 0; index < list.length; index++) {
                result[index] = list[index];
            }
            return result;
        }

        public FinishMaterial? finish_lookup (string id)
        {
            if (id.length == 0) {
                return null;
            }
            var custom = custom_finish_table.lookup (id);
            if (custom != null) {
                return custom;
            }
            return FinishCatalog.lookup (id);
        }

        public FinishMaterial[] finishes_for_category (FinishCategory category)
        {
            FinishMaterial[] matches = {};
            foreach (var material in FinishCatalog.for_category (category)) {
                matches += material;
            }
            var custom = new GLib.GenericArray<FinishMaterial> ();
            foreach (var material in custom_finish_table.get_values ()) {
                if (material.category == category) {
                    custom.add (material);
                }
            }
            custom.sort ((a, b) => strcmp (a.id, b.id));
            foreach (var material in custom) {
                matches += material;
            }
            return matches;
        }

        public bool is_finish_valid (string id, FinishCategory category)
        {
            var material = finish_lookup (id);
            return material != null && material.category == category;
        }

        public FinishMaterial finish_material_or_default (string id,
            FinishCategory category)
        {
            var material = finish_lookup (id);
            if (material != null && material.category == category) {
                return material;
            }
            var fallback = finish_lookup (FinishCatalog.default_id (category));
            if (fallback != null) {
                return fallback;
            }
            var all = FinishCatalog.all ();
            return all[0];
        }

        // Registers a model under a project-facing id: a SHA-256 asset hash
        // for imported models or a "builtin:" id for bundled ones. Existing
        // furniture referencing it refreshes its cached footprint.
        public void register_model (string id, ModelDefinition model)
        {
            if (id.length == 0 || model == null) {
                return;
            }
            model_table.insert (id, model);
            foreach (var item in furniture_list) {
                if (item.model_id == id) {
                    item.apply_model_footprint (model);
                }
            }
        }

        public ModelDefinition? model_lookup (string id)
        {
            if (id.length == 0) {
                return null;
            }
            var found = model_table.lookup (id);
            if (found != null) {
                return found;
            }
            if (ModelDefinition.is_builtin_id (id)) {
                string? error;
                var builtin = ModelDefinition.from_builtin (id, out error);
                if (builtin != null) {
                    model_table.insert (id, builtin);
                }
                return builtin;
            }
            return null;
        }

        // Returns the imported model attached to a furniture piece, or null
        // when it is a plain 2D shape or the asset is missing.
        // Lists the registered models of one category, including the
        // bundled models that ship with the application.
        public ModelDefinition[] models_for_category (ModelCategory category)
        {
            var matches = new GLib.GenericArray<ModelDefinition> ();
            ModelDefinition? builtin = null;
            if (category == ModelCategory.FURNITURE) {
                builtin = model_lookup (ModelDefinition.BUILTIN_STOOL_ID);
            }
            bool has_builtin = false;
            foreach (var model in model_table.get_values ()) {
                if (model == null || model.category != category) {
                    continue;
                }
                if (builtin != null && model.hash == builtin.hash) {
                    has_builtin = true;
                }
                matches.add (model);
            }
            if (builtin != null && !has_builtin) {
                matches.add (builtin);
            }
            matches.sort ((a, b) => {
                int name_order = strcmp (a.name.down (), b.name.down ());
                if (name_order != 0) {
                    return name_order;
                }
                return strcmp (a.hash, b.hash);
            });
            ModelDefinition[] result = new ModelDefinition[matches.length];
            for (uint index = 0; index < matches.length; index++) {
                result[index] = matches[index];
            }
            return result;
        }

        public ModelDefinition? model_for_furniture (Furniture item)
        {
            if (item == null || item.model_id.length == 0) {
                return null;
            }
            return model_lookup (item.model_id);
        }

        public ModelDefinition? model_for_opening (Opening opening)
        {
            if (opening == null || opening.model_id.length == 0) {
                return null;
            }
            return model_lookup (opening.model_id);
        }

        public ModelDefinition? model_for_installation_point (
            InstallationPoint point)
        {
            if (point == null || point.model_id.length == 0) {
                return null;
            }
            return model_lookup (point.model_id);
        }

        public bool set_opening_model (Opening opening, string model_id,
            ModelDefinition? model)
        {
            if (opening == null) {
                return false;
            }
            bool found = false;
            foreach (var candidate in walls.openings ()) {
                if (candidate == opening) {
                    found = true;
                    break;
                }
            }
            if (!found) {
                return false;
            }
            if (model_id.length == 0) {
                if (opening.model_id.length == 0) {
                    return false;
                }
                opening.model_id = "";
                return true;
            }
            if (model == null
                || model.category != ModelDefinition.category_for_opening (
                    opening.kind)) {
                return false;
            }
            if (opening.model_id == model_id) {
                return false;
            }
            register_model (model_id, model);
            opening.model_id = model_id;
            return true;
        }

        public bool set_installation_point_model (InstallationPoint point,
            string model_id, ModelDefinition? model)
        {
            if (point == null || !contains_installation_point (point)) {
                return false;
            }
            if (model_id.length == 0) {
                if (point.model_id.length == 0) {
                    return false;
                }
                point.model_id = "";
                return true;
            }
            if (model == null
                || !ModelDefinition.point_accepts_model (point.kind,
                    model.category)) {
                return false;
            }
            if (point.model_id == model_id) {
                return false;
            }
            register_model (model_id, model);
            point.model_id = model_id;
            point.price = model.price;
            return true;
        }

        public Room[] rooms ()
        {
            return walls.rooms ();
        }

        public double total_room_area ()
        {
            return walls.total_room_area ();
        }

        // Room containing the point, or null.
        public Room? room_at (double x, double y)
        {
            foreach (var room in rooms ()) {
                if (room.contains (x, y)) {
                    return room;
                }
            }
            return null;
        }

        // ---- Columns ---------------------------------------------------

        public int column_count {
            get {
                return column_list.length;
            }
        }

        public Column[] columns ()
        {
            Column[] copy = {};
            foreach (var column in column_list) {
                copy += column;
            }
            return copy;
        }

        // Adds a free-standing column with its centre at (x, y). Dimensions
        // are clamped to the domain limits.
        public Column add_column (double x, double y, double width, double depth,
            double height)
        {
            var column = new Column.with_dimensions (x, y,
                width.clamp (Column.MINIMUM_SIZE, Column.MAXIMUM_SIZE),
                depth.clamp (Column.MINIMUM_SIZE, Column.MAXIMUM_SIZE),
                height.clamp (Column.MINIMUM_HEIGHT, Column.MAXIMUM_HEIGHT));
            column.id = next_column_id++;
            column_list.add (column);
            return column;
        }

        public bool remove_column (Column column)
        {
            for (uint index = 0; index < column_list.length; index++) {
                if (column_list[index] == column) {
                    column_list.remove_index (index);
                    return true;
                }
            }
            return false;
        }

        // Moves a column by its centre. Returns true when it changed.
        public bool move_column (Column column, double x, double y)
        {
            if (column == null || !contains_column (column)) {
                return false;
            }
            if (x != x || y != y) {
                return false;
            }
            if (Math.fabs (column.x - x) <= 1e-9 && Math.fabs (column.y - y) <= 1e-9) {
                return false;
            }
            column.x = x;
            column.y = y;
            return true;
        }

        // Resizes a column, clamping dimensions to the domain limits.
        public bool resize_column (Column column, double width, double depth,
            double height)
        {
            if (column == null || !contains_column (column)) {
                return false;
            }
            if (width != width || depth != depth || height != height) {
                return false;
            }
            double clamped_width = width.clamp (Column.MINIMUM_SIZE, Column.MAXIMUM_SIZE);
            double clamped_depth = depth.clamp (Column.MINIMUM_SIZE, Column.MAXIMUM_SIZE);
            double clamped_height = height.clamp (Column.MINIMUM_HEIGHT, Column.MAXIMUM_HEIGHT);
            if (Math.fabs (column.width - clamped_width) <= 1e-9
                && Math.fabs (column.depth - clamped_depth) <= 1e-9
                && Math.fabs (column.height - clamped_height) <= 1e-9) {
                return false;
            }
            column.width = clamped_width;
            column.depth = clamped_depth;
            column.height = clamped_height;
            return true;
        }

        private bool contains_column (Column column)
        {
            for (uint index = 0; index < column_list.length; index++) {
                if (column_list[index] == column) {
                    return true;
                }
            }
            return false;
        }

        // ---- Furniture -------------------------------------------------

        public int furniture_count {
            get {
                return furniture_list.length;
            }
        }

        public Furniture[] furniture ()
        {
            Furniture[] copy = {};
            foreach (var item in furniture_list) {
                copy += item;
            }
            return copy;
        }

        public Furniture add_furniture (FurnitureKind kind, double x, double y)
        {
            return add_furniture_with_dimensions (kind, x, y,
                Furniture.default_width (kind), Furniture.default_depth (kind));
        }

        public Furniture add_furniture_with_dimensions (FurnitureKind kind,
            double x, double y, double width, double depth)
        {
            var item = new Furniture.with_dimensions (kind, x, y,
                width.clamp (Furniture.MINIMUM_SIZE, Furniture.MAXIMUM_SIZE),
                depth.clamp (Furniture.MINIMUM_SIZE, Furniture.MAXIMUM_SIZE));
            item.id = next_furniture_id++;
            furniture_list.add (item);
            return item;
        }

        public Furniture? add_model_furniture (string model_id,
            ModelDefinition model, double x, double y)
        {
            if (model_id.length == 0 || model == null
                || model.category != ModelCategory.FURNITURE) {
                return null;
            }
            register_model (model_id, model);
            var item = new Furniture.with_dimensions (FurnitureKind.RECTANGLE,
                x, y,
                model.width.clamp (Furniture.MINIMUM_SIZE, Furniture.MAXIMUM_SIZE),
                model.depth.clamp (Furniture.MINIMUM_SIZE, Furniture.MAXIMUM_SIZE));
            item.model_id = model_id;
            item.apply_model_footprint (model);
            item.price = model.price;
            item.id = next_furniture_id++;
            furniture_list.add (item);
            return item;
        }

        public bool set_furniture_model (Furniture item, string model_id,
            ModelDefinition? model)
        {
            if (item == null || !contains_furniture (item)) {
                return false;
            }
            if (model_id.length == 0) {
                if (item.model_id.length == 0) {
                    return false;
                }
                item.model_id = "";
                item.model_footprint = {};
                return true;
            }
            if (model == null || model.category != ModelCategory.FURNITURE) {
                return false;
            }
            if (item.model_id == model_id
                && item.model_footprint.length == model.footprint.length) {
                return false;
            }
            register_model (model_id, model);
            item.model_id = model_id;
            item.apply_model_footprint (model);
            item.width = model.width.clamp (Furniture.MINIMUM_SIZE,
                Furniture.MAXIMUM_SIZE);
            item.depth = model.depth.clamp (Furniture.MINIMUM_SIZE,
                Furniture.MAXIMUM_SIZE);
            item.price = model.price;
            return true;
        }

        public bool remove_furniture (Furniture item)
        {
            for (uint index = 0; index < furniture_list.length; index++) {
                if (furniture_list[index] == item) {
                    furniture_list.remove_index (index);
                    return true;
                }
            }
            return false;
        }

        public bool move_furniture (Furniture item, double x, double y)
        {
            if (item == null || !contains_furniture (item)) {
                return false;
            }
            if (x != x || y != y) {
                return false;
            }
            if (Math.fabs (item.x - x) <= 1e-9 && Math.fabs (item.y - y) <= 1e-9) {
                return false;
            }
            item.x = x;
            item.y = y;
            return true;
        }

        public bool resize_furniture (Furniture item, double width, double depth)
        {
            if (item == null || !contains_furniture (item)) {
                return false;
            }
            if (width != width || depth != depth) {
                return false;
            }
            double clamped_width = width.clamp (Furniture.MINIMUM_SIZE,
                Furniture.MAXIMUM_SIZE);
            double clamped_depth = depth.clamp (Furniture.MINIMUM_SIZE,
                Furniture.MAXIMUM_SIZE);
            if (Math.fabs (item.width - clamped_width) <= 1e-9
                && Math.fabs (item.depth - clamped_depth) <= 1e-9) {
                return false;
            }

            // A piece resting against a wall keeps its back face anchored
            // when its depth changes, so resizing it in the inspector does
            // not push it into the wall or pull it away from it.
            var anchor_wall = fitted_wall (item);
            double old_depth = item.depth;
            item.width = clamped_width;
            item.depth = clamped_depth;
            if (anchor_wall != null
                && Math.fabs (clamped_depth - old_depth) > 1e-9) {
                double radians = item.rotation_degrees * Math.PI / 180.0;
                double shift = (clamped_depth - old_depth) / 2.0;
                item.x -= Math.sin (radians) * shift;
                item.y += Math.cos (radians) * shift;
            }
            return true;
        }

        public bool rotate_furniture (Furniture item, double degrees)
        {
            if (item == null || !contains_furniture (item)) {
                return false;
            }
            if (degrees != degrees) {
                return false;
            }
            double normalized = WallSegment.normalize_degrees (degrees);
            if (Math.fabs (item.rotation_degrees - normalized) <= 1e-9) {
                return false;
            }
            item.rotation_degrees = normalized;
            return true;
        }

        public bool set_furniture_price (Furniture item, double price)
        {
            if (item == null || !contains_furniture (item)) {
                return false;
            }
            if (price != price) {
                return false;
            }
            double clamped = Math.fmax (0.0, price);
            if (Math.fabs (item.price - clamped) <= 1e-9) {
                return false;
            }
            item.price = clamped;
            return true;
        }

        private bool contains_furniture (Furniture item)
        {
            for (uint index = 0; index < furniture_list.length; index++) {
                if (furniture_list[index] == item) {
                    return true;
                }
            }
            return false;
        }

        // Topmost furniture footprint containing the point, or null.
        public Furniture? furniture_at (double x, double y, double tolerance)
        {
            for (uint index = furniture_list.length; index > 0; index--) {
                var item = furniture_list[index - 1];
                if (item.contains (x, y, tolerance)) {
                    return item;
                }
            }
            return null;
        }

        // Fits a furniture piece against the nearest wall, using the point
        // as the reference for projection and for choosing which face to
        // stand against. Returns the wall used, or null when the plan has no
        // walls.
        public WallSegment? fit_furniture_to_wall (Furniture item,
            double reference_x, double reference_y)
        {
            if (item == null || !contains_furniture (item)) {
                return null;
            }
            var wall = walls.nearest_wall (reference_x, reference_y);
            if (wall == null) {
                return null;
            }
            fit_furniture_to_wall_on (item, wall, reference_x, reference_y);
            return wall;
        }

        // Same as fit_furniture_to_wall() but against a specific wall.
        public bool fit_furniture_to_wall_on (Furniture item, WallSegment wall,
            double reference_x, double reference_y)
        {
            if (item == null || !contains_furniture (item) || wall == null) {
                return false;
            }
            if (!contains_wall_reference (wall)) {
                return false;
            }

            double length = wall.length;
            if (length <= 0.0) {
                return false;
            }
            double direction_x = (wall.end.x - wall.start.x) / length;
            double direction_y = (wall.end.y - wall.start.y) / length;
            double normal_x = -direction_y;
            double normal_y = direction_x;

            double along = wall.offset_at (reference_x, reference_y);
            if (length + 1e-9 >= item.width) {
                along = along.clamp (item.width / 2.0, length - item.width / 2.0);
            } else {
                along = length / 2.0;
            }

            double lateral = wall.lateral_at (reference_x, reference_y);
            bool left_side = lateral >= 0.0;
            double shift = wall.thickness / 2.0 + item.depth / 2.0;
            if (!left_side) {
                shift = -shift;
            }

            item.x = wall.start.x + direction_x * along + normal_x * shift;
            item.y = wall.start.y + direction_y * along + normal_y * shift;
            item.rotation_degrees = left_side
                ? wall.angle_degrees
                : WallSegment.normalize_degrees (wall.angle_degrees + 180.0);
            return true;
        }

        // Wall a wall-mounted item currently rests against, or null when it
        // has been moved or rotated away from every wall.
        public WallSegment? fitted_wall (Furniture item,
            double tolerance = FURNITURE_WALL_TOLERANCE,
            double angle_tolerance = FURNITURE_WALL_ANGLE_TOLERANCE)
        {
            if (item == null) {
                return null;
            }
            var back = item.back_center ();
            foreach (var wall in walls.walls ()) {
                if (wall.length <= 0.0) {
                    continue;
                }
                // Parallel in either direction: a piece on the opposite
                // face is rotated 180 degrees from the wall direction.
                double difference = WallSegment.normalize_degrees (
                    item.rotation_degrees - wall.angle_degrees);
                if (difference > 180.0) {
                    difference = 360.0 - difference;
                }
                double parallel_error = Math.fmin (difference, 180.0 - difference);
                if (parallel_error > angle_tolerance) {
                    continue;
                }
                double lateral = wall.lateral_at (back.x, back.y);
                if (Math.fabs (Math.fabs (lateral) - wall.thickness / 2.0)
                    > tolerance) {
                    continue;
                }
                double along = wall.offset_at (back.x, back.y);
                if (along < -tolerance || along > wall.length + tolerance) {
                    continue;
                }
                return wall;
            }
            return null;
        }

        private bool contains_wall_reference (WallSegment wall)
        {
            foreach (var candidate in walls.walls ()) {
                if (candidate == wall) {
                    return true;
                }
            }
            return false;
        }

        // Axis-aligned bounds of the plan in meters: wall nodes, columns and
        // furniture. All zeros when the plan is empty.
        public void bounds (out double minimum_x, out double minimum_y,
            out double maximum_x, out double maximum_y)
        {
            minimum_x = 0.0;
            minimum_y = 0.0;
            maximum_x = 0.0;
            maximum_y = 0.0;
            bool has_content = false;

            foreach (var node in walls.nodes ()) {
                if (!has_content) {
                    minimum_x = node.x;
                    maximum_x = node.x;
                    minimum_y = node.y;
                    maximum_y = node.y;
                    has_content = true;
                } else {
                    minimum_x = Math.fmin (minimum_x, node.x);
                    maximum_x = Math.fmax (maximum_x, node.x);
                    minimum_y = Math.fmin (minimum_y, node.y);
                    maximum_y = Math.fmax (maximum_y, node.y);
                }
            }

            foreach (var column in column_list) {
                double column_min_x = column.minimum_x;
                double column_min_y = column.minimum_y;
                double column_max_x = column.maximum_x;
                double column_max_y = column.maximum_y;
                if (!has_content) {
                    minimum_x = column_min_x;
                    maximum_x = column_max_x;
                    minimum_y = column_min_y;
                    maximum_y = column_max_y;
                    has_content = true;
                } else {
                    minimum_x = Math.fmin (minimum_x, column_min_x);
                    minimum_y = Math.fmin (minimum_y, column_min_y);
                    maximum_x = Math.fmax (maximum_x, column_max_x);
                    maximum_y = Math.fmax (maximum_y, column_max_y);
                }
            }

            foreach (var item in furniture_list) {
                double item_min_x;
                double item_min_y;
                double item_max_x;
                double item_max_y;
                item.bounds (out item_min_x, out item_min_y, out item_max_x,
                    out item_max_y);
                if (!has_content) {
                    minimum_x = item_min_x;
                    maximum_x = item_max_x;
                    minimum_y = item_min_y;
                    maximum_y = item_max_y;
                    has_content = true;
                } else {
                    minimum_x = Math.fmin (minimum_x, item_min_x);
                    minimum_y = Math.fmin (minimum_y, item_min_y);
                    maximum_x = Math.fmax (maximum_x, item_max_x);
                    maximum_y = Math.fmax (maximum_y, item_max_y);
                }
            }

            foreach (var point in point_list) {
                if (!has_content) {
                    minimum_x = point.x;
                    maximum_x = point.x;
                    minimum_y = point.y;
                    maximum_y = point.y;
                    has_content = true;
                } else {
                    minimum_x = Math.fmin (minimum_x, point.x);
                    minimum_y = Math.fmin (minimum_y, point.y);
                    maximum_x = Math.fmax (maximum_x, point.x);
                    maximum_y = Math.fmax (maximum_y, point.y);
                }
            }

            foreach (var route in route_list) {
                for (int index = 0; index < route.vertex_count; index++) {
                    var vertex = route.vertex_at (index);
                    if (!has_content) {
                        minimum_x = vertex.x;
                        maximum_x = vertex.x;
                        minimum_y = vertex.y;
                        maximum_y = vertex.y;
                        has_content = true;
                    } else {
                        minimum_x = Math.fmin (minimum_x, vertex.x);
                        minimum_y = Math.fmin (minimum_y, vertex.y);
                        maximum_x = Math.fmax (maximum_x, vertex.x);
                        maximum_y = Math.fmax (maximum_y, vertex.y);
                    }
                }
            }
        }

        // Topmost column whose footprint contains the point expanded by
        // tolerance, or null.
        public Column? column_at (double x, double y, double tolerance)
        {
            for (uint index = column_list.length; index > 0; index--) {
                var column = column_list[index - 1];
                if (column.contains (x, y, tolerance)) {
                    return column;
                }
            }
            return null;
        }

        public Column? column_by_id (uint id)
        {
            foreach (var column in column_list) {
                if (column.id == id) {
                    return column;
                }
            }
            return null;
        }

        public WallSegment? wall_by_id (uint id)
        {
            foreach (var wall in walls.walls ()) {
                if (wall.id == id) {
                    return wall;
                }
            }
            return null;
        }

        public Opening? opening_by_id (uint id)
        {
            foreach (var opening in walls.openings ()) {
                if (opening.id == id) {
                    return opening;
                }
            }
            return null;
        }

        // ---- Installations ---------------------------------------------

        public int installation_point_count {
            get {
                return point_list.length;
            }
        }

        public int installation_route_count {
            get {
                return route_list.length;
            }
        }

        public InstallationPoint[] installation_points ()
        {
            InstallationPoint[] copy = {};
            foreach (var point in point_list) {
                copy += point;
            }
            return copy;
        }

        public InstallationRoute[] installation_routes ()
        {
            InstallationRoute[] copy = {};
            foreach (var route in route_list) {
                copy += route;
            }
            return copy;
        }

        public InstallationPoint? installation_point_by_id (uint id)
        {
            foreach (var point in point_list) {
                if (point.id == id) {
                    return point;
                }
            }
            return null;
        }

        public InstallationRoute? installation_route_by_id (uint id)
        {
            foreach (var route in route_list) {
                if (route.id == id) {
                    return route;
                }
            }
            return null;
        }

        public InstallationPoint add_installation_point (
            InstallationPointKind kind, InstallationMount mount, double x,
            double y, double height)
        {
            var point = new InstallationPoint (kind, mount, x, y, height);
            point.id = next_installation_point_id++;
            point_list.add (point);
            return point;
        }

        public InstallationPoint add_installation_point_with_defaults (
            InstallationPointKind kind, double x, double y)
        {
            return add_installation_point (kind,
                InstallationPoint.default_mount (kind), x, y,
                InstallationPoint.default_height (kind));
        }

        public bool remove_installation_point (InstallationPoint point)
        {
            for (uint index = 0; index < point_list.length; index++) {
                if (point_list[index] == point) {
                    point_list.remove_index (index);
                    return true;
                }
            }
            return false;
        }

        public bool move_installation_point (InstallationPoint point,
            double x, double y, double height)
        {
            if (point == null || !contains_installation_point (point)
                || x != x || y != y || height != height) {
                return false;
            }
            double clamped_height = height.clamp (
                InstallationPoint.MINIMUM_HEIGHT,
                InstallationPoint.MAXIMUM_HEIGHT);
            if (Math.fabs (point.x - x) <= 1e-9
                && Math.fabs (point.y - y) <= 1e-9
                && Math.fabs (point.height - clamped_height) <= 1e-9) {
                return false;
            }
            point.x = x;
            point.y = y;
            point.height = clamped_height;
            return true;
        }

        public bool set_installation_point_mount (InstallationPoint point,
            InstallationMount mount)
        {
            if (point == null || !contains_installation_point (point)
                || point.mount == mount) {
                return false;
            }
            point.mount = mount;
            return true;
        }

        public bool set_installation_point_price (InstallationPoint point,
            double price)
        {
            if (point == null || !contains_installation_point (point)
                || price != price) {
                return false;
            }
            double clamped = Math.fmax (0.0, price);
            if (Math.fabs (point.price - clamped) <= 1e-9) {
                return false;
            }
            point.price = clamped;
            return true;
        }

        public InstallationRoute? add_installation_route (
            InstallationSystem system, InstallationVertex[] vertices,
            double radius = 0.0, double price_per_meter = 0.0)
        {
            if (vertices.length < InstallationRoute.MINIMUM_VERTICES) {
                return null;
            }
            var route = new InstallationRoute (system, vertices, radius,
                price_per_meter);
            route.id = next_installation_route_id++;
            route_list.add (route);
            return route;
        }

        public bool remove_installation_route (InstallationRoute route)
        {
            for (uint index = 0; index < route_list.length; index++) {
                if (route_list[index] == route) {
                    route_list.remove_index (index);
                    return true;
                }
            }
            return false;
        }

        public bool set_installation_route_vertex (InstallationRoute route,
            int index, double x, double y, double height)
        {
            if (route == null || !contains_installation_route (route)) {
                return false;
            }
            return route.set_vertex (index, x, y, height);
        }

        public bool add_installation_route_vertex (InstallationRoute route,
            double x, double y, double height)
        {
            if (route == null || !contains_installation_route (route)) {
                return false;
            }
            return route.add_vertex (x, y, height);
        }

        public bool remove_installation_route_vertex (InstallationRoute route,
            int index)
        {
            if (route == null || !contains_installation_route (route)) {
                return false;
            }
            return route.remove_vertex (index);
        }

        public bool set_installation_route_radius (InstallationRoute route,
            double radius)
        {
            if (route == null || !contains_installation_route (route)) {
                return false;
            }
            return route.update_radius (radius);
        }

        public bool set_installation_route_price_per_meter (
            InstallationRoute route, double price)
        {
            if (route == null || !contains_installation_route (route)) {
                return false;
            }
            return route.update_price_per_meter (price);
        }

        private bool contains_installation_point (InstallationPoint point)
        {
            for (uint index = 0; index < point_list.length; index++) {
                if (point_list[index] == point) {
                    return true;
                }
            }
            return false;
        }

        private bool contains_installation_route (InstallationRoute route)
        {
            for (uint index = 0; index < route_list.length; index++) {
                if (route_list[index] == route) {
                    return true;
                }
            }
            return false;
        }

        // ---- Undo snapshots -------------------------------------------

        // Complete editable contents of the plan: wall graph with openings
        // plus columns, furniture and installations. The editor stores one of
        // these per undo step.
        public PlanState capture_state ()
        {
            var state = walls.capture_state ();
            ColumnState[] columns = new ColumnState[column_list.length];
            int cursor = 0;
            foreach (var column in column_list) {
                columns[cursor] = {
                    column.id, column.x, column.y,
                    column.width, column.depth, column.height
                };
                cursor++;
            }
            state.columns = columns;
            state.next_column_id = next_column_id;

            FurnitureState[] furniture = new FurnitureState[furniture_list.length];
            int furniture_cursor = 0;
            foreach (var item in furniture_list) {
                furniture[furniture_cursor] = {
                    item.id,
                    (int) item.kind,
                    item.x,
                    item.y,
                    item.width,
                    item.depth,
                    item.rotation_degrees,
                    item.price,
                    item.model_id
                };
                furniture_cursor++;
            }
            state.furniture = furniture;
            state.next_furniture_id = next_furniture_id;

            InstallationPointState[] points =
                new InstallationPointState[point_list.length];
            int point_cursor = 0;
            foreach (var point in point_list) {
                points[point_cursor++] = InstallationPointState () {
                    id = point.id,
                    kind = (int) point.kind,
                    mount = (int) point.mount,
                    x = point.x,
                    y = point.y,
                    height = point.height,
                    price = point.price,
                    model_id = point.model_id
                };
            }
            state.installation_points = points;
            state.next_installation_point_id = next_installation_point_id;

            InstallationRouteState[] routes =
                new InstallationRouteState[route_list.length];
            int route_cursor = 0;
            foreach (var route in route_list) {
                routes[route_cursor++] = InstallationRouteState () {
                    id = route.id,
                    system = (int) route.system,
                    radius = route.radius,
                    price_per_meter = route.price_per_meter,
                    vertices = route.vertices ()
                };
            }
            state.installation_routes = routes;
            state.next_installation_route_id = next_installation_route_id;
            return state;
        }

        public void restore_state (PlanState state)
        {
            walls.restore_state (state);
            column_list = new GLib.GenericArray<Column> ();
            foreach (var column_state in state.columns) {
                var column = new Column.with_dimensions (column_state.x, column_state.y,
                    column_state.width, column_state.depth, column_state.height);
                column.id = column_state.id;
                column_list.add (column);
            }
            next_column_id = state.next_column_id;

            furniture_list = new GLib.GenericArray<Furniture> ();
            foreach (var furniture_state in state.furniture) {
                var item = new Furniture.with_dimensions (
                    (FurnitureKind) furniture_state.kind,
                    furniture_state.x, furniture_state.y,
                    furniture_state.width, furniture_state.depth);
                item.id = furniture_state.id;
                item.rotation_degrees = furniture_state.rotation_degrees;
                item.price = furniture_state.price;
                item.model_id = furniture_state.model_id;
                if (item.model_id.length > 0) {
                    var model = model_lookup (item.model_id);
                    if (model != null) {
                        item.apply_model_footprint (model);
                    }
                }
                furniture_list.add (item);
            }
            next_furniture_id = state.next_furniture_id;

            point_list = new GLib.GenericArray<InstallationPoint> ();
            foreach (var point_state in state.installation_points) {
                var point = new InstallationPoint (
                    (InstallationPointKind) point_state.kind,
                    (InstallationMount) point_state.mount,
                    point_state.x, point_state.y, point_state.height);
                point.id = point_state.id;
                point.price = point_state.price;
                point.model_id = point_state.model_id;
                point_list.add (point);
            }
            next_installation_point_id = state.next_installation_point_id;

            route_list = new GLib.GenericArray<InstallationRoute> ();
            foreach (var route_state in state.installation_routes) {
                var route = new InstallationRoute (
                    (InstallationSystem) route_state.system,
                    route_state.vertices, route_state.radius,
                    route_state.price_per_meter);
                route.id = route_state.id;
                route_list.add (route);
            }
            next_installation_route_id = state.next_installation_route_id;
        }
    }
}
