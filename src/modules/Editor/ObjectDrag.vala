using Planly.Domain;
using Planly.Geometry;

namespace Planly.Editor {

    // What kind of plan object a 3D drag session can manipulate. Walls and
    // routes stay selection-only in 3D because their geometry is edited in
    // 2D or through the inspector.
    public enum ObjectDragKind
    {
        NONE = 0,
        OPENING = 1,
        COLUMN = 2,
        FURNITURE = 3,
        INSTALLATION_POINT = 4
    }

    // How the pointer gesture changes the selected object.
    public enum ObjectDragMode
    {
        MOVE = 0,
        ROTATE = 1,
        RESIZE = 2
    }

    // Moves, rotates or resizes one object by dragging it in the 3D viewport.
    // Pointer rays are resolved against the floor plane or the opening's host
    // wall plane, while all edits go through the controller's raw drag
    // operations so a caller can bracket the whole gesture with
    // begin_edit/finish_edit and get a single undo step. Deliberately GL-free
    // and unit tested.
    public class ObjectDrag : Object
    {

        private EditorController? controller = null;
        private ObjectDragKind kind = ObjectDragKind.NONE;
        private ObjectDragMode mode = ObjectDragMode.MOVE;
        private Opening? opening = null;
        private Column? column = null;
        private Furniture? furniture = null;
        private InstallationPoint? point = null;

        private double start_x = 0.0;
        private double start_y = 0.0;
        private double start_offset = 0.0;
        private double start_width = 0.0;
        private double start_depth = 0.0;
        private double start_height = 0.0;
        private double start_rotation = 0.0;
        private double start_pointer_angle = 0.0;
        private double start_hit_x = 0.0;
        private double start_hit_y = 0.0;
        private double start_hit_offset = 0.0;

        public bool active {
            get {
                return kind != ObjectDragKind.NONE;
            }
        }

        public ObjectDragKind drag_kind {
            get {
                return kind;
            }
        }

        public ObjectDragMode drag_mode {
            get {
                return mode;
            }
        }

        public ObjectDrag (EditorController controller)
        {
            this.controller = controller;
        }

        // Maps a drag gesture plus keyboard modifiers to the manipulation
        // mode. Plain drag always moves; Shift rotates furniture, and Control
        // resizes furniture, openings and columns (Shift resizes openings too
        // because rotating a wall opening is not meaningful).
        public static ObjectDragMode mode_for (ObjectDragKind kind, bool shift,
            bool control)
        {
            if (kind == ObjectDragKind.NONE) {
                return ObjectDragMode.MOVE;
            }
            if (control && supports_resize (kind)) {
                return ObjectDragMode.RESIZE;
            }
            if (shift) {
                if (kind == ObjectDragKind.FURNITURE) {
                    return ObjectDragMode.ROTATE;
                }
                if (kind == ObjectDragKind.OPENING) {
                    return ObjectDragMode.RESIZE;
                }
            }
            return ObjectDragMode.MOVE;
        }

        public static bool supports_resize (ObjectDragKind kind)
        {
            return kind == ObjectDragKind.OPENING
                || kind == ObjectDragKind.COLUMN
                || kind == ObjectDragKind.FURNITURE;
        }

        public static bool supports_rotate (ObjectDragKind kind)
        {
            return kind == ObjectDragKind.FURNITURE;
        }

        // Starts a drag for the object under the initial pointer ray. Returns
        // false when the id no longer exists, the mode does not apply to that
        // object or the ray misses its plane.
        public bool begin (ObjectDragKind drag_kind, uint source_id, Ray ray,
            ObjectDragMode drag_mode = ObjectDragMode.MOVE)
        {
            end ();
            if (controller == null || ray == null) {
                return false;
            }
            if (drag_mode == ObjectDragMode.ROTATE
                && !supports_rotate (drag_kind)) {
                return false;
            }
            if (drag_mode == ObjectDragMode.RESIZE
                && !supports_resize (drag_kind)) {
                return false;
            }

            double hit_x = 0.0;
            double hit_z = 0.0;
            double hit_offset = 0.0;

            switch (drag_kind) {
            case ObjectDragKind.OPENING:
                opening = controller.plan.opening_by_id (source_id);
                if (opening == null || opening.wall == null
                    || !wall_hit (ray, opening.wall, out hit_offset)) {
                    opening = null;
                    return false;
                }
                start_offset = opening.offset;
                start_width = opening.width;
                start_height = opening.height;
                start_hit_offset = hit_offset;
                kind = drag_kind;
                mode = drag_mode;
                return true;
            case ObjectDragKind.COLUMN:
                column = controller.plan.column_by_id (source_id);
                if (column == null || !floor_hit (ray, out hit_x, out hit_z)) {
                    column = null;
                    return false;
                }
                start_x = column.x;
                start_y = column.y;
                start_width = column.width;
                start_depth = column.depth;
                start_height = column.height;
                start_hit_x = hit_x;
                start_hit_y = hit_z;
                kind = drag_kind;
                mode = drag_mode;
                return true;
            case ObjectDragKind.FURNITURE:
                furniture = controller.furniture_by_id (source_id);
                if (furniture == null || !floor_hit (ray, out hit_x, out hit_z)) {
                    furniture = null;
                    return false;
                }
                start_x = furniture.x;
                start_y = furniture.y;
                start_width = furniture.width;
                start_depth = furniture.depth;
                start_rotation = furniture.rotation_degrees;
                start_hit_x = hit_x;
                start_hit_y = hit_z;
                if (drag_mode == ObjectDragMode.ROTATE) {
                    double offset_x = hit_x - furniture.x;
                    double offset_y = hit_z - furniture.y;
                    if (Math.sqrt (offset_x * offset_x + offset_y * offset_y)
                        < 1e-4) {
                        furniture = null;
                        return false;
                    }
                    start_pointer_angle = Math.atan2 (offset_y, offset_x)
                        * 180.0 / Math.PI;
                }
                kind = drag_kind;
                mode = drag_mode;
                return true;
            case ObjectDragKind.INSTALLATION_POINT:
                point = controller.installation_point_by_id (source_id);
                if (point == null || !floor_hit (ray, out hit_x, out hit_z)) {
                    point = null;
                    return false;
                }
                start_x = point.x;
                start_y = point.y;
                start_hit_x = hit_x;
                start_hit_y = hit_z;
                kind = drag_kind;
                mode = drag_mode;
                return true;
            default:
                return false;
            }
        }

        // Applies an intermediate pointer ray and returns true when the
        // underlying object changed. No undo history is recorded here.
        public bool drag_to (Ray ray)
        {
            if (!active || controller == null || ray == null) {
                return false;
            }
            if (mode == ObjectDragMode.ROTATE) {
                return drag_rotate (ray);
            }
            if (mode == ObjectDragMode.RESIZE) {
                return drag_resize (ray);
            }

            double hit_x = 0.0;
            double hit_z = 0.0;
            double hit_offset = 0.0;

            switch (kind) {
            case ObjectDragKind.OPENING:
                if (opening == null || opening.wall == null
                    || !wall_hit (ray, opening.wall, out hit_offset)) {
                    return false;
                }
                var wall = opening.wall;
                double target = EditorController.snap_to_grid (
                    start_offset + (hit_offset - start_hit_offset));
                double minimum = opening.width / 2.0;
                double maximum = wall.length - opening.width / 2.0;
                if (maximum < minimum) {
                    target = wall.length / 2.0;
                } else {
                    target = target.clamp (minimum, maximum);
                }
                return controller.move_opening (opening, target);
            case ObjectDragKind.COLUMN:
                if (column == null || !floor_hit (ray, out hit_x, out hit_z)) {
                    return false;
                }
                double column_x = EditorController.snap_to_grid (
                    start_x + (hit_x - start_hit_x));
                double column_y = EditorController.snap_to_grid (
                    start_y + (hit_z - start_hit_y));
                return controller.move_column (column, column_x, column_y);
            case ObjectDragKind.FURNITURE:
                if (furniture == null || !floor_hit (ray, out hit_x, out hit_z)) {
                    return false;
                }
                double item_x = EditorController.snap_to_grid (
                    start_x + (hit_x - start_hit_x));
                double item_y = EditorController.snap_to_grid (
                    start_y + (hit_z - start_hit_y));
                if (controller.snap_furniture_move (furniture, item_x, item_y)) {
                    return true;
                }
                return controller.move_furniture (furniture, item_x, item_y);
            case ObjectDragKind.INSTALLATION_POINT:
                if (point == null || !floor_hit (ray, out hit_x, out hit_z)) {
                    return false;
                }
                double point_x = EditorController.snap_to_grid (
                    start_x + (hit_x - start_hit_x));
                double point_y = EditorController.snap_to_grid (
                    start_y + (hit_z - start_hit_y));
                return controller.move_installation_point (point, point_x,
                    point_y, point.height);
            default:
                return false;
            }
        }

        private bool drag_rotate (Ray ray)
        {
            if (kind != ObjectDragKind.FURNITURE || furniture == null) {
                return false;
            }
            double hit_x = 0.0;
            double hit_z = 0.0;
            if (!floor_hit (ray, out hit_x, out hit_z)) {
                return false;
            }
            double offset_x = hit_x - furniture.x;
            double offset_y = hit_z - furniture.y;
            if (Math.sqrt (offset_x * offset_x + offset_y * offset_y) < 1e-4) {
                return false;
            }
            double angle = Math.atan2 (offset_y, offset_x) * 180.0 / Math.PI;
            // Use the shortest signed sweep so crossing north goes the way
            // the pointer moved instead of jumping almost a full turn.
            double delta = (angle - start_pointer_angle) % 360.0;
            if (delta > 180.0) {
                delta -= 360.0;
            } else if (delta <= -180.0) {
                delta += 360.0;
            }
            double target = WallSegment.normalize_degrees (
                start_rotation + delta);
            target = Math.round (target);
            return controller.rotate_furniture (furniture, target);
        }

        private bool drag_resize (Ray ray)
        {
            double hit_x = 0.0;
            double hit_z = 0.0;
            double hit_offset = 0.0;
            switch (kind) {
            case ObjectDragKind.FURNITURE:
                if (furniture == null
                    || !floor_hit (ray, out hit_x, out hit_z)) {
                    return false;
                }
                double delta_x = hit_x - start_hit_x;
                double delta_y = hit_z - start_hit_y;
                double radians = start_rotation * Math.PI / 180.0;
                double cosine = Math.cos (radians);
                double sine = Math.sin (radians);
                double local_x = delta_x * cosine + delta_y * sine;
                double local_y = -delta_x * sine + delta_y * cosine;
                double target_width = EditorController.snap_to_grid (
                    start_width + 2.0 * local_x);
                double target_depth = EditorController.snap_to_grid (
                    start_depth + 2.0 * local_y);
                return controller.resize_furniture (furniture, target_width,
                    target_depth);
            case ObjectDragKind.OPENING:
                if (opening == null || opening.wall == null
                    || !wall_hit (ray, opening.wall, out hit_offset)) {
                    return false;
                }
                var wall = opening.wall;
                double delta_offset = hit_offset - start_hit_offset;
                double target_width = EditorController.snap_to_grid (
                    start_width + 2.0 * delta_offset);
                double maximum = 2.0 * Math.fmin (opening.offset,
                    wall.length - opening.offset);
                maximum = Math.fmax (maximum, Opening.MINIMUM_WIDTH);
                target_width = target_width.clamp (Opening.MINIMUM_WIDTH,
                    maximum);
                return controller.resize_opening (opening, target_width,
                    opening.height, opening.sill);
            case ObjectDragKind.COLUMN:
                if (column == null
                    || !floor_hit (ray, out hit_x, out hit_z)) {
                    return false;
                }
                double target_width = EditorController.snap_to_grid (
                    start_width + 2.0 * (hit_x - start_hit_x));
                double target_depth = EditorController.snap_to_grid (
                    start_depth + 2.0 * (hit_z - start_hit_y));
                return controller.resize_column (column, target_width,
                    target_depth, start_height);
            default:
                return false;
            }
        }

        public void end ()
        {
            kind = ObjectDragKind.NONE;
            mode = ObjectDragMode.MOVE;
            opening = null;
            column = null;
            furniture = null;
            point = null;
            start_x = 0.0;
            start_y = 0.0;
            start_offset = 0.0;
            start_width = 0.0;
            start_depth = 0.0;
            start_height = 0.0;
            start_rotation = 0.0;
            start_pointer_angle = 0.0;
            start_hit_x = 0.0;
            start_hit_y = 0.0;
            start_hit_offset = 0.0;
        }

        private static bool floor_hit (Ray ray, out double x, out double z)
        {
            x = 0.0;
            z = 0.0;
            float distance = ray.intersect_horizontal_plane (0.0f);
            if (distance < 0.0f) {
                return false;
            }
            var hit = ray.point_at (distance);
            x = hit.x;
            z = hit.z;
            return true;
        }

        // Intersects the ray with the vertical plane containing the wall
        // centreline and returns the distance along the wall at the hit.
        private static bool wall_hit (Ray ray, WallSegment wall,
            out double offset)
        {
            offset = 0.0;
            double delta_x = wall.end.x - wall.start.x;
            double delta_y = wall.end.y - wall.start.y;
            if (Math.fabs (delta_x) + Math.fabs (delta_y) <= 1e-9) {
                return false;
            }
            var plane_point = Vec3 ((float) wall.start.x, 0.0f,
                (float) wall.start.y);
            var normal = Vec3 (-(float) delta_y, 0.0f, (float) delta_x);
            float distance = ray.intersect_plane (plane_point, normal);
            if (distance < 0.0f) {
                return false;
            }
            var hit = ray.point_at (distance);
            offset = wall.offset_at (hit.x, hit.z);
            return true;
        }
    }
}
