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
    }
}
