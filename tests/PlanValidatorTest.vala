using Planly.Domain;

namespace PlanlyTests {

    public void add_plan_validator_tests ()
    {
        GLib.Test.add_func ("/domain/validator_outside_room_overflow", () => {
            WallSegment bottom;
            var plan = furniture_room_plan (out bottom);
            var inside = plan.add_furniture_with_dimensions (
                FurnitureKind.RECTANGLE, 2.0, 1.5, 1.2, 0.6);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                PlanValidator.validate (plan).length);

            // Right edge at 4.1 inside a 4 m wide room: 10 cm outside.
            var outside = plan.add_furniture_with_dimensions (
                FurnitureKind.RECTANGLE, 3.5, 1.5, 1.2, 0.6);
            var warnings = PlanValidator.validate (plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind == PlanWarningKind.OUTSIDE_ROOM);
            GLib.assert_cmpuint (outside.id, GLib.CompareOperator.EQ,
                warnings[0].furniture_id);
            GLib.assert_true (doubles_close (0.10, warnings[0].overflow, 0.001));

            // Removing the offending item clears the warning.
            plan.move_furniture (outside, 2.0, 1.5);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                PlanValidator.validate (plan).length);
        });

        GLib.Test.add_func ("/domain/validator_wall_mounted_requires_wall", () => {
            WallSegment bottom;
            var plan = furniture_room_plan (out bottom);
            var painting = plan.add_furniture (FurnitureKind.PAINTING, 2.0, 1.5);
            var warnings = PlanValidator.validate (plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind == PlanWarningKind.NEEDS_WALL);
            GLib.assert_true (warnings[0].furniture_kind
                == (int) FurnitureKind.PAINTING);

            GLib.assert_true (plan.fit_furniture_to_wall (painting, 2.0, 0.5)
                == bottom);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                PlanValidator.validate (plan).length);
        });

        GLib.Test.add_func ("/domain/validator_obstructs_door_and_window", () => {
            WallSegment bottom;
            var plan = furniture_room_plan (out bottom);
            string? error = null;
            var door = plan.walls.add_opening (bottom, OpeningKind.DOOR,
                2.0, 0.9, 2.1, 0.0, out error);
            GLib.assert_true (door != null);
            var blocker = plan.add_furniture_with_dimensions (
                FurnitureKind.RECTANGLE, 2.0, 0.12 / 2.0 + 0.3, 1.0, 0.6);

            var warnings = PlanValidator.validate (plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind == PlanWarningKind.OBSTRUCTS_DOOR);
            GLib.assert_cmpuint (door.id, GLib.CompareOperator.EQ,
                warnings[0].opening_id);
            GLib.assert_cmpuint (bottom.id, GLib.CompareOperator.EQ,
                warnings[0].wall_id);

            // A painting on the wall above the same span blocks it too.
            plan.move_furniture (blocker, 2.0, 1.5);
            var painting = plan.add_furniture (FurnitureKind.PAINTING, 2.0, 0.5);
            plan.fit_furniture_to_wall (painting, 2.0, 0.5);
            warnings = PlanValidator.validate (plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind == PlanWarningKind.OBSTRUCTS_DOOR);

            // Same geometry with a window yields the window warning.
            WallSegment other_bottom;
            var window_plan = furniture_room_plan (out other_bottom);
            var window = window_plan.walls.add_opening (other_bottom,
                OpeningKind.WINDOW, 2.0, 1.2, 1.2, 0.9, out error);
            GLib.assert_true (window != null);
            window_plan.add_furniture_with_dimensions (FurnitureKind.RECTANGLE,
                2.0, 0.12 / 2.0 + 0.3, 1.0, 0.6);
            var window_warnings = PlanValidator.validate (window_plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ,
                window_warnings.length);
            GLib.assert_true (window_warnings[0].kind
                == PlanWarningKind.OBSTRUCTS_WINDOW);
        });

        GLib.Test.add_func ("/domain/validator_obstructs_installation_points", () => {
            WallSegment bottom;
            var plan = furniture_room_plan (out bottom);
            var socket = plan.add_installation_point (
                InstallationPointKind.SOCKET, InstallationMount.WALL,
                2.0, 0.0, 0.3);
            var switch_point = plan.add_installation_point (
                InstallationPointKind.SWITCH, InstallationMount.WALL,
                1.0, 0.0, 1.1);
            var faucet = plan.add_installation_point (
                InstallationPointKind.FAUCET, InstallationMount.WALL,
                3.0, 0.0, 0.9);
            plan.add_installation_point (
                InstallationPointKind.CEILING_LAMP, InstallationMount.CEILING,
                2.0, 1.5, 2.5);

            // A cabinet flush against the wall covers the socket at its
            // centre, even though the socket sits on the wall centreline.
            var cabinet = plan.add_furniture_with_dimensions (
                FurnitureKind.RECTANGLE, 2.0, 0.12 / 2.0 + 0.3, 1.0, 0.6);
            var warnings = PlanValidator.validate (plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind
                == PlanWarningKind.OBSTRUCTS_POINT);
            GLib.assert_cmpuint (cabinet.id, GLib.CompareOperator.EQ,
                warnings[0].furniture_id);
            GLib.assert_cmpuint (socket.id, GLib.CompareOperator.EQ,
                warnings[0].point_id);
            GLib.assert_cmpint ((int) InstallationPointKind.SOCKET,
                GLib.CompareOperator.EQ, warnings[0].point_kind);

            // Moving it into the room clears the warning.
            plan.move_furniture (cabinet, 2.0, 1.5);
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ,
                PlanValidator.validate (plan).length);

            // A wide unit covers the switch and faucet too, but not the
            // ceiling lamp.
            var wide = plan.add_furniture_with_dimensions (
                FurnitureKind.RECTANGLE, 2.0, 0.12 / 2.0 + 0.3, 3.0, 0.6);
            warnings = PlanValidator.validate (plan);
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, warnings.length);
            bool found_socket = false;
            bool found_switch = false;
            bool found_faucet = false;
            foreach (var warning in warnings) {
                GLib.assert_true (warning.kind
                    == PlanWarningKind.OBSTRUCTS_POINT);
                GLib.assert_cmpuint (wide.id, GLib.CompareOperator.EQ,
                    warning.furniture_id);
                if (warning.point_id == socket.id) {
                    found_socket = true;
                } else if (warning.point_id == switch_point.id) {
                    found_switch = true;
                } else if (warning.point_id == faucet.id) {
                    found_faucet = true;
                }
            }
            GLib.assert_true (found_socket && found_switch && found_faucet);
        });

        GLib.Test.add_func ("/domain/validator_door_swing", () => {
            WallSegment bottom;
            var plan = furniture_room_plan (out bottom);
            string? error = null;
            var door = plan.walls.add_opening (bottom, OpeningKind.DOOR,
                2.0, 0.9, 2.1, 0.0, out error);
            GLib.assert_true (door != null);

            // Beyond the 10 cm opening clearance but inside the door swing.
            plan.add_furniture_with_dimensions (FurnitureKind.RECTANGLE,
                2.15, 0.6, 0.3, 0.3);
            var warnings = PlanValidator.validate (plan);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, warnings.length);
            GLib.assert_true (warnings[0].kind
                == PlanWarningKind.BLOCKS_DOOR_SWING);
        });
    }
}
