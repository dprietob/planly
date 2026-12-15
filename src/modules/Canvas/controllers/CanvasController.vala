namespace Planly.Canvas {

    // Coordinates the canvas: owns the shape store and the selection,
    // tool and zoom state, runs the actions, and keeps everything the
    // Scene widget needs to redraw up to date through signals.
    // It is the counterpart of queue's TaskListController, without a
    // database: shapes live only in memory until project files exist.
    public class CanvasController : Object
    {

        public const double ZOOM_MIN = 0.1;
        public const double ZOOM_MAX = 8.0;
        public const double ZOOM_STEP = 1.25;

        private ListShapesAction list_shapes_action;
        private CreateWallAction create_wall_action;
        private DeleteShapeAction delete_shape_action;

        public GLib.ListStore shapes { get; private set; }
        public Shape? selected_shape { get; private set; }
        public ToolType active_tool { get; private set; default = ToolType.SELECT; }
        public double zoom_level { get; private set; default = 1.0; }

        public signal void selection_changed(Shape? shape);
        public signal void tool_changed(ToolType tool);
        public signal void zoom_changed(double level);
        public signal void shapes_changed();
        public signal void error_reported(string message);

        public CanvasController()
        {
            shapes = new GLib.ListStore(typeof(Shape));

            list_shapes_action = new ListShapesAction(this);
            create_wall_action = new CreateWallAction(this);
            delete_shape_action = new DeleteShapeAction(this);
        }

        // Snapshot of every shape currently on the canvas, in insertion order.
        public Shape[] all_shapes()
        {
            return list_shapes_action.execute();
        }

        public int shape_count()
        {
            return (int) shapes.get_n_items();
        }

        // Appends a shape to the store. Used by CreateWallAction.
        public void append_shape(Shape shape)
        {
            shapes.append(shape);
            shapes_changed();
        }

        // Creates a wall on the canvas. Returns false when it is not valid.
        public bool create_wall(Wall wall)
        {
            return create_wall_action.execute(wall);
        }

        // Removes a shape from the canvas, clearing the selection if needed.
        public void delete_shape(Shape shape)
        {
            delete_shape_action.execute(shape);
            if (selected_shape == shape) {
                select_shape(null);
            }
            shapes_changed();
        }

        public void clear()
        {
            shapes.remove_all();
            select_shape(null);
            shapes_changed();
        }

        // Selects a shape (or null). Always resets the vertex handles and
        // the selected vertex of every other shape.
        public void select_shape(Shape? target)
        {
            foreach (var shape in all_shapes()) {
                shape.set_selected(shape == target);
                if (shape != target) {
                    shape.vertex_handles_visible = false;
                    if (shape is Wall) {
                        ((Wall) shape).selected_vertex = -1;
                    }
                }
            }
            selected_shape = target;
            selection_changed(target);
        }

        public void set_tool(ToolType tool)
        {
            active_tool = tool;
            tool_changed(tool);
        }

        public void apply_zoom_level(double level)
        {
            zoom_level = level.clamp(ZOOM_MIN, ZOOM_MAX);
            zoom_changed(zoom_level);
        }

        public void zoom_in()
        {
            apply_zoom_level(zoom_level * ZOOM_STEP);
        }

        public void zoom_out()
        {
            apply_zoom_level(zoom_level / ZOOM_STEP);
        }

        public void zoom_reset()
        {
            apply_zoom_level(1.0);
        }

        // First shape containing the point, or null.
        public Shape? hit_shape(double x, double y)
        {
            foreach (var shape in all_shapes()) {
                if (shape.contains_point(x, y)) {
                    return shape;
                }
            }
            return null;
        }

        // True when the shape collides with any other shape on the canvas.
        public bool collides_with_any(Shape moving_shape)
        {
            if (!(moving_shape is Wall)) {
                return false;
            }
            var moving_wall = (Wall) moving_shape;
            foreach (var shape in all_shapes()) {
                if (shape == moving_shape) {
                    continue;
                }
                if (shape is Wall && moving_wall.collides_with((Wall) shape)) {
                    return true;
                }
            }
            return false;
        }

        // True when segment (x1,y1)->(x2,y2) crosses or enters an existing
        // shape. A point segment only tests containment.
        public bool would_block_drawing(double x1, double y1, double x2, double y2)
        {
            foreach (var shape in all_shapes()) {
                if (shape is Wall && ((Wall) shape).blocks_new_segment(x1, y1, x2, y2)) {
                    return true;
                }
            }
            return false;
        }

        // True when wall, treated as a closed polygon, would enclose any
        // vertex of an existing shape.
        public bool would_enclose_existing(Wall wall)
        {
            foreach (var shape in all_shapes()) {
                if (!(shape is Wall)) {
                    continue;
                }
                var snap_xs = ((Wall) shape).get_snap_xs();
                var snap_ys = ((Wall) shape).get_snap_ys();
                if (wall.encloses_any_of(snap_xs, snap_ys)) {
                    return true;
                }
            }
            return false;
        }

        // Nearest X anchor point among every shape except the excluded vertex.
        public double snap_nearest_x(double x, Wall excluded_wall, int excluded_index)
        {
            double best = x;
            double minimum_distance = 1e18;
            foreach (var shape in all_shapes()) {
                var snap_xs = shape.get_snap_xs();
                for (int i = 0; i < snap_xs.length; i++) {
                    if (shape == excluded_wall && i == excluded_index) {
                        continue;
                    }
                    double distance = Math.fabs(x - snap_xs[i]);
                    if (distance < minimum_distance) {
                        minimum_distance = distance;
                        best = snap_xs[i];
                    }
                }
            }
            return best;
        }

        // Nearest Y anchor point among every shape except the excluded vertex.
        public double snap_nearest_y(double y, Wall excluded_wall, int excluded_index)
        {
            double best = y;
            double minimum_distance = 1e18;
            foreach (var shape in all_shapes()) {
                var snap_ys = shape.get_snap_ys();
                for (int i = 0; i < snap_ys.length; i++) {
                    if (shape == excluded_wall && i == excluded_index) {
                        continue;
                    }
                    double distance = Math.fabs(y - snap_ys[i]);
                    if (distance < minimum_distance) {
                        minimum_distance = distance;
                        best = snap_ys[i];
                    }
                }
            }
            return best;
        }
    }
}
