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

        private GLib.GenericArray<Column> column_list = new GLib.GenericArray<Column> ();
        private GLib.GenericArray<Furniture> furniture_list = new GLib.GenericArray<Furniture> ();
        private uint next_column_id = 1;
        private uint next_furniture_id = 1;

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

        // ---- Undo snapshots -------------------------------------------

        // Complete editable contents of the plan: wall graph with openings
        // plus columns and furniture. The editor stores one of these per
        // undo step.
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
                    item.price
                };
                furniture_cursor++;
            }
            state.furniture = furniture;
            state.next_furniture_id = next_furniture_id;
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
                furniture_list.add (item);
            }
            next_furniture_id = state.next_furniture_id;
        }
    }
}
