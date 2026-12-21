namespace Planly.Domain {

    // Category of a geometric warning produced for an installation.
    public enum InstallationWarningKind
    {
        POINT_NEEDS_WALL = 0,
        POINT_TOO_HIGH = 1,
        ROUTE_NEEDS_WALLS = 2
    }

    // One problem found on an installation point or route. Like the
    // furniture warnings, these never block edits; they only tell the user
    // where a point or conduit is missing support.
    public struct InstallationWarning
    {
        public InstallationWarningKind kind;
        public uint point_id;
        public uint route_id;
    }

    // Validates installation points against the wall graph. Routes are
    // allowed to run along walls, ceilings and floors, but the specification
    // requires that walls exist before routing cables or pipes.
    public class InstallationValidator : Object
    {

        public const double WALL_MOUNT_TOLERANCE = 0.05;

        public static InstallationWarning[] validate (FloorPlan plan)
        {
            InstallationWarning[] warnings = {};
            if (plan == null) {
                return warnings;
            }

            foreach (var point in plan.installation_points ()) {
                if (point.mount != InstallationMount.WALL) {
                    continue;
                }
                bool inside_wall = false;
                bool below_top = false;
                foreach (var wall in plan.walls.walls ()) {
                    double distance = plan.walls.distance_to_wall_body (wall,
                        point.x, point.y);
                    if (distance <= WALL_MOUNT_TOLERANCE) {
                        inside_wall = true;
                        if (point.height <= wall.height + 1e-6) {
                            below_top = true;
                        }
                    }
                }
                if (!inside_wall) {
                    warnings += InstallationWarning () {
                        kind = InstallationWarningKind.POINT_NEEDS_WALL,
                        point_id = point.id,
                        route_id = 0
                    };
                } else if (!below_top) {
                    warnings += InstallationWarning () {
                        kind = InstallationWarningKind.POINT_TOO_HIGH,
                        point_id = point.id,
                        route_id = 0
                    };
                }
            }

            if (plan.walls.wall_count == 0) {
                foreach (var route in plan.installation_routes ()) {
                    warnings += InstallationWarning () {
                        kind = InstallationWarningKind.ROUTE_NEEDS_WALLS,
                        point_id = 0,
                        route_id = route.id
                    };
                }
            }
            return warnings;
        }
    }
}
