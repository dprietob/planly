using Planly.Domain;

namespace Planly.Editor {

    // Transient overlay information the view hands to the painter: what the
    // pointer is over and where it snapped. Keeping it here avoids the
    // painter reaching into widget state.
    public class PlanPaintState : Object
    {
        public WallSegment? hover_wall { get; set; default = null; }
        public Planly.Domain.Node? hover_node { get; set; default = null; }
        public Opening? hover_opening { get; set; default = null; }
        public Column? hover_column { get; set; default = null; }
        public Furniture? hover_furniture { get; set; default = null; }
        public InstallationPoint? hover_installation_point { get; set; default = null; }
        public InstallationRoute? hover_installation_route { get; set; default = null; }
        public SnapResult? snap { get; set; default = null; }
        public bool show_snap { get; set; default = false; }
        public double cursor_x { get; set; default = 0.0; }
        public double cursor_y { get; set; default = 0.0; }
        public bool show_cursor { get; set; default = false; }
    }

    // Draws the plan with Cairo: grid, rooms, wall bodies, dimensions,
    // angles, vertices, the live wall preview, snapping feedback and the
    // north arrow. It reads the document and the camera and never mutates
    // anything, so every frame is just a function of the current state.
    public class PlanPainter : Object
    {

        private const double LABEL_FONT_SIZE = 11.0;
        private const double LABEL_PADDING = 4.0;
        private const double DIMENSION_OFFSET = 18.0;
        private const double NODE_RADIUS = 3.5;
        private const double NODE_SELECTED_RADIUS = 5.5;
        private const double ANGLE_RADIUS = 22.0;
        private const double POINT_EPSILON = 1e-6;

        private ColorTheme theme;

        public PlanPainter (ColorTheme theme)
        {
            this.theme = theme;
        }

        public void paint (Cairo.Context cr, int width, int height,
            EditorController controller, PlanPaintState state)
        {
            paint_render (cr, width, height, controller, state,
                controller.camera, theme.active, true);
        }

        // Parameterized rendering shared by the interactive view and the
        // exporter. With interactive=false the plan is drawn clean: no
        // grid, selection highlights, draft, snap feedback or hints, using
        // the given camera and palette (the exporter fits its own camera to
        // the page and forces the light palette for print).
        public void paint_render (Cairo.Context cr, int width, int height,
            EditorController controller, PlanPaintState? state,
            PlanCamera camera, ThemeColorSet palette, bool interactive)
        {
            palette.canvas_background.apply (cr);
            cr.paint ();

            if (interactive) {
                paint_grid (cr, width, height, camera, palette);
            }
            paint_rooms (cr, controller, camera, palette);
            paint_furniture (cr, controller, state, camera, palette, interactive);
            paint_walls (cr, controller, state, camera, palette, interactive);
            paint_openings (cr, controller, state, camera, palette, interactive);
            paint_columns (cr, controller, state, camera, palette, interactive);
            paint_installations (cr, controller, state, camera, palette,
                interactive);
            paint_dimensions (cr, controller, camera, palette, interactive);
            paint_angles (cr, controller, camera, palette);
            paint_nodes (cr, controller, state, camera, palette, interactive);

            if (interactive) {
                paint_draft (cr, controller, camera, palette);
                if (state != null) {
                    paint_route_draft (cr, controller, state, camera, palette);
                    paint_snap (cr, state, camera, palette);
                }
                paint_north (cr, width, controller, palette);

                if (controller.plan.walls.wall_count == 0 && controller.draft == null) {
                    paint_empty_hint (cr, width, height, palette);
                }
            }
        }

        private void paint_grid (Cairo.Context cr, int width, int height,
            PlanCamera camera, ThemeColorSet palette)
        {
            double spacing = camera.grid_spacing ();
            double pixels = spacing * camera.pixels_per_meter;
            if (pixels < 6.0) {
                return;
            }

            double left = camera.to_world_x (0.0);
            double right = camera.to_world_x (width);
            double top = camera.to_world_y (0.0);
            double bottom = camera.to_world_y (height);

            double start_x = Math.floor (left / spacing) * spacing;
            double start_y = Math.floor (top / spacing) * spacing;

            cr.set_line_width (1.0);
            for (double x = start_x; x <= right; x += spacing) {
                long index = (long) Math.round (x / spacing);
                bool major = index % 5 == 0;
                (major ? palette.grid_major : palette.grid_minor).apply (cr);
                double screen_x = Math.floor (camera.to_screen_x (x)) + 0.5;
                cr.move_to (screen_x, 0.0);
                cr.line_to (screen_x, height);
                cr.stroke ();
            }
            for (double y = start_y; y <= bottom; y += spacing) {
                long index = (long) Math.round (y / spacing);
                bool major = index % 5 == 0;
                (major ? palette.grid_major : palette.grid_minor).apply (cr);
                double screen_y = Math.floor (camera.to_screen_y (y)) + 0.5;
                cr.move_to (0.0, screen_y);
                cr.line_to (width, screen_y);
                cr.stroke ();
            }
        }

        private void paint_rooms (Cairo.Context cr, EditorController controller,
            PlanCamera camera, ThemeColorSet palette)
        {
            double pixels_per_meter = camera.pixels_per_meter;

            foreach (var room in controller.plan.rooms ()) {
                var polygon = room.polygon ();
                if (polygon.length < 3) {
                    continue;
                }

                cr.new_path ();
                cr.move_to (camera.to_screen_x (polygon[0].x),
                    camera.to_screen_y (polygon[0].y));
                for (int index = 1; index < polygon.length; index++) {
                    cr.line_to (camera.to_screen_x (polygon[index].x),
                        camera.to_screen_y (polygon[index].y));
                }
                cr.close_path ();
                var floor_finish = controller.plan.floor_material;
                AppColor room_fill = { floor_finish.red, floor_finish.green,
                    floor_finish.blue, 0.30 };
                room_fill.apply (cr);
                cr.fill ();

                // Room area, only when the room is big enough on screen to
                // hold the label comfortably.
                double screen_area = room.area * pixels_per_meter * pixels_per_meter;
                if (screen_area < 2400.0) {
                    continue;
                }
                var centroid = room.centroid ();
                draw_text (cr, controller.units.format_area (room.area),
                    camera.to_screen_x (centroid.x), camera.to_screen_y (centroid.y),
                    palette.room_text, false, LABEL_FONT_SIZE);
            }
        }

        private void paint_walls (Cairo.Context cr, EditorController controller,
            PlanPaintState? state, PlanCamera camera, ThemeColorSet palette,
            bool interactive)
        {
            var selected = controller.selected_wall;

            foreach (var wall in controller.plan.walls.walls ()) {
                var outline = wall.outline ();
                if (outline.length < 4) {
                    continue;
                }

                bool is_selected = interactive && wall == selected;
                bool is_hovered = state != null && wall == state.hover_wall
                    && !is_selected;

                path_from_outline (cr, outline, camera);

                if (is_selected) {
                    // Soft halo so the selection reads at any zoom.
                    palette.wall_selected.with_alpha (0.22).apply (cr);
                    cr.set_line_width (8.0);
                    cr.stroke_preserve ();
                    palette.wall_selected.apply (cr);
                    cr.fill_preserve ();
                    palette.wall_selected_outline.apply (cr);
                    cr.set_line_width (1.4);
                    cr.stroke ();
                } else {
                    AppColor fill = is_hovered ? palette.wall_hover : palette.wall_fill;
                    fill.apply (cr);
                    cr.fill_preserve ();
                    palette.wall_stroke.apply (cr);
                    cr.set_line_width (1.0);
                    cr.stroke ();
                }
            }
        }

        private void paint_openings (Cairo.Context cr, EditorController controller,
            PlanPaintState? state, PlanCamera camera, ThemeColorSet palette,
            bool interactive)
        {
            var selected_opening = controller.selected_opening;
            double pixels_per_meter = camera.pixels_per_meter;

            foreach (var opening in controller.plan.walls.openings ()) {
                if (opening.wall == null) {
                    continue;
                }
                var gap = opening.gap_outline (0.0);
                if (gap.length < 4) {
                    continue;
                }

                bool is_selected = interactive && opening == selected_opening;
                bool is_hovered = state != null && opening == state.hover_opening
                    && !is_selected;
                AppColor stroke = is_selected ? palette.opening_selected
                    : (is_hovered ? palette.wall_hover : palette.opening_stroke);

                path_from_outline (cr, gap, camera);
                palette.opening_fill.apply (cr);
                cr.fill ();
                if (is_selected) {
                    path_from_outline (cr, gap, camera);
                    palette.opening_selected.with_alpha (0.18).apply (cr);
                    cr.fill ();
                } else if (is_hovered) {
                    path_from_outline (cr, gap, camera);
                    palette.wall_hover.with_alpha (0.14).apply (cr);
                    cr.fill ();
                }

                path_from_outline (cr, gap, camera);
                stroke.apply (cr);
                cr.set_line_width (is_selected ? 2.2 : 1.3);
                cr.stroke ();

                var wall = opening.wall;
                double half = wall.thickness / 2.0;
                if (opening.is_door) {
                    // Door leaf and quarter-circle swing to the left face.
                    if (opening.width * pixels_per_meter >= 16.0) {
                        var hinge = wall.point_at (opening.start_offset, half);
                        var open_end = wall.point_at (opening.start_offset,
                            half + opening.width);
                        var closed_end = wall.point_at (opening.start_offset + opening.width,
                            half);

                        double direction_x = wall.end.x - wall.start.x;
                        double direction_y = wall.end.y - wall.start.y;
                        double direction_length = Math.sqrt (direction_x * direction_x
                            + direction_y * direction_y);
                        double start_angle = Math.atan2 (direction_y, direction_x);
                        // Left normal in plan coordinates is (-dy, dx).
                        double sweep = Math.PI / 2.0;
                        if (direction_length <= 0.0) {
                            start_angle = 0.0;
                            sweep = 0.0;
                        }

                        double hinge_x = camera.to_screen_x (hinge.x);
                        double hinge_y = camera.to_screen_y (hinge.y);
                        double radius = opening.width * pixels_per_meter;

                        stroke.apply (cr);
                        cr.set_line_width (is_selected ? 1.6 : 1.1);
                        cr.move_to (hinge_x, hinge_y);
                        cr.line_to (camera.to_screen_x (open_end.x),
                            camera.to_screen_y (open_end.y));
                        cr.stroke ();
                        if (sweep > 0.0) {
                            cr.arc (hinge_x, hinge_y, radius, start_angle,
                                start_angle + sweep);
                            cr.stroke ();
                        }

                        cr.arc (camera.to_screen_x (closed_end.x),
                            camera.to_screen_y (closed_end.y), 1.6, 0.0,
                            2.0 * Math.PI);
                        stroke.apply (cr);
                        cr.fill ();
                    }
                } else {
                    // Double glass line inside the wall thickness.
                    double inset = wall.thickness / 4.0;
                    cr.set_line_width (is_selected ? 1.5 : 1.0);
                    stroke.apply (cr);
                    for (int side = -1; side <= 1; side += 2) {
                        var first = wall.point_at (opening.start_offset, inset * side);
                        var second = wall.point_at (opening.end_offset, inset * side);
                        cr.move_to (camera.to_screen_x (first.x),
                            camera.to_screen_y (first.y));
                        cr.line_to (camera.to_screen_x (second.x),
                            camera.to_screen_y (second.y));
                        cr.stroke ();
                    }
                }
            }
        }

        private void paint_columns (Cairo.Context cr, EditorController controller,
            PlanPaintState? state, PlanCamera camera, ThemeColorSet palette,
            bool interactive)
        {
            var selected_column = controller.selected_column;

            foreach (var column in controller.plan.columns ()) {
                var outline = column.outline ();
                if (outline.length < 4) {
                    continue;
                }
                bool is_selected = interactive && column == selected_column;
                bool is_hovered = state != null && column == state.hover_column
                    && !is_selected;

                if (is_selected) {
                    path_from_outline (cr, outline, camera);
                    palette.column_selected.with_alpha (0.22).apply (cr);
                    cr.set_line_width (8.0);
                    cr.stroke_preserve ();
                } else {
                    path_from_outline (cr, outline, camera);
                }

                AppColor fill = is_selected ? palette.column_selected
                    : (is_hovered ? palette.column_hover : palette.column_fill);
                fill.apply (cr);
                cr.fill_preserve ();
                AppColor stroke = is_selected ? palette.opening_selected
                    : palette.column_stroke;
                stroke.apply (cr);
                cr.set_line_width (is_selected ? 1.8 : 1.2);
                cr.stroke ();
            }
        }

        private void paint_furniture (Cairo.Context cr, EditorController controller,
            PlanPaintState? state, PlanCamera camera, ThemeColorSet palette,
            bool interactive)
        {
            var selected = controller.selected_furniture;
            var warnings = PlanValidator.validate (controller.plan);

            foreach (var item in controller.plan.furniture ()) {
                var outline = item.outline ();
                if (outline.length < 3) {
                    continue;
                }

                bool is_selected = interactive && item == selected;
                bool is_hovered = state != null && item == state.hover_furniture
                    && !is_selected;
                bool has_warning = false;
                bool outside_room = false;
                double overflow = 0.0;
                foreach (var warning in warnings) {
                    if (warning.furniture_id == item.id) {
                        has_warning = true;
                        if (warning.kind == PlanWarningKind.OUTSIDE_ROOM) {
                            outside_room = true;
                            overflow = Math.fmax (overflow, warning.overflow);
                        }
                    }
                }

                path_from_outline (cr, outline, camera);
                if (is_selected) {
                    palette.furniture_selected.with_alpha (0.22).apply (cr);
                    cr.set_line_width (8.0);
                    cr.stroke_preserve ();
                }

                AppColor fill;
                if (outside_room) {
                    fill = palette.furniture_warning.with_alpha (0.38);
                } else if (is_selected) {
                    fill = palette.furniture_selected.with_alpha (0.28);
                } else if (is_hovered) {
                    fill = palette.furniture_hover.with_alpha (0.24);
                } else {
                    fill = palette.furniture_fill;
                }
                fill.apply (cr);
                cr.fill_preserve ();

                AppColor stroke = is_selected ? palette.furniture_selected
                    : (is_hovered ? palette.furniture_hover
                        : palette.furniture_stroke);
                stroke.apply (cr);
                cr.set_line_width (is_selected ? 1.8 : 1.1);
                cr.stroke ();

                if (has_warning) {
                    path_from_outline (cr, outline, camera);
                    palette.furniture_warning.apply (cr);
                    cr.set_line_width (2.0);
                    cr.stroke ();
                }
                if (outside_room) {
                    double min_screen_x = camera.to_screen_x (outline[0].x);
                    double max_screen_x = min_screen_x;
                    double min_screen_y = camera.to_screen_y (outline[0].y);
                    foreach (var point in outline) {
                        double screen_x = camera.to_screen_x (point.x);
                        double screen_y = camera.to_screen_y (point.y);
                        min_screen_x = Math.fmin (min_screen_x, screen_x);
                        max_screen_x = Math.fmax (max_screen_x, screen_x);
                        min_screen_y = Math.fmin (min_screen_y, screen_y);
                    }
                    draw_text (cr, _("Outside room by %s").printf (
                        controller.units.format_excess (overflow)),
                        (min_screen_x + max_screen_x) * 0.5,
                        min_screen_y - 11.0,
                        palette.furniture_warning, true, 11.0);
                }
            }
        }

        private static AppColor route_system_color (InstallationSystem system)
        {
            switch (system) {
            case InstallationSystem.NETWORK:
                return { 0.24, 0.53, 0.86, 0.90 };
            case InstallationSystem.PLUMBING:
                return { 0.80, 0.29, 0.24, 0.90 };
            case InstallationSystem.DRAINAGE:
                return { 0.44, 0.46, 0.48, 0.90 };
            default:
                return { 0.91, 0.52, 0.16, 0.90 };
            }
        }

        private static AppColor installation_point_color (
            InstallationPointKind kind)
        {
            switch (kind) {
            case InstallationPointKind.NETWORK_OUTLET:
                return { 0.27, 0.56, 0.86, 0.95 };
            case InstallationPointKind.WATER_INLET:
            case InstallationPointKind.VALVE:
                return { 0.80, 0.28, 0.24, 0.95 };
            case InstallationPointKind.CEILING_LAMP:
                return { 0.95, 0.78, 0.25, 0.95 };
            case InstallationPointKind.JUNCTION_BOX:
                return { 0.91, 0.55, 0.22, 0.95 };
            case InstallationPointKind.FAUCET:
            case InstallationPointKind.DRAIN:
            case InstallationPointKind.PLUMBING_FIXTURE:
                return { 0.62, 0.66, 0.70, 0.95 };
            default:
                return { 0.55, 0.58, 0.62, 0.95 };
            }
        }

        private void paint_installations (Cairo.Context cr,
            EditorController controller, PlanPaintState? state,
            PlanCamera camera, ThemeColorSet palette, bool interactive)
        {
            var selected_route = controller.selected_installation_route;
            var selected_point = controller.selected_installation_point;

            foreach (var route in controller.plan.installation_routes ()) {
                var vertices = route.vertices ();
                if (vertices.length == 0) {
                    continue;
                }
                bool is_selected = interactive && route == selected_route;
                bool is_hovered = state != null
                    && route == state.hover_installation_route && !is_selected;
                if (is_selected || is_hovered) {
                    var highlight = is_selected ? palette.furniture_selected
                        : palette.wall_hover;
                    highlight.with_alpha (0.28).apply (cr);
                    cr.set_line_width (Math.fmax (8.0,
                        route.radius * 2.0 * camera.pixels_per_meter + 5.0));
                    cr.set_line_cap (Cairo.LineCap.ROUND);
                    cr.move_to (camera.to_screen_x (vertices[0].x),
                        camera.to_screen_y (vertices[0].y));
                    for (int index = 1; index < vertices.length; index++) {
                        cr.line_to (camera.to_screen_x (vertices[index].x),
                            camera.to_screen_y (vertices[index].y));
                    }
                    cr.stroke ();
                }

                route_system_color (route.system).apply (cr);
                cr.set_line_width (Math.fmax (2.0,
                    route.radius * 2.0 * camera.pixels_per_meter));
                cr.set_line_cap (Cairo.LineCap.ROUND);
                cr.move_to (camera.to_screen_x (vertices[0].x),
                    camera.to_screen_y (vertices[0].y));
                for (int index = 1; index < vertices.length; index++) {
                    cr.line_to (camera.to_screen_x (vertices[index].x),
                        camera.to_screen_y (vertices[index].y));
                }
                cr.stroke ();

                for (int index = 0; index < vertices.length; index++) {
                    double x = camera.to_screen_x (vertices[index].x);
                    double y = camera.to_screen_y (vertices[index].y);
                    cr.arc (x, y, is_selected ? 4.0 : 3.0, 0.0, 2.0 * Math.PI);
                    route_system_color (route.system).apply (cr);
                    cr.fill_preserve ();
                    palette.label_background.apply (cr);
                    cr.set_line_width (1.0);
                    cr.stroke ();
                }
            }

            foreach (var point in controller.plan.installation_points ()) {
                bool is_selected = interactive && point == selected_point;
                bool is_hovered = state != null
                    && point == state.hover_installation_point && !is_selected;
                double x = camera.to_screen_x (point.x);
                double y = camera.to_screen_y (point.y);
                double radius = is_selected ? 8.0 : (is_hovered ? 7.0 : 5.5);

                if (is_selected) {
                    palette.furniture_selected.with_alpha (0.28).apply (cr);
                    cr.arc (x, y, radius + 4.0, 0.0, 2.0 * Math.PI);
                    cr.fill ();
                }

                installation_point_color (point.kind).apply (cr);
                cr.arc (x, y, radius, 0.0, 2.0 * Math.PI);
                cr.fill_preserve ();
                palette.wall_stroke.apply (cr);
                cr.set_line_width (is_selected ? 1.8 : 1.1);
                cr.stroke ();

                // A small inner dot distinguishes mounted markers from the
                // node circles used for wall vertices.
                cr.arc (x, y, radius * 0.35, 0.0, 2.0 * Math.PI);
                palette.label_background.apply (cr);
                cr.fill ();
            }
        }

        private void paint_route_draft (Cairo.Context cr,
            EditorController controller, PlanPaintState state,
            PlanCamera camera, ThemeColorSet palette)
        {
            if (!controller.is_drawing_route) {
                return;
            }
            var vertices = controller.route_draft_vertices ();
            var color = route_system_color (
                controller.installation_route_system);
            color.with_alpha (0.85).apply (cr);
            cr.set_line_width (2.5);
            cr.set_line_cap (Cairo.LineCap.ROUND);
            cr.move_to (camera.to_screen_x (vertices[0].x),
                camera.to_screen_y (vertices[0].y));
            for (int index = 1; index < vertices.length; index++) {
                cr.line_to (camera.to_screen_x (vertices[index].x),
                    camera.to_screen_y (vertices[index].y));
            }
            if (state.show_cursor) {
                cr.line_to (camera.to_screen_x (state.cursor_x),
                    camera.to_screen_y (state.cursor_y));
            }
            cr.stroke ();

            for (int index = 0; index < vertices.length; index++) {
                double x = camera.to_screen_x (vertices[index].x);
                double y = camera.to_screen_y (vertices[index].y);
                cr.arc (x, y, 4.0, 0.0, 2.0 * Math.PI);
                color.apply (cr);
                cr.fill_preserve ();
                palette.label_background.apply (cr);
                cr.set_line_width (1.2);
                cr.stroke ();
            }

            if (vertices.length >= 1) {
                double total = 0.0;
                for (int index = 1; index < vertices.length; index++) {
                    double dx = vertices[index].x - vertices[index - 1].x;
                    double dy = vertices[index].y - vertices[index - 1].y;
                    total += Math.sqrt (dx * dx + dy * dy);
                }
                if (state.show_cursor) {
                    double dx = state.cursor_x - vertices[vertices.length - 1].x;
                    double dy = state.cursor_y - vertices[vertices.length - 1].y;
                    total += Math.sqrt (dx * dx + dy * dy);
                }
                draw_text (cr,
                    _("Route · %s").printf (
                        controller.units.format_length (total)),
                    camera.to_screen_x (vertices[vertices.length - 1].x)
                        + 70.0,
                    camera.to_screen_y (vertices[vertices.length - 1].y) - 16.0,
                    palette.label_text, false, 11.0);
            }
        }

        private void paint_dimensions (Cairo.Context cr, EditorController controller,
            PlanCamera camera, ThemeColorSet palette, bool interactive)
        {
            var selected = controller.selected_wall;

            foreach (var wall in controller.plan.walls.walls ()) {
                double start_x = camera.to_screen_x (wall.start.x);
                double start_y = camera.to_screen_y (wall.start.y);
                double end_x = camera.to_screen_x (wall.end.x);
                double end_y = camera.to_screen_y (wall.end.y);
                double screen_length = Math.sqrt ((end_x - start_x) * (end_x - start_x)
                    + (end_y - start_y) * (end_y - start_y));
                if (screen_length < 34.0) {
                    continue;
                }

                bool is_selected = interactive && wall == selected;
                double angle = Math.atan2 (end_y - start_y, end_x - start_x);
                if (angle > Math.PI / 2.0 || angle < -Math.PI / 2.0) {
                    angle += Math.PI;
                }

                cr.save ();
                cr.translate ((start_x + end_x) / 2.0, (start_y + end_y) / 2.0);
                cr.rotate (angle);
                cr.translate (0.0, -DIMENSION_OFFSET);
                draw_label (cr, controller.units.format_length (wall.length), 0.0, 0.0,
                    palette, is_selected);
                cr.restore ();
            }
        }

        private void paint_angles (Cairo.Context cr, EditorController controller,
            PlanCamera camera, ThemeColorSet palette)
        {
            double pixels_per_meter = camera.pixels_per_meter;

            foreach (var node in controller.plan.walls.nodes ()) {
                var attached = controller.plan.walls.walls_at (node);
                if (attached.length < 2) {
                    continue;
                }

                double node_x = camera.to_screen_x (node.x);
                double node_y = camera.to_screen_y (node.y);

                for (uint first = 0; first < attached.length; first++) {
                    for (uint second = first + 1; second < attached.length; second++) {
                        var first_end = attached[first].other_end (node);
                        var second_end = attached[second].other_end (node);
                        if (first_end == null || second_end == null) {
                            continue;
                        }

                        // Short walls make angle annotations unreadable.
                        double first_length = attached[first].length * pixels_per_meter;
                        double second_length = attached[second].length * pixels_per_meter;
                        if (first_length < 26.0 || second_length < 26.0) {
                            continue;
                        }

                        double angle = WallSegment.angle_between (node, first_end,
                            second_end);
                        if (Math.fabs (angle - 180.0) < 0.5) {
                            continue;
                        }

                        double first_ray = Math.atan2 (
                            camera.to_screen_y (first_end.y) - node_y,
                            camera.to_screen_x (first_end.x) - node_x);
                        double second_ray = Math.atan2 (
                            camera.to_screen_y (second_end.y) - node_y,
                            camera.to_screen_x (second_end.x) - node_x);

                        double start = first_ray;
                        double delta = second_ray - first_ray;
                        while (delta > Math.PI) {
                            delta -= 2.0 * Math.PI;
                        }
                        while (delta < -Math.PI) {
                            delta += 2.0 * Math.PI;
                        }
                        if (delta < 0.0) {
                            start = second_ray;
                            delta = -delta;
                        }

                        palette.angle_arc.apply (cr);
                        cr.set_line_width (1.2);
                        cr.arc (node_x, node_y, ANGLE_RADIUS, start, start + delta);
                        cr.stroke ();

                        double bisector = start + delta / 2.0;
                        double label_x = node_x + Math.cos (bisector) * (ANGLE_RADIUS + 14.0);
                        double label_y = node_y + Math.sin (bisector) * (ANGLE_RADIUS + 14.0);
                        draw_text (cr, controller.units.format_angle (angle),
                            label_x, label_y, palette.angle_text, false, 10.0);
                    }
                }
            }
        }

        private void paint_nodes (Cairo.Context cr, EditorController controller,
            PlanPaintState? state, PlanCamera camera, ThemeColorSet palette,
            bool interactive)
        {
            var selected_node = controller.selected_node;
            var selected_wall = controller.selected_wall;

            foreach (var node in controller.plan.walls.nodes ()) {
                double x = camera.to_screen_x (node.x);
                double y = camera.to_screen_y (node.y);

                bool is_selected = interactive && (node == selected_node
                    || (selected_wall != null && selected_wall.touches (node)));
                bool is_hovered = state != null && node == state.hover_node;
                double radius = is_selected ? NODE_SELECTED_RADIUS : NODE_RADIUS;

                AppColor fill = is_selected ? palette.node_selected : palette.node_fill;
                if (is_hovered && !is_selected) {
                    fill = palette.node_hover;
                }

                cr.arc (x, y, radius, 0.0, 2.0 * Math.PI);
                fill.apply (cr);
                cr.fill_preserve ();
                palette.node_stroke.apply (cr);
                cr.set_line_width (1.2);
                cr.stroke ();
            }
        }

        private void paint_draft (Cairo.Context cr, EditorController controller,
            PlanCamera camera, ThemeColorSet palette)
        {
            var draft = controller.draft;
            if (draft == null) {
                return;
            }

            var start = draft.start;
            var wall = new WallSegment.with_dimensions (start,
                new Planly.Domain.Node (draft.end_x, draft.end_y), controller.plan.default_thickness,
                controller.plan.default_height);
            var outline = wall.outline ();
            if (outline.length >= 4) {
                path_from_outline (cr, outline, camera);
                palette.preview_fill.apply (cr);
                cr.fill_preserve ();
                palette.preview_stroke.apply (cr);
                cr.set_line_width (1.4);
                cr.stroke ();
            }

            double start_x = camera.to_screen_x (start.x);
            double start_y = camera.to_screen_y (start.y);
            double end_x = camera.to_screen_x (draft.end_x);
            double end_y = camera.to_screen_y (draft.end_y);
            double screen_length = Math.sqrt ((end_x - start_x) * (end_x - start_x)
                + (end_y - start_y) * (end_y - start_y));
            if (screen_length < 8.0) {
                return;
            }

            double angle = Math.atan2 (end_y - start_y, end_x - start_x);
            if (angle > Math.PI / 2.0 || angle < -Math.PI / 2.0) {
                angle += Math.PI;
            }
            string text = "%s · %s".printf (
                controller.units.format_length (draft.length),
                controller.units.format_angle (draft.angle_degrees));

            cr.save ();
            cr.translate ((start_x + end_x) / 2.0, (start_y + end_y) / 2.0);
            cr.rotate (angle);
            cr.translate (0.0, -DIMENSION_OFFSET);
            draw_label (cr, text, 0.0, 0.0, palette, true);
            cr.restore ();
        }

        private void paint_snap (Cairo.Context cr, PlanPaintState state,
            PlanCamera camera, ThemeColorSet palette)
        {
            if (!state.show_snap || state.snap == null) {
                return;
            }

            double x = camera.to_screen_x (state.snap.x);
            double y = camera.to_screen_y (state.snap.y);

            if (state.show_cursor && state.snap.kind != SnapKind.GRID
                && state.snap.kind != SnapKind.NONE) {
                double cursor_x = camera.to_screen_x (state.cursor_x);
                double cursor_y = camera.to_screen_y (state.cursor_y);
                double distance = Math.sqrt ((cursor_x - x) * (cursor_x - x)
                    + (cursor_y - y) * (cursor_y - y));
                if (distance > 3.0) {
                    double[] dashes = { 4.0, 4.0 };
                    cr.set_dash (dashes, 0.0);
                    palette.snap_line.apply (cr);
                    cr.set_line_width (1.0);
                    cr.move_to (cursor_x, cursor_y);
                    cr.line_to (x, y);
                    cr.stroke ();
                    cr.set_dash (null, 0.0);
                }
            }

            palette.snap_marker.apply (cr);
            cr.set_line_width (1.6);
            if (state.snap.kind == SnapKind.WALL) {
                // A diamond marks adhesion to the body of a wall.
                cr.move_to (x, y - 7.0);
                cr.line_to (x + 7.0, y);
                cr.line_to (x, y + 7.0);
                cr.line_to (x - 7.0, y);
                cr.close_path ();
                cr.stroke ();
            } else {
                cr.arc (x, y, 6.0, 0.0, 2.0 * Math.PI);
                cr.stroke ();
                cr.arc (x, y, 1.8, 0.0, 2.0 * Math.PI);
                cr.fill ();
            }
        }

        private void paint_north (Cairo.Context cr, int width,
            EditorController controller, ThemeColorSet palette)
        {
            double center_x = width - 44.0;
            double center_y = 44.0;
            double radius = 22.0;

            cr.arc (center_x, center_y, radius, 0.0, 2.0 * Math.PI);
            palette.label_background.apply (cr);
            cr.fill_preserve ();
            palette.dimension_line.apply (cr);
            cr.set_line_width (1.0);
            cr.stroke ();

            double bearing = controller.plan.orientation_degrees * Math.PI / 180.0;
            double direction_x = -Math.sin (bearing);
            double direction_y = -Math.cos (bearing);

            double tip_x = center_x + direction_x * (radius - 6.0);
            double tip_y = center_y + direction_y * (radius - 6.0);

            palette.north_arrow.apply (cr);
            cr.set_line_width (2.0);
            cr.move_to (center_x - direction_x * 4.0, center_y - direction_y * 4.0);
            cr.line_to (tip_x, tip_y);
            cr.stroke ();

            // Arrowhead
            double perpendicular_x = -direction_y;
            double perpendicular_y = direction_x;
            cr.move_to (tip_x, tip_y);
            cr.line_to (tip_x - direction_x * 6.0 + perpendicular_x * 4.0,
                tip_y - direction_y * 6.0 + perpendicular_y * 4.0);
            cr.line_to (tip_x - direction_x * 6.0 - perpendicular_x * 4.0,
                tip_y - direction_y * 6.0 - perpendicular_y * 4.0);
            cr.close_path ();
            cr.fill ();

            draw_text (cr, "N", center_x - direction_x * (radius - 15.0),
                center_y - direction_y * (radius - 15.0), palette.north_text, true,
                9.0);
        }

        private void paint_empty_hint (Cairo.Context cr, int width, int height,
            ThemeColorSet palette)
        {
            draw_text (cr, _("Draw walls with the Wall tool"), width / 2.0,
                height / 2.0, palette.label_text.with_alpha (0.55), false, 14.0);
            draw_text (cr, _("Click to place a vertex, double-click to finish"),
                width / 2.0, height / 2.0 + 22.0,
                palette.label_text.with_alpha (0.40), false, 11.0);
        }

        private void path_from_outline (Cairo.Context cr, PlanPoint[] outline,
            PlanCamera camera)
        {
            cr.new_path ();
            cr.move_to (camera.to_screen_x (outline[0].x),
                camera.to_screen_y (outline[0].y));
            for (int index = 1; index < outline.length; index++) {
                cr.line_to (camera.to_screen_x (outline[index].x),
                    camera.to_screen_y (outline[index].y));
            }
            cr.close_path ();
        }

        // Draws centered text without a background box.
        private void draw_text (Cairo.Context cr, string text, double center_x,
            double center_y, AppColor color, bool bold, double size)
        {
            cr.select_font_face ("Sans", Cairo.FontSlant.NORMAL,
                bold ? Cairo.FontWeight.BOLD : Cairo.FontWeight.NORMAL);
            cr.set_font_size (size);
            Cairo.TextExtents extents;
            cr.text_extents (text, out extents);
            color.apply (cr);
            cr.move_to (center_x - extents.width / 2.0 - extents.x_bearing,
                center_y - extents.height / 2.0 - extents.y_bearing);
            cr.show_text (text);
        }

        // Draws centered text over a rounded background, used for dimension
        // labels so they stay readable on top of walls and grid lines.
        private void draw_label (Cairo.Context cr, string text, double center_x,
            double center_y, ThemeColorSet palette, bool highlighted)
        {
            cr.select_font_face ("Sans", Cairo.FontSlant.NORMAL,
                highlighted ? Cairo.FontWeight.BOLD : Cairo.FontWeight.NORMAL);
            cr.set_font_size (LABEL_FONT_SIZE);
            Cairo.TextExtents extents;
            cr.text_extents (text, out extents);

            double box_width = extents.width + 2.0 * LABEL_PADDING;
            double box_height = extents.height + 2.0 * LABEL_PADDING;
            rounded_rect (cr, center_x - box_width / 2.0, center_y - box_height / 2.0,
                box_width, box_height, 4.0);
            palette.label_background.apply (cr);
            cr.fill_preserve ();
            if (highlighted) {
                palette.wall_selected.apply (cr);
            } else {
                palette.dimension_line.apply (cr);
            }
            cr.set_line_width (1.0);
            cr.stroke ();

            AppColor text_color = highlighted ? palette.wall_selected : palette.dimension_text;
            text_color.apply (cr);
            cr.move_to (center_x - extents.width / 2.0 - extents.x_bearing,
                center_y - extents.height / 2.0 - extents.y_bearing);
            cr.show_text (text);
        }

        private static void rounded_rect (Cairo.Context cr, double x, double y,
            double width, double height, double radius)
        {
            double r = Math.fmin (radius, Math.fmin (width, height) / 2.0);
            cr.new_sub_path ();
            cr.arc (x + width - r, y + r, r, -Math.PI / 2.0, 0.0);
            cr.arc (x + width - r, y + height - r, r, 0.0, Math.PI / 2.0);
            cr.arc (x + r, y + height - r, r, Math.PI / 2.0, Math.PI);
            cr.arc (x + r, y + r, r, Math.PI, 3.0 * Math.PI / 2.0);
            cr.close_path ();
        }
    }
}
