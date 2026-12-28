namespace Planly.Domain {

    // Kind of wall opening. Doors reach the floor and windows sit at a sill
    // above it; both cut a rectangular hole through the wall body.
    public enum OpeningKind
    {
        DOOR = 0,
        WINDOW = 1
    }

    // A door or window hosted by a wall. The opening stores its position
    // along the wall centreline as an offset from the wall start, so it
    // follows the wall when the wall is moved, rotated or resized.
    public class Opening : Object
    {

        public const double DOOR_DEFAULT_WIDTH = 0.9;
        public const double DOOR_DEFAULT_HEIGHT = 2.1;
        public const double WINDOW_DEFAULT_WIDTH = 1.2;
        public const double WINDOW_DEFAULT_HEIGHT = 1.2;
        public const double WINDOW_DEFAULT_SILL = 0.9;
        public const double MINIMUM_WIDTH = 0.1;
        public const double MINIMUM_HEIGHT = 0.1;
        public const double MINIMUM_SILL = 0.0;

        // Identifier assigned by the wall graph. Zero while detached.
        public uint id { get; internal set; default = 0; }

        public OpeningKind kind { get; construct; }

        public WallSegment wall { get; internal set; }

        // Distance from wall.start to the centre of the opening.
        public double offset { get; internal set; default = 0.0; }
        public double width { get; internal set; default = DOOR_DEFAULT_WIDTH; }
        public double height { get; internal set; default = DOOR_DEFAULT_HEIGHT; }
        public double sill { get; internal set; default = 0.0; }

        // Imported or bundled 3D model rendered in place of the flat panel.
        public string model_id { get; internal set; default = ""; }

        public Opening (OpeningKind kind, WallSegment wall)
        {
            Object (kind: kind);
            this.wall = wall;
        }

        public bool is_door {
            get {
                return kind == OpeningKind.DOOR;
            }
        }

        // Offset of the first jamb from wall.start.
        public double start_offset {
            get {
                return offset - width / 2.0;
            }
        }

        // Offset of the second jamb from wall.start.
        public double end_offset {
            get {
                return offset + width / 2.0;
            }
        }

        // Height of the opening top above the floor.
        public double top {
            get {
                return sill + height;
            }
        }

        // Centre of the opening on the wall centreline.
        public PlanPoint center ()
        {
            return wall.point_at (offset, 0.0);
        }

        // Rectangle covering the cut in the wall. extra_depth widens the cut
        // beyond the wall faces so the hole also breaks the outlines.
        public PlanPoint[] gap_outline (double extra_depth)
        {
            double half = wall.thickness / 2.0 + extra_depth;
            return {
                wall.point_at (start_offset, half),
                wall.point_at (end_offset, half),
                wall.point_at (end_offset, -half),
                wall.point_at (start_offset, -half)
            };
        }

        // True when the point falls inside the opening projected through the
        // wall body, expanded by tolerance.
        public bool contains (double x, double y, double tolerance)
        {
            if (wall == null) {
                return false;
            }
            double along = wall.offset_at (x, y);
            double side = wall.lateral_at (x, y);
            return along >= start_offset - tolerance
                && along <= end_offset + tolerance
                && Math.fabs (side) <= wall.thickness / 2.0 + tolerance;
        }

        public static double default_width (OpeningKind kind)
        {
            return kind == OpeningKind.WINDOW
                ? WINDOW_DEFAULT_WIDTH : DOOR_DEFAULT_WIDTH;
        }

        public static double default_height (OpeningKind kind)
        {
            return kind == OpeningKind.WINDOW
                ? WINDOW_DEFAULT_HEIGHT : DOOR_DEFAULT_HEIGHT;
        }

        public static double default_sill (OpeningKind kind)
        {
            return kind == OpeningKind.WINDOW ? WINDOW_DEFAULT_SILL : 0.0;
        }
    }
}
