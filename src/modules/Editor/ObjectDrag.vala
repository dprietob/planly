using Planly.Domain;
using Planly.Geometry;

namespace Planly.Editor {

    // What kind of plan object a 3D drag session can move. Walls and routes
    // stay selection-only in 3D because their geometry is edited in 2D or
    // through the inspector.
    public enum ObjectDragKind
    {
        NONE = 0,
        OPENING = 1,
        COLUMN = 2,
        FURNITURE = 3,
        INSTALLATION_POINT = 4
    }

    // Moves one object by dragging it in the 3D viewport. Pointer rays are
    // resolved against the floor plane or the opening's host wall plane,
    // while all edits go through the controller's raw drag operations so a
    // caller can bracket the whole gesture with begin_edit/finish_edit and
    // get a single undo step. Deliberately GL-free and unit tested.
    public class ObjectDrag : Object
    {

        private EditorController? controller = null;
        private ObjectDragKind kind = ObjectDragKind.NONE;
        private Opening? opening = null;
        private Column? column = null;
        private Furniture? furniture = null;
        private InstallationPoint? point = null;

        private double start_x = 0.0;
        private double start_y = 0.0;
        private double start_offset = 0.0;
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

        public ObjectDrag (EditorController controller)
        {
            this.controller = controller;
        }

        // Starts a drag for the object under the initial pointer ray. Returns
        // false when the id no longer exists or the ray misses its plane.
        public bool begin (ObjectDragKind drag_kind, uint source_id, Ray ray)
        {
            end ();
            if (controller == null || ray == null) {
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
                start_hit_offset = hit_offset;
                kind = drag_kind;
                return true;
            case ObjectDragKind.COLUMN:
                column = controller.plan.column_by_id (source_id);
                if (column == null || !floor_hit (ray, out hit_x, out hit_z)) {
                    column = null;
                    return false;
                }
                start_x = column.x;
                start_y = column.y;
                start_hit_x = hit_x;
                start_hit_y = hit_z;
                kind = drag_kind;
                return true;
            case ObjectDragKind.FURNITURE:
                furniture = controller.furniture_by_id (source_id);
                if (furniture == null || !floor_hit (ray, out hit_x, out hit_z)) {
                    furniture = null;
                    return false;
                }
                start_x = furniture.x;
                start_y = furniture.y;
                start_hit_x = hit_x;
                start_hit_y = hit_z;
                kind = drag_kind;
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

        public void end ()
        {
            kind = ObjectDragKind.NONE;
            opening = null;
            column = null;
            furniture = null;
            point = null;
            start_x = 0.0;
            start_y = 0.0;
            start_offset = 0.0;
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
