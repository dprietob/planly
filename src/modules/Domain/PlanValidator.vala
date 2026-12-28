namespace Planly.Domain {

    // Category of a geometric warning produced by PlanValidator.
    public enum PlanWarningKind
    {
        NEEDS_WALL = 0,
        OUTSIDE_ROOM = 1,
        OBSTRUCTS_DOOR = 2,
        OBSTRUCTS_WINDOW = 3,
        BLOCKS_DOOR_SWING = 4,
        OBSTRUCTS_POINT = 5
    }

    // One geometric problem found on the plan. The warning carries ids and
    // numeric data instead of a pre-formatted string so the domain stays free
    // of presentation concerns; the editor turns it into localized text with
    // the active unit system.
    public struct PlanWarning
    {
        public PlanWarningKind kind;
        public uint furniture_id;
        public int furniture_kind;
        public uint opening_id;
        public uint wall_id;
        public double overflow;
        public uint point_id;
        public int point_kind;
    }

    // Validates furniture placement against the room and the openings. It
    // never blocks an edit: the spec asks for warnings, not constraints, so
    // the user keeps full freedom while the plan highlights the problem.
    public class PlanValidator : Object
    {

        // How far beyond a room boundary a piece may stick before it is
        // reported (5 mm).
        public const double ROOM_TOLERANCE = 0.005;

        // Extra depth on each side of an opening that counts as blocking it.
        // Furniture flush against a wall face starts exactly at the wall
        // face, so this band catches wardrobes and paintings placed in front
        // of a window or door without flagging pieces standing in the room.
        public const double OPENING_CLEARANCE = 0.10;

        // Furniture flush against a wall sits at the wall face while a wall
        // mounted point sits on the wall centreline, so the point clearance
        // follows the wall thickness plus a small margin.
        public const double POINT_CLEARANCE = 0.05;

        private const int SWING_SEGMENTS = 12;

        public static PlanWarning[] validate (FloorPlan plan)
        {
            PlanWarning[] warnings = {};
            if (plan == null) {
                return warnings;
            }

            var rooms = plan.rooms ();
            var openings = plan.walls.openings ();

            foreach (var item in plan.furniture ()) {
                PlanWarning base_warning = {
                    PlanWarningKind.NEEDS_WALL,
                    item.id,
                    (int) item.kind,
                    0,
                    0,
                    0.0,
                    0,
                    0
                };

                if (Furniture.kind_requires_wall (item.kind)
                    && plan.fitted_wall (item) == null) {
                    warnings += base_warning;
                }

                var outline = item.outline ();
                if (rooms.length > 0) {
                    var room = choose_room (rooms, item, outline);
                    if (room != null) {
                        var samples = sample_points (outline);
                        var room_polygon = room.polygon ();
                        double overflow = 0.0;
                        foreach (var point in samples) {
                            if (!PolygonMath.contains (room_polygon, point.x, point.y)) {
                                double distance = PolygonMath.distance_to_boundary (
                                    room_polygon, point.x, point.y);
                                overflow = Math.fmax (overflow, distance);
                            }
                        }
                        if (overflow > ROOM_TOLERANCE) {
                            var warning = base_warning;
                            warning.kind = PlanWarningKind.OUTSIDE_ROOM;
                            warning.overflow = overflow;
                            warnings += warning;
                        }
                    }
                }

                foreach (var opening in openings) {
                    if (opening.wall == null) {
                        continue;
                    }
                    var gap = opening.gap_outline (OPENING_CLEARANCE);
                    bool overlaps_gap = PolygonMath.polygons_overlap_interior (outline, gap);
                    if (opening.is_door) {
                        if (overlaps_gap) {
                            var warning = base_warning;
                            warning.kind = PlanWarningKind.OBSTRUCTS_DOOR;
                            warning.opening_id = opening.id;
                            warning.wall_id = opening.wall.id;
                            warnings += warning;
                        } else if (PolygonMath.polygons_overlap_interior (outline,
                            door_swing_polygon (opening))) {
                            var warning = base_warning;
                            warning.kind = PlanWarningKind.BLOCKS_DOOR_SWING;
                            warning.opening_id = opening.id;
                            warning.wall_id = opening.wall.id;
                            warnings += warning;
                        }
                    } else if (overlaps_gap) {
                        var warning = base_warning;
                        warning.kind = PlanWarningKind.OBSTRUCTS_WINDOW;
                        warning.opening_id = opening.id;
                        warning.wall_id = opening.wall.id;
                        warnings += warning;
                    }
                }

                foreach (var point in plan.installation_points ()) {
                    if (!point_can_be_blocked (point.kind)) {
                        continue;
                    }
                    if (!item.contains (point.x, point.y,
                        point_clearance (plan, point))) {
                        continue;
                    }
                    var warning = base_warning;
                    warning.kind = PlanWarningKind.OBSTRUCTS_POINT;
                    warning.point_id = point.id;
                    warning.point_kind = (int) point.kind;
                    warnings += warning;
                }
            }
            return warnings;
        }

        // Sockets, switches and faucets are the fixtures a piece of furniture
        // can physically cover in the room. Other installation elements are
        // reported by InstallationValidator instead.
        private static bool point_can_be_blocked (InstallationPointKind kind)
        {
            return kind == InstallationPointKind.SOCKET
                || kind == InstallationPointKind.SWITCH
                || kind == InstallationPointKind.FAUCET;
        }

        private static double point_clearance (FloorPlan plan,
            InstallationPoint point)
        {
            if (point.mount != InstallationMount.WALL) {
                return POINT_CLEARANCE;
            }
            foreach (var wall in plan.walls.walls ()) {
                double distance = plan.walls.distance_to_wall_body (wall,
                    point.x, point.y);
                if (distance <= POINT_CLEARANCE) {
                    return wall.thickness / 2.0 + POINT_CLEARANCE;
                }
            }
            return POINT_CLEARANCE;
        }

        private static Room? choose_room (Room[] rooms, Furniture item,
            PlanPoint[] outline)
        {
            foreach (var room in rooms) {
                if (PolygonMath.contains (room.polygon (), item.x, item.y)) {
                    return room;
                }
            }
            foreach (var room in rooms) {
                if (PolygonMath.polygons_intersect (room.polygon (), outline)) {
                    return room;
                }
            }

            // Fully outside every room: report against the closest one so the
            // warning still tells the user how far out the piece sits.
            Room? nearest = null;
            double best_distance = double.MAX;
            foreach (var room in rooms) {
                double distance = PolygonMath.polygon_distance (room.polygon (),
                    outline);
                if (distance < best_distance) {
                    best_distance = distance;
                    nearest = room;
                }
            }
            return nearest;
        }

        // Vertices plus edge midpoints; enough to measure how far a convex or
        // slightly concave footprint protrudes beyond a room boundary.
        private static PlanPoint[] sample_points (PlanPoint[] outline)
        {
            int count = outline.length;
            if (count == 0) {
                return {};
            }
            PlanPoint[] samples = new PlanPoint[count * 2];
            for (int index = 0; index < count; index++) {
                samples[index * 2] = outline[index];
                var next = outline[(index + 1) % count];
                samples[index * 2 + 1] = {
                    (outline[index].x + next.x) / 2.0,
                    (outline[index].y + next.y) / 2.0
                };
            }
            return samples;
        }

        // Quarter-circle swept by a door leaf opening towards the left face,
        // matching the swing drawn by PlanPainter.
        private static PlanPoint[] door_swing_polygon (Opening opening)
        {
            var wall = opening.wall;
            double half = wall.thickness / 2.0;
            var hinge = wall.point_at (opening.start_offset, half);
            PlanPoint[] points = new PlanPoint[SWING_SEGMENTS + 2];
            points[0] = hinge;
            double wall_radians = wall.angle_degrees * Math.PI / 180.0;
            for (int step = 0; step <= SWING_SEGMENTS; step++) {
                double sweep = (Math.PI / 2.0) * ((double) step / SWING_SEGMENTS);
                double angle = wall_radians + sweep;
                points[step + 1] = {
                    hinge.x + Math.cos (angle) * opening.width,
                    hinge.y + Math.sin (angle) * opening.width
                };
            }
            return points;
        }
    }
}
