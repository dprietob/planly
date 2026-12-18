namespace Planly.Domain {

    // A floor plan document: the wall graph plus the settings that belong
    // to the plan itself. Units are not stored here on purpose — metric or
    // imperial is a global application preference, not project data.
    public class FloorPlan : Object
    {

        public const double DEFAULT_PIXELS_PER_METER = 100.0;
        public const double MINIMUM_PIXELS_PER_METER = 10.0;
        public const double MAXIMUM_PIXELS_PER_METER = 1000.0;

        private double pixels_per_meter_value = DEFAULT_PIXELS_PER_METER;
        private double orientation_value = 0.0;
        private double default_thickness_value = WallSegment.DEFAULT_THICKNESS;
        private double default_height_value = WallSegment.DEFAULT_HEIGHT;

        private GLib.GenericArray<Column> column_list = new GLib.GenericArray<Column> ();
        private uint next_column_id = 1;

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

        // Axis-aligned bounds of the plan in meters: wall nodes and
        // columns. All zeros when the plan is empty.
        public void bounds (out double minimum_x, out double minimum_y,
            out double maximum_x, out double maximum_y)
        {
            walls.bounds (out minimum_x, out minimum_y, out maximum_x, out maximum_y);
            bool has_content = walls.node_count > 0 || column_list.length > 0;
            if (walls.node_count == 0) {
                minimum_x = 0.0;
                minimum_y = 0.0;
                maximum_x = 0.0;
                maximum_y = 0.0;
            }
            if (column_list.length > 0) {
                double first_x;
                double first_y;
                double last_x;
                double last_y;
                var first_column = column_list[0];
                first_x = first_column.minimum_x;
                first_y = first_column.minimum_y;
                last_x = first_column.maximum_x;
                last_y = first_column.maximum_y;
                foreach (var column in column_list) {
                    first_x = Math.fmin (first_x, column.minimum_x);
                    first_y = Math.fmin (first_y, column.minimum_y);
                    last_x = Math.fmax (last_x, column.maximum_x);
                    last_y = Math.fmax (last_y, column.maximum_y);
                }
                if (!has_content || walls.node_count == 0) {
                    minimum_x = first_x;
                    minimum_y = first_y;
                    maximum_x = last_x;
                    maximum_y = last_y;
                } else {
                    minimum_x = Math.fmin (minimum_x, first_x);
                    minimum_y = Math.fmin (minimum_y, first_y);
                    maximum_x = Math.fmax (maximum_x, last_x);
                    maximum_y = Math.fmax (maximum_y, last_y);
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
        // plus columns. The editor stores one of these per undo step.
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
        }
    }
}
