using Planly.Domain;

namespace Planly.Editor {

    // Tools available in the 2D editor. Later phases add the opening and
    // installation tools; keeping the enum small avoids showing buttons that
    // do nothing.
    public enum EditorTool
    {
        SELECT = 0,
        WALL = 1
    }

    // What the pointer latched onto while snapping.
    public enum SnapKind
    {
        NONE = 0,
        NODE,
        WALL,
        ANGLE,
        GRID
    }

    // Result of resolving a raw pointer position against the plan.
    public class SnapResult : Object
    {
        public double x { get; set; default = 0.0; }
        public double y { get; set; default = 0.0; }
        public SnapKind kind { get; set; default = SnapKind.NONE; }
        public Planly.Domain.Node? node { get; set; default = null; }
        public WallSegment? wall { get; set; default = null; }
    }

    // The wall being drawn with the wall tool. The start is a committed
    // node; the end follows the pointer until the click that commits it.
    public class WallDraft : Object
    {
        public Planly.Domain.Node start;
        public double end_x;
        public double end_y;
        public SnapKind snap_kind { get; set; default = SnapKind.NONE; }

        public WallDraft (Planly.Domain.Node start)
        {
            this.start = start;
            end_x = start.x;
            end_y = start.y;
        }

        public double length {
            get {
                double delta_x = end_x - start.x;
                double delta_y = end_y - start.y;
                return Math.sqrt (delta_x * delta_x + delta_y * delta_y);
            }
        }

        public double angle_degrees {
            get {
                return WallSegment.direction_degrees (end_x - start.x, end_y - start.y);
            }
        }
    }

    // Coordinates the 2D editor: owns the floor plan, the camera, the
    // selection, the active tool and the undo history. Every mutation goes
    // through this class, so the view stays a thin renderer and all editing
    // rules are testable without a display.
    public class EditorController : Object
    {

        // Pointer distance, in pixels, within which nodes and walls are
        // considered hit.
        public const double HIT_TOLERANCE_PIXELS = 9.0;

        // Free positions are rounded to one centimetre, which keeps lengths
        // readable without fighting the pointer.
        public const double GRID_SNAP_METERS = 0.01;

        // Direction constraint applied while Shift is held.
        public const double ANGLE_SNAP_DEGREES = 15.0;

        // Nodes closer than this are welded after a drag.
        public const double WELD_TOLERANCE = 0.005;

        public const int HISTORY_LIMIT = 200;

        private const double MINIMUM_WALL_LENGTH = WallGraph.MINIMUM_SEGMENT_LENGTH;

        // One undo step: the graph before the edit plus the selection to
        // restore with it.
        private class HistoryEntry : Object
        {
            public PlanState state;
            public uint wall_id;
            public uint node_id;

            public HistoryEntry (PlanState state, uint wall_id, uint node_id)
            {
                this.state = state;
                this.wall_id = wall_id;
                this.node_id = node_id;
            }
        }

        private EditorTool tool_value = EditorTool.SELECT;
        private WallSegment? selected_wall_value = null;
        private Planly.Domain.Node? selected_node_value = null;
        private WallDraft? draft_value = null;
        private PlanState? draft_baseline = null;

        private GLib.GenericArray<HistoryEntry> undo_entries =
            new GLib.GenericArray<HistoryEntry> ();
        private GLib.GenericArray<HistoryEntry> redo_entries =
            new GLib.GenericArray<HistoryEntry> ();

        private PlanState? pending_edit_state = null;
        private uint pending_wall_id = 0;
        private uint pending_node_id = 0;

        private int viewport_width = 800;
        private int viewport_height = 600;

        public FloorPlan plan { get; private set; }
        public PlanCamera camera { get; private set; }
        public Units units { get; private set; }

        public signal void changed ();
        public signal void selection_changed ();
        public signal void tool_changed (EditorTool tool);
        public signal void camera_changed ();
        public signal void history_changed ();
        public signal void error_reported (string message);

        public EditorController (UnitSystem unit_system = UnitSystem.METRIC)
        {
            plan = new FloorPlan ();
            camera = new PlanCamera ();
            camera.set_plan_scale (plan.pixels_per_meter);
            units = new Units (unit_system);
        }

        public EditorTool tool {
            get {
                return tool_value;
            }
            set {
                if (tool_value == value) {
                    return;
                }
                discard_draft ();
                tool_value = value;
                tool_changed (value);
                changed ();
            }
        }

        public WallSegment? selected_wall {
            get {
                return selected_wall_value;
            }
        }

        public Planly.Domain.Node? selected_node {
            get {
                return selected_node_value;
            }
        }

        public WallDraft? draft {
            get {
                return draft_value;
            }
        }

        public bool can_undo {
            get {
                return undo_entries.length > 0;
            }
        }

        public bool can_redo {
            get {
                return redo_entries.length > 0;
            }
        }

        // Hit tolerance in meters, derived from the screen tolerance so
        // picking feels the same at every zoom level.
        public double hit_tolerance {
            get {
                return HIT_TOLERANCE_PIXELS * camera.meters_per_pixel ();
            }
        }

        public void set_viewport_size (int width, int height)
        {
            viewport_width = width > 0 ? width : 1;
            viewport_height = height > 0 ? height : 1;
        }

        // ---- Selection -------------------------------------------------

        public void select_wall (WallSegment? wall)
        {
            if (selected_wall_value == wall && selected_node_value == null) {
                return;
            }
            selected_wall_value = wall;
            selected_node_value = null;
            selection_changed ();
            changed ();
        }

        public void select_node (Planly.Domain.Node? node)
        {
            if (selected_node_value == node && selected_wall_value == null) {
                return;
            }
            selected_node_value = node;
            selected_wall_value = null;
            selection_changed ();
            changed ();
        }

        public void clear_selection ()
        {
            if (selected_wall_value == null && selected_node_value == null) {
                return;
            }
            selected_wall_value = null;
            selected_node_value = null;
            selection_changed ();
            changed ();
        }

        // Selects the nearest node, then the nearest wall, or clears the
        // selection when nothing is under the point.
        public bool select_at (double x, double y)
        {
            double tolerance = hit_tolerance;
            var node = plan.walls.node_at (x, y, tolerance);
            if (node != null) {
                select_node (node);
                return true;
            }
            var wall = plan.walls.wall_at (x, y, tolerance);
            if (wall != null) {
                select_wall (wall);
                return true;
            }
            clear_selection ();
            return false;
        }

        public Planly.Domain.Node? node_at (double x, double y)
        {
            return plan.walls.node_at (x, y, hit_tolerance);
        }

        public WallSegment? wall_at (double x, double y)
        {
            return plan.walls.wall_at (x, y, hit_tolerance);
        }

        // ---- Snapping --------------------------------------------------

        // Resolves a raw plan position against the plan and the pointer
        // constraints. Priority: node, wall, direction from the origin,
        // one-centimetre grid.
        public SnapResult snap (double x, double y, bool constrain_angle = false,
            double origin_x = 0.0, double origin_y = 0.0, Planly.Domain.Node? excluded_node = null)
        {
            var result = new SnapResult ();
            result.x = x;
            result.y = y;

            double tolerance = hit_tolerance;
            var node = plan.walls.node_at (x, y, tolerance);
            if (node != null && node != excluded_node) {
                result.x = node.x;
                result.y = node.y;
                result.kind = SnapKind.NODE;
                result.node = node;
                return result;
            }

            var wall = plan.walls.wall_at (x, y, tolerance);
            if (wall != null && (excluded_node == null || !wall.touches (excluded_node))) {
                double projected_x;
                double projected_y;
                if (plan.walls.project_on_wall (wall, x, y, out projected_x, out projected_y)) {
                    result.x = projected_x;
                    result.y = projected_y;
                    result.kind = SnapKind.WALL;
                    result.wall = wall;
                    return result;
                }
            }

            if (constrain_angle) {
                double delta_x = x - origin_x;
                double delta_y = y - origin_y;
                double length = Math.sqrt (delta_x * delta_x + delta_y * delta_y);
                if (length > 0.0) {
                    double angle = Math.atan2 (delta_y, delta_x) * 180.0 / Math.PI;
                    double snapped = Math.round (angle / ANGLE_SNAP_DEGREES)
                        * ANGLE_SNAP_DEGREES;
                    double radians = snapped * Math.PI / 180.0;
                    result.x = origin_x + Math.cos (radians) * length;
                    result.y = origin_y + Math.sin (radians) * length;
                    result.kind = SnapKind.ANGLE;
                }
            }

            result.x = round_to_grid (result.x);
            result.y = round_to_grid (result.y);
            if (result.kind == SnapKind.NONE) {
                result.kind = SnapKind.GRID;
            }
            return result;
        }

        private static double round_to_grid (double value)
        {
            return Math.round (value / GRID_SNAP_METERS) * GRID_SNAP_METERS;
        }

        // ---- Wall drawing ----------------------------------------------

        public bool start_wall (double x, double y)
        {
            if (tool_value != EditorTool.WALL || draft_value != null) {
                return false;
            }

            var result = snap (x, y);
            var before = plan.walls.capture_state ();
            var node = plan.walls.acquire_node (result.x, result.y, hit_tolerance);

            // The split produced by starting on an existing wall belongs to
            // the wall about to be drawn: committing keeps one undo step and
            // cancelling restores the wall untouched.
            draft_baseline = before;
            draft_value = new WallDraft (node);
            changed ();
            return true;
        }

        // Moves the preview endpoint. Returns false when no wall is being
        // drawn.
        public bool update_draft (double x, double y, bool constrain_angle)
        {
            if (draft_value == null) {
                return false;
            }
            var result = snap (x, y, constrain_angle, draft_value.start.x,
                draft_value.start.y);
            draft_value.end_x = result.x;
            draft_value.end_y = result.y;
            draft_value.snap_kind = result.kind;
            changed ();
            return true;
        }

        // Commits the preview as a wall and automatically starts the next
        // one from its end, so a chain is one click per wall. Returns the
        // first created segment, or null.
        public WallSegment? commit_draft ()
        {
            if (draft_value == null) {
                return null;
            }
            if (draft_value.length < MINIMUM_WALL_LENGTH) {
                return null;
            }

            var before = draft_baseline ?? plan.walls.capture_state ();
            draft_baseline = null;
            uint wall_id = selected_wall_id ();
            uint node_id = selected_node_id ();

            var end = plan.walls.acquire_node (draft_value.end_x, draft_value.end_y,
                hit_tolerance);
            WallSegment[] created = {};
            string? error = null;
            if (end != draft_value.start) {
                created = plan.walls.add_wall (draft_value.start, end,
                    plan.default_thickness, plan.default_height, out error);
            }

            if (error != null || created.length == 0) {
                plan.walls.restore_state (before);
                if (error != null) {
                    error_reported (error);
                }
                draft_value = null;
                changed ();
                return null;
            }

            push_history (before, wall_id, node_id);
            selected_wall_value = created[0];
            selected_node_value = null;
            draft_value = new WallDraft (end);
            selection_changed ();
            changed ();
            return created[0];
        }

        public void end_wall_chain ()
        {
            if (draft_value == null) {
                return;
            }
            discard_draft ();
            changed ();
        }

        // Drops the draft and, when nothing was committed from it, restores
        // the graph to its state before the first click (which may have
        // split an existing wall under the pointer).
        private void discard_draft ()
        {
            if (draft_baseline != null) {
                if (!draft_baseline.equals (plan.walls.capture_state ())) {
                    plan.walls.restore_state (draft_baseline);
                }
                draft_baseline = null;
            }
            draft_value = null;
        }

        public bool is_drawing_wall {
            get {
                return draft_value != null;
            }
        }

        // ---- Editing operations ----------------------------------------

        // Starts a transaction for a drag: records the state once so a whole
        // drag is a single undo step. finish_edit() commits it.
        public void begin_edit ()
        {
            if (pending_edit_state != null) {
                return;
            }
            pending_edit_state = plan.walls.capture_state ();
            pending_wall_id = selected_wall_id ();
            pending_node_id = selected_node_id ();
        }

        public void finish_edit ()
        {
            if (pending_edit_state == null) {
                return;
            }
            var before = pending_edit_state;
            pending_edit_state = null;

            plan.walls.normalize (WELD_TOLERANCE);
            resolve_selection (pending_wall_id, pending_node_id);
            if (!before.equals (plan.walls.capture_state ())) {
                push_history (before, pending_wall_id, pending_node_id);
            }
            changed ();
        }

        public void cancel_edit ()
        {
            if (pending_edit_state == null) {
                return;
            }
            plan.walls.restore_state (pending_edit_state);
            pending_edit_state = null;
            resolve_selection (pending_wall_id, pending_node_id);
            changed ();
        }

        // Moves one shared vertex. The caller brackets a drag with
        // begin_edit()/finish_edit().
        public bool move_node (Planly.Domain.Node node, double x, double y)
        {
            if (node == null) {
                return false;
            }
            var result = snap (x, y, false, 0.0, 0.0, node);
            node.move_to (result.x, result.y);
            changed ();
            return true;
        }

        // Translates a wall by an exact delta; both endpoints move together
        // with any wall attached to them. The caller brackets the drag and
        // snaps the delta.
        public bool translate_wall (WallSegment wall, double delta_x, double delta_y)
        {
            if (wall == null || (delta_x == 0.0 && delta_y == 0.0)) {
                return false;
            }
            wall.start.move_to (wall.start.x + delta_x, wall.start.y + delta_y);
            wall.end.move_to (wall.end.x + delta_x, wall.end.y + delta_y);
            changed ();
            return true;
        }

        // Rotates a wall around its start node. Used by the inspector when
        // typing an exact angle.
        public bool set_wall_angle (WallSegment wall, double degrees)
        {
            if (wall == null || wall.length < MINIMUM_WALL_LENGTH) {
                return false;
            }
            double target = WallSegment.normalize_degrees (degrees);
            if (Math.fabs (target - wall.angle_degrees) < 1e-6) {
                return false;
            }

            var before = plan.walls.capture_state ();
            uint wall_id = selected_wall_id ();
            uint node_id = selected_node_id ();

            double radians = target * Math.PI / 180.0;
            double length = wall.length;
            wall.end.move_to (wall.start.x + Math.cos (radians) * length,
                wall.start.y + Math.sin (radians) * length);

            record_change (before, wall_id, node_id);
            return true;
        }

        // Changes the wall length keeping its direction; the far endpoint
        // moves, which also drags any wall sharing it.
        public bool set_wall_length (WallSegment wall, double meters)
        {
            if (wall == null || meters < MINIMUM_WALL_LENGTH) {
                return false;
            }
            if (Math.fabs (meters - wall.length) < 1e-6) {
                return false;
            }

            var before = plan.walls.capture_state ();
            uint wall_id = selected_wall_id ();
            uint node_id = selected_node_id ();

            double radians = wall.angle_degrees * Math.PI / 180.0;
            wall.end.move_to (wall.start.x + Math.cos (radians) * meters,
                wall.start.y + Math.sin (radians) * meters);

            record_change (before, wall_id, node_id);
            return true;
        }

        public bool set_wall_thickness (WallSegment wall, double meters)
        {
            if (wall == null) {
                return false;
            }
            double thickness = meters.clamp (WallGraph.MINIMUM_THICKNESS, 2.0);
            if (Math.fabs (thickness - wall.thickness) < 1e-9) {
                return false;
            }

            var before = plan.walls.capture_state ();
            wall.thickness = thickness;
            record_change (before, selected_wall_id (), selected_node_id ());
            changed ();
            return true;
        }

        public bool set_wall_height (WallSegment wall, double meters)
        {
            if (wall == null) {
                return false;
            }
            double height = meters.clamp (WallGraph.MINIMUM_HEIGHT, 20.0);
            if (Math.fabs (height - wall.height) < 1e-9) {
                return false;
            }

            var before = plan.walls.capture_state ();
            wall.height = height;
            record_change (before, selected_wall_id (), selected_node_id ());
            changed ();
            return true;
        }

        // Project-level defaults for new walls. They live in the document
        // but not in the graph snapshot: undo restores geometry, not
        // preferences.
        public void set_default_thickness (double meters)
        {
            plan.default_thickness = meters;
            changed ();
        }

        public void set_default_height (double meters)
        {
            plan.default_height = meters;
            changed ();
        }

        public bool delete_selection ()
        {
            if (selected_node_value != null) {
                var node = selected_node_value;
                var before = plan.walls.capture_state ();
                uint node_id = node.id;
                plan.walls.remove_node (node);
                selected_node_value = null;
                selected_wall_value = null;
                record_change (before, 0, node_id);
                selection_changed ();
                return true;
            }

            if (selected_wall_value != null) {
                var wall = selected_wall_value;
                var before = plan.walls.capture_state ();
                uint wall_id = wall.id;
                plan.walls.remove_wall (wall);
                selected_wall_value = null;
                selected_node_value = null;
                record_change (before, wall_id, 0);
                selection_changed ();
                return true;
            }
            return false;
        }

        // ---- History ---------------------------------------------------

        public void undo ()
        {
            if (undo_entries.length == 0) {
                return;
            }
            var entry = undo_entries[undo_entries.length - 1];
            undo_entries.remove_index (undo_entries.length - 1);
            redo_entries.add (new HistoryEntry (plan.walls.capture_state (),
                selected_wall_id (), selected_node_id ()));

            draft_value = null;
            draft_baseline = null;
            pending_edit_state = null;
            plan.walls.restore_state (entry.state);
            resolve_selection (entry.wall_id, entry.node_id);
            changed ();
            history_changed ();
        }

        public void redo ()
        {
            if (redo_entries.length == 0) {
                return;
            }
            var entry = redo_entries[redo_entries.length - 1];
            redo_entries.remove_index (redo_entries.length - 1);
            undo_entries.add (new HistoryEntry (plan.walls.capture_state (),
                selected_wall_id (), selected_node_id ()));

            draft_value = null;
            draft_baseline = null;
            pending_edit_state = null;
            plan.walls.restore_state (entry.state);
            resolve_selection (entry.wall_id, entry.node_id);
            changed ();
            history_changed ();
        }

        private void record_change (PlanState before, uint wall_id, uint node_id)
        {
            push_history (before, wall_id, node_id);
            changed ();
        }

        private void push_history (PlanState state, uint wall_id, uint node_id)
        {
            undo_entries.add (new HistoryEntry (state, wall_id, node_id));
            while (undo_entries.length > HISTORY_LIMIT) {
                undo_entries.remove_index (0);
            }
            redo_entries = new GLib.GenericArray<HistoryEntry> ();
            history_changed ();
        }

        private uint selected_wall_id ()
        {
            return selected_wall_value != null ? selected_wall_value.id : 0;
        }

        private uint selected_node_id ()
        {
            return selected_node_value != null ? selected_node_value.id : 0;
        }

        private void resolve_selection (uint wall_id, uint node_id)
        {
            selected_wall_value = null;
            selected_node_value = null;

            if (wall_id != 0) {
                foreach (var wall in plan.walls.walls ()) {
                    if (wall.id == wall_id) {
                        selected_wall_value = wall;
                        break;
                    }
                }
            }
            if (node_id != 0) {
                foreach (var node in plan.walls.nodes ()) {
                    if (node.id == node_id) {
                        selected_node_value = node;
                        break;
                    }
                }
            }
            selection_changed ();
        }

        // ---- Camera ----------------------------------------------------

        public void zoom_at (double screen_x, double screen_y, double factor)
        {
            camera.zoom_at (screen_x, screen_y, factor);
            camera_changed ();
            changed ();
        }

        public void zoom_in ()
        {
            camera.zoom_around_center (1.25, viewport_width, viewport_height);
            camera_changed ();
            changed ();
        }

        public void zoom_out ()
        {
            camera.zoom_around_center (1.0 / 1.25, viewport_width, viewport_height);
            camera_changed ();
            changed ();
        }

        public void zoom_reset ()
        {
            camera.set_zoom (1.0);
            camera_changed ();
            changed ();
        }

        public void zoom_to_fit ()
        {
            double minimum_x;
            double minimum_y;
            double maximum_x;
            double maximum_y;
            plan.walls.bounds (out minimum_x, out minimum_y, out maximum_x, out maximum_y);
            camera.fit (minimum_x, minimum_y, maximum_x, maximum_y,
                viewport_width, viewport_height);
            camera_changed ();
            changed ();
        }

        public void pan_by (double delta_x, double delta_y)
        {
            camera.pan_by (delta_x, delta_y);
            camera_changed ();
            changed ();
        }

        public void set_pixels_per_meter (double pixels_per_meter)
        {
            plan.pixels_per_meter = pixels_per_meter;
            camera.set_plan_scale (plan.pixels_per_meter);
            camera_changed ();
            changed ();
        }

        public void set_orientation (double degrees)
        {
            plan.orientation_degrees = degrees;
            changed ();
        }

        public void set_unit_system (UnitSystem system)
        {
            units.use_system (system);
            changed ();
        }

        // ---- Status helpers --------------------------------------------

        public string selection_summary ()
        {
            if (selected_wall_value != null) {
                return _("Wall · %s · %s").printf (
                    units.format_length (selected_wall_value.length),
                    units.format_angle (selected_wall_value.angle_degrees));
            }
            if (selected_node_value != null) {
                return _("Vertex · %s, %s").printf (
                    units.format_length (selected_node_value.x),
                    units.format_length (selected_node_value.y));
            }
            int walls = plan.walls.wall_count;
            if (walls == 0) {
                return _("No walls yet");
            }
            return ngettext ("%d wall", "%d walls", walls).printf (walls);
        }

        public string plan_summary ()
        {
            var rooms = plan.rooms ();
            if (rooms.length == 0) {
                return _("No closed rooms");
            }
            return ngettext ("%d room · %s", "%d rooms · %s", rooms.length).printf (
                rooms.length, units.format_area (plan.total_room_area ()));
        }

        public string cursor_summary (double x, double y)
        {
            return "%s, %s".printf (units.format_length (x), units.format_length (y));
        }
    }
}
