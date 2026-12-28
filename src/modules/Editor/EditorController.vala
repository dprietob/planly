using Planly.Domain;
using Planly.Project;

namespace Planly.Editor {

    // Tools available in the 2D editor: selection, walls, the point elements
    // (doors, windows and columns) and furniture. Later phases add
    // installations.
    public enum EditorTool
    {
        SELECT = 0,
        WALL = 1,
        DOOR = 2,
        WINDOW = 3,
        COLUMN = 4,
        FURNITURE = 5,
        INSTALLATION_POINT = 6,
        INSTALLATION_ROUTE = 7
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

        // Extra margin around the depth of a dragged piece within which it
        // snaps flush against a nearby wall.
        public const double FURNITURE_WALL_SNAP_MARGIN = 0.15;

        private const double MINIMUM_WALL_LENGTH = WallGraph.MINIMUM_SEGMENT_LENGTH;

        // One undo step: the graph before the edit plus the selection to
        // restore with it.
        private class HistoryEntry : Object
        {
            public PlanState state;
            public uint wall_id;
            public uint node_id;
            public uint opening_id;
            public uint column_id;
            public uint furniture_id;
            public uint installation_point_id;
            public uint installation_route_id;

            public HistoryEntry (PlanState state, uint wall_id, uint node_id,
                uint opening_id = 0, uint column_id = 0, uint furniture_id = 0,
                uint installation_point_id = 0, uint installation_route_id = 0)
            {
                this.state = state;
                this.wall_id = wall_id;
                this.node_id = node_id;
                this.opening_id = opening_id;
                this.column_id = column_id;
                this.furniture_id = furniture_id;
                this.installation_point_id = installation_point_id;
                this.installation_route_id = installation_route_id;
            }
        }

        private EditorTool tool_value = EditorTool.SELECT;
        private WallSegment? selected_wall_value = null;
        private Planly.Domain.Node? selected_node_value = null;
        private Opening? selected_opening_value = null;
        private Column? selected_column_value = null;
        private Furniture? selected_furniture_value = null;
        private InstallationPoint? selected_installation_point_value = null;
        private InstallationRoute? selected_installation_route_value = null;
        private InstallationPointKind installation_point_kind_value =
            InstallationPointKind.SOCKET;
        private InstallationSystem installation_route_system_value =
            InstallationSystem.ELECTRICAL;
        private InstallationVertex[] route_draft = {};
        private FurnitureKind furniture_kind_value = FurnitureKind.RECTANGLE;
        private string furniture_model_id_value = "";
        private bool auto_fit_furniture_value = true;
        private GLib.HashTable<string, FinishDefinition> finish_definitions =
            new GLib.HashTable<string, FinishDefinition> (str_hash, str_equal);
        private WallDraft? draft_value = null;
        private PlanState? draft_baseline = null;
        private GLib.GenericArray<ProjectAsset> assets =
            new GLib.GenericArray<ProjectAsset> ();
        private bool modified_value = false;

        private GLib.GenericArray<HistoryEntry> undo_entries =
            new GLib.GenericArray<HistoryEntry> ();
        private GLib.GenericArray<HistoryEntry> redo_entries =
            new GLib.GenericArray<HistoryEntry> ();

        private PlanState? pending_edit_state = null;
        private uint pending_wall_id = 0;
        private uint pending_node_id = 0;
        private uint pending_opening_id = 0;
        private uint pending_column_id = 0;
        private uint pending_furniture_id = 0;
        private uint pending_installation_point_id = 0;
        private uint pending_installation_route_id = 0;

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
        public signal void modified_changed ();
        public signal void error_reported (string message);

        public EditorController (UnitSystem unit_system = UnitSystem.METRIC)
        {
            plan = new FloorPlan ();
            camera = new PlanCamera ();
            camera.set_plan_scale (plan.pixels_per_meter);
            units = new Units (unit_system);
        }

        // Replaces the whole document and resets transient editor state:
        // history, selection, draft, camera and the modified flag. Used by
        // Open and New.
        public void load_plan (FloorPlan? new_plan,
            ProjectAsset[] new_assets = {})
        {
            if (new_plan == null) {
                return;
            }
            draft_value = null;
            draft_baseline = null;
            pending_edit_state = null;
            route_draft = {};
            undo_entries = new GLib.GenericArray<HistoryEntry> ();
            redo_entries = new GLib.GenericArray<HistoryEntry> ();
            clear_selection_values ();

            plan = new_plan;
            assets = new GLib.GenericArray<ProjectAsset> ();
            finish_definitions = new GLib.HashTable<string, FinishDefinition> (
                str_hash, str_equal);
            foreach (var asset in new_assets) {
                if (asset == null) {
                    continue;
                }
                bool duplicate = false;
                foreach (var existing in assets) {
                    if (existing.hash == asset.hash) {
                        duplicate = true;
                        break;
                    }
                }
                if (!duplicate) {
                    assets.add (asset);
                    string? ignored_error;
                    var finish = FinishDefinition.from_payload (asset.data,
                        out ignored_error);
                    if (finish != null && finish.hash == asset.hash) {
                        finish_definitions.insert (finish.hash, finish);
                        plan.register_custom_finish (finish.to_material ());
                        continue;
                    }
                    var model = ModelDefinition.from_payload (asset.data,
                        out ignored_error);
                    if (model != null && model.hash == asset.hash) {
                        plan.register_model (asset.hash, model);
                    }
                }
            }
            camera.set_plan_scale (plan.pixels_per_meter);
            camera.reset ();

            modified_value = false;
            camera_changed ();
            selection_changed ();
            changed ();
            history_changed ();
            modified_changed ();
        }

        public void new_document ()
        {
            load_plan (new FloorPlan ());
        }

        public ProjectAsset[] project_assets ()
        {
            ProjectAsset[] copy = {};
            foreach (var asset in assets) {
                copy += asset;
            }
            return copy;
        }

        public void add_project_asset (ProjectAsset asset)
        {
            if (asset == null) {
                return;
            }
            foreach (var existing in assets) {
                if (existing.hash == asset.hash) {
                    return;
                }
            }
            assets.add (asset);
            mark_modified ();
            changed ();
        }

        // Clears the unsaved-changes flag after a successful save.
        public void mark_saved ()
        {
            if (!modified_value) {
                return;
            }
            modified_value = false;
            modified_changed ();
        }

        private void mark_modified ()
        {
            if (modified_value) {
                return;
            }
            modified_value = true;
            modified_changed ();
        }

        public void set_title (string title)
        {
            if (plan.title == title) {
                return;
            }
            plan.title = title;
            mark_modified ();
            changed ();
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
                route_draft = {};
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

        public Opening? selected_opening {
            get {
                return selected_opening_value;
            }
        }

        public Column? selected_column {
            get {
                return selected_column_value;
            }
        }

        public Furniture? selected_furniture {
            get {
                return selected_furniture_value;
            }
        }

        public InstallationPoint? selected_installation_point {
            get {
                return selected_installation_point_value;
            }
        }

        public InstallationRoute? selected_installation_route {
            get {
                return selected_installation_route_value;
            }
        }

        public InstallationPointKind installation_point_kind {
            get {
                return installation_point_kind_value;
            }
            set {
                if (installation_point_kind_value == value) {
                    return;
                }
                installation_point_kind_value = value;
                changed ();
            }
        }

        public InstallationSystem installation_route_system {
            get {
                return installation_route_system_value;
            }
            set {
                if (installation_route_system_value == value) {
                    return;
                }
                installation_route_system_value = value;
                route_draft = {};
                changed ();
            }
        }

        public bool is_drawing_route {
            get {
                return route_draft.length > 0;
            }
        }

        public InstallationVertex[] route_draft_vertices ()
        {
            InstallationVertex[] copy = new InstallationVertex[route_draft.length];
            for (int index = 0; index < route_draft.length; index++) {
                copy[index] = route_draft[index];
            }
            return copy;
        }

        public FurnitureKind furniture_kind {
            get {
                return furniture_kind_value;
            }
            set {
                if (furniture_kind_value == value) {
                    return;
                }
                furniture_kind_value = value;
                changed ();
            }
        }

        public bool auto_fit_furniture {
            get {
                return auto_fit_furniture_value;
            }
            set {
                if (auto_fit_furniture_value == value) {
                    return;
                }
                auto_fit_furniture_value = value;
                changed ();
            }
        }

        // Model placed by the furniture tool. Empty keeps plain 2D shapes.
        public string furniture_model_id {
            get {
                return furniture_model_id_value;
            }
            set {
                string normalized = value ?? "";
                if (furniture_model_id_value == normalized) {
                    return;
                }
                furniture_model_id_value = normalized;
                changed ();
            }
        }

        // Registers an already-imported model asset and embeds it in the
        // project the first time it is actually used.
        public void register_model (string model_id, ModelDefinition model)
        {
            if (model_id.length == 0 || model == null) {
                return;
            }
            plan.register_model (model_id, model);
            changed ();
        }

        // Registers the installed global library so every model and finish
        // is selectable in this project without marking it modified. Payloads
        // are embedded only when the user actually uses them.
        public void register_library_assets (ModelDefinition[] models,
            FinishDefinition[] finishes)
        {
            foreach (var model in models) {
                if (model != null && model.hash.length > 0) {
                    plan.register_model (model.hash, model);
                }
            }
            foreach (var finish in finishes) {
                if (finish == null || finish.hash.length == 0) {
                    continue;
                }
                finish_definitions.insert (finish.hash, finish);
                plan.register_custom_finish (finish.to_material ());
            }
            changed ();
        }

        // Registers a library model so it can be chosen and placed. The
        // payload is embedded in the project only when the model is used.
        public bool add_imported_model (ModelDefinition model)
        {
            if (model == null) {
                return false;
            }
            plan.register_model (model.hash, model);
            changed ();
            return true;
        }

        // Makes a library finish selectable without marking the project
        // modified or embedding its payload until it is actually used.
        public void register_library_finish (FinishDefinition definition)
        {
            if (definition == null) {
                return;
            }
            finish_definitions.insert (definition.hash, definition);
            plan.register_custom_finish (definition.to_material ());
            changed ();
        }

        public bool add_imported_finish (FinishDefinition definition)
        {
            if (definition == null) {
                return false;
            }
            finish_definitions.insert (definition.hash, definition);
            plan.register_custom_finish (definition.to_material ());
            ensure_finish_asset (definition);
            mark_modified ();
            changed ();
            return true;
        }

        private void ensure_model_asset (ModelDefinition model)
        {
            if (model == null || model.hash.length == 0) {
                return;
            }
            foreach (var existing in assets) {
                if (existing.hash == model.hash) {
                    return;
                }
            }
            var asset = new ProjectAsset (
                "%s.model".printf (model.name), model.to_payload ());
            assets.add (asset);
        }

        // Embeds an imported model when its id is its payload hash. Built-in
        // models ship with the application and never enter the project.
        private void ensure_model_asset_for_id (string model_id,
            ModelDefinition? model)
        {
            if (model == null || model_id.length == 0
                || ModelDefinition.is_builtin_id (model_id)
                || model_id != model.hash) {
                return;
            }
            ensure_model_asset (model);
        }

        private void ensure_finish_asset (FinishDefinition definition)
        {
            if (definition == null) {
                return;
            }
            foreach (var existing in assets) {
                if (existing.hash == definition.hash) {
                    return;
                }
            }
            var asset = new ProjectAsset (
                "%s.finish".printf (definition.name),
                definition.to_payload ());
            assets.add (asset);
        }

        // Ensures the payload of a custom finish used by the plan travels
        // with the project, so another device can reinstall it.
        private void ensure_finish_asset_for (string material_id)
        {
            var definition = finish_definitions.lookup (material_id);
            if (definition != null) {
                ensure_finish_asset (definition);
            }
        }

        public WallDraft? draft {
            get {
                return draft_value;
            }
        }

        // Whether the document has unsaved changes. Set by every committed
        // edit or project setting change and cleared by mark_saved() and by
        // loading a document.
        public bool modified {
            get {
                return modified_value;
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
            if (selected_wall_value == wall && selected_node_value == null
                && selected_opening_value == null && selected_column_value == null
                && selected_furniture_value == null
                && selected_installation_point_value == null
                && selected_installation_route_value == null) {
                return;
            }
            selected_wall_value = wall;
            selected_node_value = null;
            selected_opening_value = null;
            selected_column_value = null;
            selected_furniture_value = null;
            selected_installation_point_value = null;
            selected_installation_route_value = null;
            selection_changed ();
            changed ();
        }

        public void select_node (Planly.Domain.Node? node)
        {
            if (selected_node_value == node && selected_wall_value == null
                && selected_opening_value == null && selected_column_value == null
                && selected_furniture_value == null
                && selected_installation_point_value == null
                && selected_installation_route_value == null) {
                return;
            }
            selected_node_value = node;
            selected_wall_value = null;
            selected_opening_value = null;
            selected_column_value = null;
            selected_furniture_value = null;
            selected_installation_point_value = null;
            selected_installation_route_value = null;
            selection_changed ();
            changed ();
        }

        public void select_opening (Opening? opening)
        {
            if (selected_opening_value == opening && selected_wall_value == null
                && selected_node_value == null && selected_column_value == null
                && selected_furniture_value == null
                && selected_installation_point_value == null
                && selected_installation_route_value == null) {
                return;
            }
            selected_opening_value = opening;
            selected_wall_value = null;
            selected_node_value = null;
            selected_column_value = null;
            selected_furniture_value = null;
            selected_installation_point_value = null;
            selected_installation_route_value = null;
            selection_changed ();
            changed ();
        }

        public void select_column (Column? column)
        {
            if (selected_column_value == column && selected_wall_value == null
                && selected_node_value == null && selected_opening_value == null
                && selected_furniture_value == null
                && selected_installation_point_value == null
                && selected_installation_route_value == null) {
                return;
            }
            selected_column_value = column;
            selected_wall_value = null;
            selected_node_value = null;
            selected_opening_value = null;
            selected_furniture_value = null;
            selected_installation_point_value = null;
            selected_installation_route_value = null;
            selection_changed ();
            changed ();
        }

        public void select_furniture (Furniture? item)
        {
            if (selected_furniture_value == item && selected_wall_value == null
                && selected_node_value == null && selected_opening_value == null
                && selected_column_value == null
                && selected_installation_point_value == null
                && selected_installation_route_value == null) {
                return;
            }
            selected_furniture_value = item;
            selected_wall_value = null;
            selected_node_value = null;
            selected_opening_value = null;
            selected_column_value = null;
            selected_installation_point_value = null;
            selected_installation_route_value = null;
            selection_changed ();
            changed ();
        }

        public void select_installation_point (InstallationPoint? point)
        {
            if (selected_installation_point_value == point && selected_wall_value == null
                && selected_node_value == null && selected_opening_value == null
                && selected_column_value == null && selected_furniture_value == null
                && selected_installation_route_value == null) {
                return;
            }
            selected_installation_point_value = point;
            selected_wall_value = null;
            selected_node_value = null;
            selected_opening_value = null;
            selected_column_value = null;
            selected_furniture_value = null;
            selected_installation_route_value = null;
            selection_changed ();
            changed ();
        }

        public void select_installation_route (InstallationRoute? route)
        {
            if (selected_installation_route_value == route && selected_wall_value == null
                && selected_node_value == null && selected_opening_value == null
                && selected_column_value == null && selected_furniture_value == null
                && selected_installation_point_value == null) {
                return;
            }
            selected_installation_route_value = route;
            selected_wall_value = null;
            selected_node_value = null;
            selected_opening_value = null;
            selected_column_value = null;
            selected_furniture_value = null;
            selected_installation_point_value = null;
            selection_changed ();
            changed ();
        }

        public void clear_selection ()
        {
            if (selected_wall_value == null && selected_node_value == null
                && selected_opening_value == null && selected_column_value == null
                && selected_furniture_value == null
                && selected_installation_point_value == null
                && selected_installation_route_value == null) {
                return;
            }
            clear_selection_values ();
            selection_changed ();
            changed ();
        }

        // Selects the nearest node, then an opening, then a column, then
        // furniture, then an installation point or route, then the nearest
        // wall, or clears the selection when nothing is under the point.
        public bool select_at (double x, double y)
        {
            double tolerance = hit_tolerance;
            var node = plan.walls.node_at (x, y, tolerance);
            if (node != null) {
                select_node (node);
                return true;
            }
            var opening = plan.walls.opening_at (x, y, tolerance);
            if (opening != null) {
                select_opening (opening);
                return true;
            }
            var column = plan.column_at (x, y, tolerance);
            if (column != null) {
                select_column (column);
                return true;
            }
            var furniture = plan.furniture_at (x, y, tolerance);
            if (furniture != null) {
                select_furniture (furniture);
                return true;
            }
            var point = installation_point_at (x, y);
            if (point != null) {
                select_installation_point (point);
                return true;
            }
            var route = installation_route_at (x, y);
            if (route != null) {
                select_installation_route (route);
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

        public Opening? opening_at (double x, double y)
        {
            return plan.walls.opening_at (x, y, hit_tolerance);
        }

        public Column? column_at (double x, double y)
        {
            return plan.column_at (x, y, hit_tolerance);
        }

        public Furniture? furniture_at (double x, double y)
        {
            return plan.furniture_at (x, y, hit_tolerance);
        }

        public InstallationPoint? installation_point_at (double x, double y)
        {
            double tolerance = hit_tolerance + 0.05;
            InstallationPoint? best = null;
            double best_distance = tolerance;
            foreach (var point in plan.installation_points ()) {
                double delta_x = point.x - x;
                double delta_y = point.y - y;
                double distance = Math.sqrt (delta_x * delta_x + delta_y * delta_y);
                if (distance <= best_distance) {
                    best_distance = distance;
                    best = point;
                }
            }
            return best;
        }

        public InstallationRoute? installation_route_at (double x, double y)
        {
            double tolerance = hit_tolerance + 0.03;
            InstallationRoute? best = null;
            double best_distance = tolerance;
            foreach (var route in plan.installation_routes ()) {
                var vertices = route.vertices ();
                double distance = double.MAX;
                if (vertices.length == 1) {
                    distance = point_distance (vertices[0].x, vertices[0].y, x, y);
                }
                for (int index = 1; index < vertices.length; index++) {
                    distance = Math.fmin (distance,
                        point_segment_distance (x, y, vertices[index - 1].x,
                            vertices[index - 1].y, vertices[index].x,
                            vertices[index].y));
                }
                double reach = tolerance + route.radius;
                if (distance <= reach && distance < best_distance) {
                    best_distance = distance;
                    best = route;
                }
            }
            return best;
        }

        private static double point_distance (double ax, double ay,
            double bx, double by)
        {
            double delta_x = ax - bx;
            double delta_y = ay - by;
            return Math.sqrt (delta_x * delta_x + delta_y * delta_y);
        }

        private static double point_segment_distance (double px, double py,
            double ax, double ay, double bx, double by)
        {
            double direction_x = bx - ax;
            double direction_y = by - ay;
            double length_squared = direction_x * direction_x
                + direction_y * direction_y;
            if (length_squared <= 1e-12) {
                return point_distance (px, py, ax, ay);
            }
            double factor = ((px - ax) * direction_x
                + (py - ay) * direction_y) / length_squared;
            factor = factor.clamp (0.0, 1.0);
            return point_distance (px, py, ax + direction_x * factor,
                ay + direction_y * factor);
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

            result.x = snap_to_grid (result.x);
            result.y = snap_to_grid (result.y);
            if (result.kind == SnapKind.NONE) {
                result.kind = SnapKind.GRID;
            }
            return result;
        }

        public static double snap_to_grid (double value)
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
            var before = plan.capture_state ();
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

            var before = draft_baseline ?? plan.capture_state ();
            draft_baseline = null;
            uint wall_id = selected_wall_id ();
            uint node_id = selected_node_id ();
            uint opening_id = selected_opening_id ();
            uint column_id = selected_column_id ();
            uint furniture_id = selected_furniture_id ();

            var end = plan.walls.acquire_node (draft_value.end_x, draft_value.end_y,
                hit_tolerance);
            WallSegment[] created = {};
            string? error = null;
            if (end != draft_value.start) {
                created = plan.walls.add_wall (draft_value.start, end,
                    plan.default_thickness, plan.default_height, out error);
            }

            if (error != null || created.length == 0) {
                plan.restore_state (before);
                if (error != null) {
                    error_reported (error);
                }
                draft_value = null;
                changed ();
                return null;
            }

            push_history (before, wall_id, node_id, opening_id, column_id,
                furniture_id);
            clear_selection_values ();
            selected_wall_value = created[0];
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
                if (!draft_baseline.equals (plan.capture_state ())) {
                    plan.restore_state (draft_baseline);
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
            pending_edit_state = plan.capture_state ();
            pending_wall_id = selected_wall_id ();
            pending_node_id = selected_node_id ();
            pending_opening_id = selected_opening_id ();
            pending_column_id = selected_column_id ();
            pending_furniture_id = selected_furniture_id ();
            pending_installation_point_id = selected_installation_point_id ();
            pending_installation_route_id = selected_installation_route_id ();
        }

        public void finish_edit ()
        {
            if (pending_edit_state == null) {
                return;
            }
            var before = pending_edit_state;
            pending_edit_state = null;

            plan.walls.normalize (WELD_TOLERANCE);
            resolve_selection (pending_wall_id, pending_node_id, pending_opening_id,
                pending_column_id, pending_furniture_id,
                pending_installation_point_id, pending_installation_route_id);
            if (!before.equals (plan.capture_state ())) {
                push_history (before, pending_wall_id, pending_node_id,
                    pending_opening_id, pending_column_id, pending_furniture_id,
                    pending_installation_point_id,
                    pending_installation_route_id);
            }
            changed ();
        }

        public void cancel_edit ()
        {
            if (pending_edit_state == null) {
                return;
            }
            plan.restore_state (pending_edit_state);
            pending_edit_state = null;
            resolve_selection (pending_wall_id, pending_node_id, pending_opening_id,
                pending_column_id, pending_furniture_id,
                pending_installation_point_id, pending_installation_route_id);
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

            var before = plan.capture_state ();
            uint wall_id = selected_wall_id ();
            uint node_id = selected_node_id ();
            uint opening_id = selected_opening_id ();
            uint column_id = selected_column_id ();
            uint furniture_id = selected_furniture_id ();

            double radians = target * Math.PI / 180.0;
            double length = wall.length;
            wall.end.move_to (wall.start.x + Math.cos (radians) * length,
                wall.start.y + Math.sin (radians) * length);

            record_change (before, wall_id, node_id, opening_id, column_id,
                furniture_id);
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
            foreach (var opening in plan.walls.openings_on (wall)) {
                if (opening.end_offset > meters + 1e-6) {
                    error_reported (_("The wall is too short for its openings."));
                    return false;
                }
            }

            var before = plan.capture_state ();
            uint wall_id = selected_wall_id ();
            uint node_id = selected_node_id ();
            uint opening_id = selected_opening_id ();
            uint column_id = selected_column_id ();
            uint furniture_id = selected_furniture_id ();

            double radians = wall.angle_degrees * Math.PI / 180.0;
            wall.end.move_to (wall.start.x + Math.cos (radians) * meters,
                wall.start.y + Math.sin (radians) * meters);

            record_change (before, wall_id, node_id, opening_id, column_id,
                furniture_id);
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

            var before = plan.capture_state ();
            uint wall_id = selected_wall_id ();
            uint node_id = selected_node_id ();
            uint opening_id = selected_opening_id ();
            uint column_id = selected_column_id ();
            uint furniture_id = selected_furniture_id ();
            wall.thickness = thickness;
            record_change (before, wall_id, node_id, opening_id, column_id,
                furniture_id);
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
            foreach (var opening in plan.walls.openings_on (wall)) {
                if (opening.top > height + 1e-6) {
                    error_reported (_("The wall is too low for its openings."));
                    return false;
                }
            }

            var before = plan.capture_state ();
            uint wall_id = selected_wall_id ();
            uint node_id = selected_node_id ();
            uint opening_id = selected_opening_id ();
            uint column_id = selected_column_id ();
            uint furniture_id = selected_furniture_id ();
            wall.height = height;
            record_change (before, wall_id, node_id, opening_id, column_id,
                furniture_id);
            return true;
        }

        // ---- Openings and columns --------------------------------------

        // Adds a point-like element with the active placement tool, if any.
        // Returns true when the tool placed something or reported an error.
        public bool place_at (double x, double y)
        {
            if (tool_value == EditorTool.DOOR) {
                return add_opening_at (OpeningKind.DOOR, x, y) != null;
            }
            if (tool_value == EditorTool.WINDOW) {
                return add_opening_at (OpeningKind.WINDOW, x, y) != null;
            }
            if (tool_value == EditorTool.COLUMN) {
                return add_column_at (x, y) != null;
            }
            if (tool_value == EditorTool.FURNITURE) {
                return add_furniture_at (furniture_kind_value, x, y) != null;
            }
            if (tool_value == EditorTool.INSTALLATION_POINT) {
                return add_installation_point_at (installation_point_kind_value,
                    x, y) != null;
            }
            if (tool_value == EditorTool.INSTALLATION_ROUTE) {
                return add_route_draft_vertex (x, y, default_route_height ());
            }
            return false;
        }

        // Places a door or window centred at the clicked point on the wall
        // under it. The opening is clamped so it stays inside the wall.
        public Opening? add_opening_at (OpeningKind kind, double x, double y)
        {
            var wall = wall_at (x, y);
            if (wall == null) {
                error_reported (_("Place doors and windows on a wall."));
                return null;
            }
            double width = Opening.default_width (kind);
            double height = Opening.default_height (kind);
            double sill = Opening.default_sill (kind);
            if (wall.length + 1e-9 < width) {
                error_reported (_("The wall is too short for this opening."));
                return null;
            }
            double offset = wall.offset_at (x, y).clamp (width / 2.0,
                wall.length - width / 2.0);

            var before = plan.capture_state ();
            string? error = null;
            var opening = plan.walls.add_opening (wall, kind, offset, width, height,
                sill, out error);
            if (opening == null) {
                if (error != null) {
                    error_reported (error);
                }
                return null;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            clear_selection_values ();
            selected_opening_value = opening;
            selection_changed ();
            changed ();
            return opening;
        }

        // Adds a column at the snapped pointer position.
        public Column? add_column_at (double x, double y)
        {
            var point = snap (x, y);
            var before = plan.capture_state ();
            var column = plan.add_column (point.x, point.y, Column.DEFAULT_WIDTH,
                Column.DEFAULT_DEPTH, plan.default_height);
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            clear_selection_values ();
            selected_column_value = column;
            selection_changed ();
            changed ();
            return column;
        }

        // Raw opening move used while dragging, without recording history.
        public bool move_opening (Opening opening, double offset)
        {
            if (opening == null) {
                return false;
            }
            string? error = null;
            if (!plan.walls.move_opening (opening, offset, out error)) {
                return false;
            }
            changed ();
            return true;
        }

        public bool set_opening_offset (Opening opening, double offset)
        {
            if (opening == null || Math.fabs (opening.offset - offset) < 1e-9) {
                return false;
            }
            var before = plan.capture_state ();
            string? error = null;
            if (!plan.walls.move_opening (opening, offset, out error)) {
                if (error != null) {
                    error_reported (error);
                }
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        public bool set_opening_size (Opening opening, double width, double height,
            double sill)
        {
            if (opening == null) {
                return false;
            }
            double target_sill = opening.is_door ? 0.0 : sill;
            if (Math.fabs (opening.width - width) < 1e-9
                && Math.fabs (opening.height - height) < 1e-9
                && Math.fabs (opening.sill - target_sill) < 1e-9) {
                return false;
            }
            var before = plan.capture_state ();
            string? error = null;
            if (!plan.walls.resize_opening (opening, width, height, sill, out error)) {
                if (error != null) {
                    error_reported (error);
                }
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        // Raw opening resize used while dragging, without recording history.
        public bool resize_opening (Opening opening, double width,
            double height, double sill)
        {
            if (opening == null) {
                return false;
            }
            string? error = null;
            if (!plan.walls.resize_opening (opening, width, height, sill,
                out error)) {
                return false;
            }
            changed ();
            return true;
        }

        public bool set_opening_width (Opening opening, double width)
        {
            return opening != null && set_opening_size (opening, width, opening.height,
                opening.sill);
        }

        public bool set_opening_height (Opening opening, double height)
        {
            return opening != null && set_opening_size (opening, opening.width, height,
                opening.sill);
        }

        public bool set_opening_sill (Opening opening, double sill)
        {
            return opening != null && set_opening_size (opening, opening.width,
                opening.height, sill);
        }

        public bool set_opening_model (Opening opening, string model_id)
        {
            if (opening == null) {
                return false;
            }
            string normalized = model_id ?? "";
            ModelDefinition? model = null;
            if (normalized.length > 0) {
                model = plan.model_lookup (normalized);
                if (model == null || model.category
                    != ModelDefinition.category_for_opening (opening.kind)) {
                    return false;
                }
            }
            var before = plan.capture_state ();
            if (!plan.set_opening_model (opening, normalized, model)) {
                return false;
            }
            if (model != null) {
                ensure_model_asset_for_id (normalized, model);
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        // Raw column move used while dragging, without recording history.
        public bool move_column (Column column, double x, double y)
        {
            if (column == null) {
                return false;
            }
            bool moved = plan.move_column (column, x, y);
            if (moved) {
                changed ();
            }
            return moved;
        }

        public bool set_column_position (Column column, double x, double y)
        {
            if (column == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.move_column (column, x, y)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        // Raw column resize used while editing, without recording history.
        public bool resize_column (Column column, double width, double depth,
            double height)
        {
            if (column == null) {
                return false;
            }
            bool resized = plan.resize_column (column, width, depth, height);
            if (resized) {
                changed ();
            }
            return resized;
        }

        public bool set_column_size (Column column, double width, double depth,
            double height)
        {
            if (column == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.resize_column (column, width, depth, height)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        public bool set_column_x (Column column, double x)
        {
            return column != null && set_column_position (column, x, column.y);
        }

        public bool set_column_y (Column column, double y)
        {
            return column != null && set_column_position (column, column.x, y);
        }

        public bool set_column_width (Column column, double width)
        {
            return column != null && set_column_size (column, width, column.depth,
                column.height);
        }

        public bool set_column_depth (Column column, double depth)
        {
            return column != null && set_column_size (column, column.width, depth,
                column.height);
        }

        public bool set_column_height (Column column, double height)
        {
            return column != null && set_column_size (column, column.width,
                column.depth, height);
        }

        // ---- Furniture --------------------------------------------------

        // Adds a furniture piece with the active options. Wall-mounted kinds
        // always snap to a wall; free-standing kinds do so when the auto-fit
        // option is enabled. Returns null and reports a localized error when
        // a wall-mounted item is placed on a plan without walls.
        public Furniture? add_furniture_at (FurnitureKind kind, double x, double y)
        {
            if (Furniture.kind_requires_wall (kind) && plan.walls.wall_count == 0) {
                error_reported (_("Paintings and shelves need a wall."));
                return null;
            }

            // Furniture snaps to the construction grid; wall-mounted pieces
            // are then fitted to the nearest wall face by the domain.
            double point_x = snap_to_grid (x);
            double point_y = snap_to_grid (y);
            var before = plan.capture_state ();
            Furniture? item = null;
            if (furniture_model_id_value.length > 0) {
                var model = plan.model_lookup (furniture_model_id_value);
                if (model == null || model.category != ModelCategory.FURNITURE) {
                    error_reported (_("The selected model is not available."));
                    return null;
                }
                item = plan.add_model_furniture (furniture_model_id_value,
                    model, point_x, point_y);
                if (item == null) {
                    error_reported (_("The selected model cannot be placed as furniture."));
                    return null;
                }
                ensure_model_asset_for_id (furniture_model_id_value, model);
            } else {
                item = plan.add_furniture (kind, point_x, point_y);
            }
            if (auto_fit_furniture_value || Furniture.kind_requires_wall (kind)) {
                plan.fit_furniture_to_wall (item, point_x, point_y);
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            clear_selection_values ();
            selected_furniture_value = item;
            selection_changed ();
            changed ();
            return item;
        }

        // Raw furniture move used while dragging, without recording history.
        public bool move_furniture (Furniture item, double x, double y)
        {
            if (item == null) {
                return false;
            }
            bool moved = plan.move_furniture (item, x, y);
            if (moved) {
                changed ();
            }
            return moved;
        }

        // Snaps a dragged piece flush against a nearby wall. Returns false
        // when no wall is close enough, so the caller falls back to a free
        // grid move.
        public bool snap_furniture_move (Furniture item, double x, double y)
        {
            if (item == null) {
                return false;
            }
            var wall = plan.walls.nearest_wall (x, y);
            if (wall == null) {
                return false;
            }
            double distance = plan.walls.distance_to_wall_body (wall, x, y);
            double threshold = item.depth / 2.0 + wall.thickness / 2.0
                + FURNITURE_WALL_SNAP_MARGIN;
            if (distance > threshold) {
                return false;
            }
            bool moved = plan.fit_furniture_to_wall_on (item, wall, x, y);
            if (moved) {
                changed ();
            }
            return moved;
        }

        public bool set_furniture_position (Furniture item, double x, double y)
        {
            if (item == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.move_furniture (item, x, y)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        // Raw furniture resize used while editing, without recording history.
        public bool resize_furniture (Furniture item, double width, double depth)
        {
            if (item == null) {
                return false;
            }
            bool resized = plan.resize_furniture (item, width, depth);
            if (resized) {
                changed ();
            }
            return resized;
        }

        public bool set_furniture_size (Furniture item, double width, double depth)
        {
            if (item == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.resize_furniture (item, width, depth)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        public bool set_furniture_x (Furniture item, double x)
        {
            return item != null && set_furniture_position (item, x, item.y);
        }

        public bool set_furniture_y (Furniture item, double y)
        {
            return item != null && set_furniture_position (item, item.x, y);
        }

        public bool set_furniture_width (Furniture item, double width)
        {
            return item != null && set_furniture_size (item, width, item.depth);
        }

        public bool set_furniture_depth (Furniture item, double depth)
        {
            return item != null && set_furniture_size (item, item.width, depth);
        }

        // Raw furniture rotation used while dragging, without history.
        public bool rotate_furniture (Furniture item, double degrees)
        {
            if (item == null) {
                return false;
            }
            bool rotated = plan.rotate_furniture (item, degrees);
            if (rotated) {
                changed ();
            }
            return rotated;
        }

        public bool set_furniture_rotation (Furniture item, double degrees)
        {
            if (item == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.rotate_furniture (item, degrees)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        public bool set_furniture_price (Furniture item, double price)
        {
            if (item == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.set_furniture_price (item, price)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        public bool set_furniture_model (Furniture item, string model_id)
        {
            if (item == null) {
                return false;
            }
            string normalized = model_id ?? "";
            ModelDefinition? model = null;
            if (normalized.length > 0) {
                model = plan.model_lookup (normalized);
                if (model == null || model.category != ModelCategory.FURNITURE) {
                    return false;
                }
            }
            var before = plan.capture_state ();
            if (!plan.set_furniture_model (item, normalized, model)) {
                return false;
            }
            if (model != null) {
                ensure_model_asset_for_id (normalized, model);
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        // Explicit "fit to wall" action: places the item flush against the
        // nearest wall, using the item centre as the side reference.
        public bool fit_furniture_to_nearest_wall (Furniture item)
        {
            if (item == null) {
                return false;
            }
            return fit_furniture_to_wall (item, item.x, item.y);
        }

        public bool fit_furniture_to_wall (Furniture item, double reference_x,
            double reference_y)
        {
            if (item == null) {
                return false;
            }
            if (plan.walls.wall_count == 0) {
                error_reported (_("There are no walls to fit this item against."));
                return false;
            }
            var before = plan.capture_state ();
            if (plan.fit_furniture_to_wall (item, reference_x, reference_y) == null) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id ());
            changed ();
            return true;
        }

        public Furniture? furniture_by_id (uint id)
        {
            foreach (var item in plan.furniture ()) {
                if (item.id == id) {
                    return item;
                }
            }
            return null;
        }

        // ---- Installations ---------------------------------------------

        // Adds an installation point with the defaults of its kind. In 2D
        // wall-mounted points snap onto a nearby wall body; other mounts
        // land on the one-centimetre grid.
        public InstallationPoint? add_installation_point_at (
            InstallationPointKind kind, double x, double y)
        {
            return add_installation_point_with_mount (kind,
                InstallationPoint.default_mount (kind), x, y,
                InstallationPoint.default_height (kind));
        }

        public InstallationPoint? add_installation_point_with_mount (
            InstallationPointKind kind, InstallationMount mount, double x,
            double y, double height)
        {
            double point_x = snap_to_grid (x);
            double point_y = snap_to_grid (y);
            if (mount == InstallationMount.WALL) {
                var result = snap (x, y);
                if (result.kind == SnapKind.WALL || result.kind == SnapKind.NODE) {
                    point_x = result.x;
                    point_y = result.y;
                }
            }

            var before = plan.capture_state ();
            var point = plan.add_installation_point (kind, mount, point_x,
                point_y, height);
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            clear_selection_values ();
            selected_installation_point_value = point;
            selection_changed ();
            changed ();
            return point;
        }

        // Raw point move used while dragging in 2D or placing in 3D,
        // without recording history.
        public bool move_installation_point (InstallationPoint point, double x,
            double y, double height)
        {
            if (point == null) {
                return false;
            }
            bool moved = plan.move_installation_point (point, x, y, height);
            if (moved) {
                changed ();
            }
            return moved;
        }

        public bool set_installation_point_position (InstallationPoint point,
            double x, double y, double height)
        {
            if (point == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.move_installation_point (point, x, y, height)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public bool set_installation_point_height (InstallationPoint point,
            double height)
        {
            return point != null && set_installation_point_position (point,
                point.x, point.y, height);
        }

        public bool set_installation_point_mount (InstallationPoint point,
            InstallationMount mount)
        {
            if (point == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.set_installation_point_mount (point, mount)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public bool set_installation_point_price (InstallationPoint point,
            double price)
        {
            if (point == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.set_installation_point_price (point, price)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public bool set_installation_point_model (InstallationPoint point,
            string model_id)
        {
            if (point == null) {
                return false;
            }
            string normalized = model_id ?? "";
            ModelDefinition? model = null;
            if (normalized.length > 0) {
                model = plan.model_lookup (normalized);
                if (model == null || !ModelDefinition.point_accepts_model (
                    point.kind, model.category)) {
                    return false;
                }
            }
            var before = plan.capture_state ();
            if (!plan.set_installation_point_model (point, normalized, model)) {
                return false;
            }
            if (model != null) {
                ensure_model_asset_for_id (normalized, model);
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public InstallationPoint? installation_point_by_id (uint id)
        {
            return plan.installation_point_by_id (id);
        }

        public InstallationRoute? installation_route_by_id (uint id)
        {
            return plan.installation_route_by_id (id);
        }

        // Height used for route waypoints placed from the 2D view. Ceiling
        // and wall conduits run near the top of the default storey, plumbing
        // sits low on the wall and drains follow the floor.
        public double default_route_height ()
        {
            switch (installation_route_system_value) {
            case InstallationSystem.DRAINAGE:
                return 0.0;
            case InstallationSystem.PLUMBING:
                return 0.4;
            default:
                return plan.default_height;
            }
        }

        // Appends a waypoint to the route draft. A route is committed with
        // finish_installation_route() once it has at least two vertices.
        public bool add_route_draft_vertex (double x, double y, double height)
        {
            var vertex = InstallationVertex () {
                x = snap_to_grid (x),
                y = snap_to_grid (y),
                height = height.clamp (InstallationPoint.MINIMUM_HEIGHT,
                    InstallationPoint.MAXIMUM_HEIGHT)
            };
            route_draft += vertex;
            changed ();
            return true;
        }

        public bool remove_last_installation_route_vertex ()
        {
            if (route_draft.length == 0) {
                return false;
            }
            InstallationVertex[] updated =
                new InstallationVertex[route_draft.length - 1];
            for (int index = 0; index < updated.length; index++) {
                updated[index] = route_draft[index];
            }
            route_draft = updated;
            changed ();
            return true;
        }

        public void cancel_installation_route_draft ()
        {
            if (route_draft.length == 0) {
                return;
            }
            route_draft = {};
            changed ();
        }

        public InstallationRoute? finish_installation_route ()
        {
            if (route_draft.length < InstallationRoute.MINIMUM_VERTICES) {
                cancel_installation_route_draft ();
                return null;
            }

            var before = plan.capture_state ();
            var route = plan.add_installation_route (
                installation_route_system_value, route_draft, 0.0, 0.0);
            route_draft = {};
            if (route == null) {
                return null;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            clear_selection_values ();
            selected_installation_route_value = route;
            selection_changed ();
            changed ();
            return route;
        }

        public bool set_installation_route_radius (InstallationRoute route,
            double radius)
        {
            if (route == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.set_installation_route_radius (route, radius)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public bool set_installation_route_price_per_meter (
            InstallationRoute route, double price)
        {
            if (route == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.set_installation_route_price_per_meter (route, price)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public bool set_installation_route_vertex (InstallationRoute route,
            int index, double x, double y, double height)
        {
            if (route == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.set_installation_route_vertex (route, index, x, y,
                height)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public bool add_installation_route_vertex (InstallationRoute route,
            double x, double y, double height)
        {
            if (route == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.add_installation_route_vertex (route, x, y, height)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public bool remove_installation_route_vertex (
            InstallationRoute route, int index)
        {
            if (route == null) {
                return false;
            }
            var before = plan.capture_state ();
            if (!plan.remove_installation_route_vertex (route, index)) {
                return false;
            }
            push_history (before, selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ());
            changed ();
            return true;
        }

        public InstallationWarning[] installation_warnings ()
        {
            return InstallationValidator.validate (plan);
        }

        public string installation_warning_text (InstallationWarning warning)
        {
            switch (warning.kind) {
            case InstallationWarningKind.POINT_NEEDS_WALL:
                return _("Wall-mounted points must sit on a wall");
            case InstallationWarningKind.POINT_TOO_HIGH:
                return _("Point is above the top of its wall");
            case InstallationWarningKind.ROUTE_NEEDS_WALLS:
                return _("Add walls before routing cables or pipes");
            default:
                return "";
            }
        }

        // ---- Warnings and cost estimate --------------------------------

        public PlanWarning[] warnings ()
        {
            return PlanValidator.validate (plan);
        }

        public CostEstimate cost_estimate ()
        {
            return CostEstimator.estimate (plan);
        }

        // Localized message for a warning using the active unit system.
        public string warning_text (PlanWarning warning)
        {
            switch (warning.kind) {
            case PlanWarningKind.NEEDS_WALL:
                var kind = (FurnitureKind) warning.furniture_kind;
                if (kind == FurnitureKind.PAINTING) {
                    return _("Painting must be placed against a wall");
                }
                if (kind == FurnitureKind.SHELF) {
                    return _("Shelf must be placed against a wall");
                }
                return _("Must be placed against a wall");
            case PlanWarningKind.OUTSIDE_ROOM:
                return _("Outside the room by %s").printf (
                    units.format_excess (warning.overflow));
            case PlanWarningKind.OBSTRUCTS_DOOR:
                return _("Blocks a door");
            case PlanWarningKind.OBSTRUCTS_WINDOW:
                return _("Obstructs a window");
            case PlanWarningKind.BLOCKS_DOOR_SWING:
                return _("Blocks the door swing");
            case PlanWarningKind.OBSTRUCTS_POINT:
                switch ((InstallationPointKind) warning.point_kind) {
                case InstallationPointKind.SOCKET:
                    return _("Blocks a socket");
                case InstallationPointKind.SWITCH:
                    return _("Blocks a switch");
                case InstallationPointKind.FAUCET:
                    return _("Blocks a faucet");
                default:
                    return _("Blocks an installation point");
                }
            default:
                return "";
            }
        }

        // Project-level defaults for new walls. They live in the document
        // but not in the graph snapshot: undo restores geometry, not
        // preferences.
        public void set_default_thickness (double meters)
        {
            double previous = plan.default_thickness;
            plan.default_thickness = meters;
            if (plan.default_thickness != previous) {
                mark_modified ();
            }
            changed ();
        }

        public void set_default_height (double meters)
        {
            double previous = plan.default_height;
            plan.default_height = meters;
            if (plan.default_height != previous) {
                mark_modified ();
            }
            changed ();
        }

        public bool delete_selection ()
        {
            if (selected_installation_point_value != null) {
                var point = selected_installation_point_value;
                var before = plan.capture_state ();
                uint point_id = point.id;
                plan.remove_installation_point (point);
                clear_selection_values ();
                record_change (before, 0, 0, 0, 0, 0, point_id);
                selection_changed ();
                return true;
            }

            if (selected_installation_route_value != null) {
                var route = selected_installation_route_value;
                var before = plan.capture_state ();
                uint route_id = route.id;
                plan.remove_installation_route (route);
                clear_selection_values ();
                record_change (before, 0, 0, 0, 0, 0, 0, route_id);
                selection_changed ();
                return true;
            }

            if (selected_furniture_value != null) {
                var item = selected_furniture_value;
                var before = plan.capture_state ();
                uint furniture_id = item.id;
                plan.remove_furniture (item);
                clear_selection_values ();
                record_change (before, 0, 0, 0, 0, furniture_id);
                selection_changed ();
                return true;
            }

            if (selected_opening_value != null) {
                var opening = selected_opening_value;
                var before = plan.capture_state ();
                uint opening_id = opening.id;
                plan.walls.remove_opening (opening);
                clear_selection_values ();
                record_change (before, 0, 0, opening_id, 0);
                selection_changed ();
                return true;
            }

            if (selected_column_value != null) {
                var column = selected_column_value;
                var before = plan.capture_state ();
                uint column_id = column.id;
                plan.remove_column (column);
                clear_selection_values ();
                record_change (before, 0, 0, 0, column_id);
                selection_changed ();
                return true;
            }

            if (selected_node_value != null) {
                var node = selected_node_value;
                var before = plan.capture_state ();
                uint node_id = node.id;
                plan.walls.remove_node (node);
                clear_selection_values ();
                record_change (before, 0, node_id);
                selection_changed ();
                return true;
            }

            if (selected_wall_value != null) {
                var wall = selected_wall_value;
                var before = plan.capture_state ();
                uint wall_id = wall.id;
                plan.walls.remove_wall (wall);
                clear_selection_values ();
                record_change (before, wall_id, 0);
                selection_changed ();
                return true;
            }
            return false;
        }

        private void clear_selection_values ()
        {
            selected_wall_value = null;
            selected_node_value = null;
            selected_opening_value = null;
            selected_column_value = null;
            selected_furniture_value = null;
            selected_installation_point_value = null;
            selected_installation_route_value = null;
        }

        // ---- History ---------------------------------------------------

        public void undo ()
        {
            if (undo_entries.length == 0) {
                return;
            }
            var entry = undo_entries[undo_entries.length - 1];
            undo_entries.remove_index (undo_entries.length - 1);
            redo_entries.add (new HistoryEntry (plan.capture_state (),
                selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ()));

            draft_value = null;
            draft_baseline = null;
            pending_edit_state = null;
            route_draft = {};
            plan.restore_state (entry.state);
            resolve_selection (entry.wall_id, entry.node_id, entry.opening_id,
                entry.column_id, entry.furniture_id,
                entry.installation_point_id, entry.installation_route_id);
            mark_modified ();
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
            undo_entries.add (new HistoryEntry (plan.capture_state (),
                selected_wall_id (), selected_node_id (),
                selected_opening_id (), selected_column_id (),
                selected_furniture_id (), selected_installation_point_id (),
                selected_installation_route_id ()));

            draft_value = null;
            draft_baseline = null;
            pending_edit_state = null;
            route_draft = {};
            plan.restore_state (entry.state);
            resolve_selection (entry.wall_id, entry.node_id, entry.opening_id,
                entry.column_id, entry.furniture_id,
                entry.installation_point_id, entry.installation_route_id);
            mark_modified ();
            changed ();
            history_changed ();
        }

        private void record_change (PlanState before, uint wall_id, uint node_id,
            uint opening_id = 0, uint column_id = 0, uint furniture_id = 0,
            uint installation_point_id = 0, uint installation_route_id = 0)
        {
            push_history (before, wall_id, node_id, opening_id, column_id,
                furniture_id, installation_point_id, installation_route_id);
            changed ();
        }

        private void push_history (PlanState state, uint wall_id, uint node_id,
            uint opening_id = 0, uint column_id = 0, uint furniture_id = 0,
            uint installation_point_id = 0, uint installation_route_id = 0)
        {
            undo_entries.add (new HistoryEntry (state, wall_id, node_id,
                opening_id, column_id, furniture_id,
                installation_point_id, installation_route_id));
            while (undo_entries.length > HISTORY_LIMIT) {
                undo_entries.remove_index (0);
            }
            redo_entries = new GLib.GenericArray<HistoryEntry> ();
            mark_modified ();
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

        private uint selected_opening_id ()
        {
            return selected_opening_value != null ? selected_opening_value.id : 0;
        }

        private uint selected_column_id ()
        {
            return selected_column_value != null ? selected_column_value.id : 0;
        }

        private uint selected_furniture_id ()
        {
            return selected_furniture_value != null ? selected_furniture_value.id : 0;
        }

        private uint selected_installation_point_id ()
        {
            return selected_installation_point_value != null
                ? selected_installation_point_value.id : 0;
        }

        private uint selected_installation_route_id ()
        {
            return selected_installation_route_value != null
                ? selected_installation_route_value.id : 0;
        }

        private void resolve_selection (uint wall_id, uint node_id,
            uint opening_id = 0, uint column_id = 0, uint furniture_id = 0,
            uint installation_point_id = 0, uint installation_route_id = 0)
        {
            clear_selection_values ();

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
            if (opening_id != 0) {
                foreach (var opening in plan.walls.openings ()) {
                    if (opening.id == opening_id) {
                        selected_opening_value = opening;
                        break;
                    }
                }
            }
            if (column_id != 0) {
                foreach (var column in plan.columns ()) {
                    if (column.id == column_id) {
                        selected_column_value = column;
                        break;
                    }
                }
            }
            if (furniture_id != 0) {
                foreach (var item in plan.furniture ()) {
                    if (item.id == furniture_id) {
                        selected_furniture_value = item;
                        break;
                    }
                }
            }
            if (installation_point_id != 0) {
                selected_installation_point_value =
                    plan.installation_point_by_id (installation_point_id);
            }
            if (installation_route_id != 0) {
                selected_installation_route_value =
                    plan.installation_route_by_id (installation_route_id);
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
            plan.bounds (out minimum_x, out minimum_y, out maximum_x, out maximum_y);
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
            double previous = plan.pixels_per_meter;
            plan.pixels_per_meter = pixels_per_meter;
            if (plan.pixels_per_meter != previous) {
                mark_modified ();
            }
            camera.set_plan_scale (plan.pixels_per_meter);
            camera_changed ();
            changed ();
        }

        public void set_orientation (double degrees)
        {
            double previous = plan.orientation_degrees;
            plan.orientation_degrees = degrees;
            if (plan.orientation_degrees != previous) {
                mark_modified ();
            }
            changed ();
        }

        public void set_floor_price_per_square_meter (double price)
        {
            double previous = plan.floor_price_per_square_meter;
            plan.floor_price_per_square_meter = price;
            if (plan.floor_price_per_square_meter != previous) {
                mark_modified ();
            }
            changed ();
        }

        public void set_wall_price_per_square_meter (double price)
        {
            double previous = plan.wall_price_per_square_meter;
            plan.wall_price_per_square_meter = price;
            if (plan.wall_price_per_square_meter != previous) {
                mark_modified ();
            }
            changed ();
        }

        public bool set_floor_material (string id)
        {
            var material = plan.finish_lookup (id);
            if (material == null || material.category != FinishCategory.FLOOR) {
                return false;
            }
            if (plan.floor_material_id == id) {
                return false;
            }
            plan.floor_material_id = id;
            plan.floor_price_per_square_meter = material.price_per_unit;
            ensure_finish_asset_for (id);
            mark_modified ();
            changed ();
            return true;
        }

        public bool set_wall_material (string id)
        {
            var material = plan.finish_lookup (id);
            if (material == null || material.category != FinishCategory.WALL) {
                return false;
            }
            if (plan.wall_material_id == id) {
                return false;
            }
            plan.wall_material_id = id;
            plan.wall_price_per_square_meter = material.price_per_unit;
            ensure_finish_asset_for (id);
            mark_modified ();
            changed ();
            return true;
        }

        public bool set_skirting_enabled (bool enabled)
        {
            if (plan.skirting_enabled == enabled) {
                return false;
            }
            plan.skirting_enabled = enabled;
            if (enabled && plan.skirting_price_per_meter <= 0.0) {
                plan.skirting_price_per_meter =
                    plan.skirting_material.price_per_unit;
            }
            mark_modified ();
            changed ();
            return true;
        }

        public bool set_skirting_material (string id)
        {
            var material = plan.finish_lookup (id);
            if (material == null
                || material.category != FinishCategory.SKIRTING
                || plan.skirting_material_id == id) {
                return false;
            }
            plan.skirting_material_id = id;
            plan.skirting_price_per_meter = material.price_per_unit;
            ensure_finish_asset_for (id);
            mark_modified ();
            changed ();
            return true;
        }

        public void set_skirting_height (double meters)
        {
            double previous = plan.skirting_height;
            plan.skirting_height = meters;
            if (plan.skirting_height != previous) {
                mark_modified ();
            }
            changed ();
        }

        public void set_skirting_price_per_meter (double price)
        {
            double previous = plan.skirting_price_per_meter;
            plan.skirting_price_per_meter = price;
            if (plan.skirting_price_per_meter != previous) {
                mark_modified ();
            }
            changed ();
        }

        public bool set_crown_enabled (bool enabled)
        {
            if (plan.crown_enabled == enabled) {
                return false;
            }
            plan.crown_enabled = enabled;
            if (enabled && plan.crown_price_per_meter <= 0.0) {
                plan.crown_price_per_meter =
                    plan.crown_material.price_per_unit;
            }
            mark_modified ();
            changed ();
            return true;
        }

        public bool set_crown_material (string id)
        {
            var material = plan.finish_lookup (id);
            if (material == null || material.category != FinishCategory.CROWN
                || plan.crown_material_id == id) {
                return false;
            }
            plan.crown_material_id = id;
            plan.crown_price_per_meter = material.price_per_unit;
            ensure_finish_asset_for (id);
            mark_modified ();
            changed ();
            return true;
        }

        public void set_crown_height (double meters)
        {
            double previous = plan.crown_height;
            plan.crown_height = meters;
            if (plan.crown_height != previous) {
                mark_modified ();
            }
            changed ();
        }

        public void set_crown_price_per_meter (double price)
        {
            double previous = plan.crown_price_per_meter;
            plan.crown_price_per_meter = price;
            if (plan.crown_price_per_meter != previous) {
                mark_modified ();
            }
            changed ();
        }

        public void set_sun_hour (double hour)
        {
            double previous = plan.sun_hour;
            plan.sun_hour = hour;
            if (plan.sun_hour != previous) {
                mark_modified ();
            }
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
            if (selected_opening_value != null) {
                if (selected_opening_value.is_door) {
                    return _("Door · %s × %s").printf (
                        units.format_length (selected_opening_value.width),
                        units.format_length (selected_opening_value.height));
                }
                return _("Window · %s × %s").printf (
                    units.format_length (selected_opening_value.width),
                    units.format_length (selected_opening_value.height));
            }
            if (selected_column_value != null) {
                return _("Column · %s × %s").printf (
                    units.format_length (selected_column_value.width),
                    units.format_length (selected_column_value.depth));
            }
            if (selected_furniture_value != null) {
                return "%s · %s × %s".printf (
                    Furniture.kind_label (selected_furniture_value.kind),
                    units.format_length (selected_furniture_value.width),
                    units.format_length (selected_furniture_value.depth));
            }
            if (selected_installation_point_value != null) {
                return "%s · %s".printf (
                    InstallationPoint.kind_label (
                        selected_installation_point_value.kind),
                    units.format_length (selected_installation_point_value.height));
            }
            if (selected_installation_route_value != null) {
                return "%s · %s".printf (
                    InstallationRoute.system_label (
                        selected_installation_route_value.system),
                    units.format_length (
                        selected_installation_route_value.length ()));
            }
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
