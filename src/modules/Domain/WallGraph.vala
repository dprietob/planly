namespace Planly.Domain {

    // The floor plan topology: a planar graph of shared nodes and straight
    // wall segments, all in meters.
    //
    // The graph keeps itself planar. Acquiring a point that falls on top of
    // an existing wall splits that wall there, and connecting two nodes
    // splits every wall the new segment crosses, so rooms remain closed
    // loops of nodes even after T-junctions or crosses are drawn.
    //
    // Rooms are not stored: they are derived from the closed faces of the
    // graph every time they are requested, which keeps a single source of
    // truth for walls and rooms.
    public class WallGraph : Object
    {

        public const double DEFAULT_THICKNESS = WallSegment.DEFAULT_THICKNESS;
        public const double DEFAULT_HEIGHT = WallSegment.DEFAULT_HEIGHT;

        // Shortest wall or thickness the graph accepts, in meters.
        public const double MINIMUM_SEGMENT_LENGTH = 0.01;
        public const double MINIMUM_THICKNESS = 0.01;
        public const double MINIMUM_HEIGHT = 0.1;

        private const double POSITION_EPSILON = 1e-7;
        private const double ANGLE_EPSILON = 1e-9;
        private const double MINIMUM_ROOM_AREA = 1e-6;

        private GLib.GenericArray<Node> node_list = new GLib.GenericArray<Node> ();
        private GLib.GenericArray<WallSegment> wall_list = new GLib.GenericArray<WallSegment> ();
        private GLib.GenericArray<Opening> opening_list = new GLib.GenericArray<Opening> ();

        private uint next_node_id = 1;
        private uint next_wall_id = 1;
        private uint next_opening_id = 1;

        public int node_count {
            get {
                return node_list.length;
            }
        }

        public int wall_count {
            get {
                return wall_list.length;
            }
        }

        public int opening_count {
            get {
                return opening_list.length;
            }
        }

        // Adds a detached node. Drawing starts here; `acquire_node` is the
        // operation to use once the user clicks an existing plan.
        public Node add_node (double x, double y)
        {
            var node = new Node (x, y);
            node.id = next_node_id++;
            node_list.add (node);
            return node;
        }

        public Node[] nodes ()
        {
            Node[] copy = {};
            foreach (var node in node_list) {
                copy += node;
            }
            return copy;
        }

        public WallSegment[] walls ()
        {
            WallSegment[] copy = {};
            foreach (var wall in wall_list) {
                copy += wall;
            }
            return copy;
        }

        public Opening[] openings ()
        {
            Opening[] copy = {};
            foreach (var opening in opening_list) {
                copy += opening;
            }
            return copy;
        }

        // Openings hosted by one wall, ordered from start to end.
        public Opening[] openings_on (WallSegment wall)
        {
            Opening[] matches = {};
            foreach (var opening in opening_list) {
                if (opening.wall == wall) {
                    matches += opening;
                }
            }
            // Insertion sort by offset: a wall holds only a handful of
            // openings and keeping the result ordered makes geometry and
            // hit testing deterministic.
            for (uint index = 1; index < matches.length; index++) {
                var opening = matches[index];
                int position = (int) index - 1;
                while (position >= 0 && matches[position].offset > opening.offset) {
                    matches[position + 1] = matches[position];
                    position--;
                }
                matches[position + 1] = opening;
            }
            return matches;
        }

        public void clear ()
        {
            node_list = new GLib.GenericArray<Node> ();
            wall_list = new GLib.GenericArray<WallSegment> ();
            opening_list = new GLib.GenericArray<Opening> ();
            next_node_id = 1;
            next_wall_id = 1;
            next_opening_id = 1;
        }

        // Copies the graph into plain values. The ids travel with the copy,
        // so a selection taken before an edit can be resolved after undo.
        public PlanState capture_state ()
        {
            NodeState[] nodes = new NodeState[node_list.length];
            int node_cursor = 0;
            foreach (var node in node_list) {
                nodes[node_cursor] = { node.id, node.x, node.y };
                node_cursor++;
            }

            WallState[] walls = new WallState[wall_list.length];
            int wall_cursor = 0;
            foreach (var wall in wall_list) {
                walls[wall_cursor] = {
                    wall.id, wall.start.id, wall.end.id, wall.thickness, wall.height
                };
                wall_cursor++;
            }

            OpeningState[] openings = new OpeningState[opening_list.length];
            int opening_cursor = 0;
            foreach (var opening in opening_list) {
                openings[opening_cursor] = {
                    opening.id,
                    opening.wall.id,
                    (int) opening.kind,
                    opening.offset,
                    opening.width,
                    opening.height,
                    opening.sill,
                    opening.model_id
                };
                opening_cursor++;
            }

            ColumnState[] columns = {};
            FurnitureState[] furniture = {};
            var state = new PlanState (nodes, walls, openings, columns, furniture);
            state.next_node_id = next_node_id;
            state.next_wall_id = next_wall_id;
            state.next_opening_id = next_opening_id;
            return state;
        }

        // Rebuilds the graph from a snapshot, keeping every id. Restoring is
        // an undo operation, so it replaces the contents instead of merging.
        public void restore_state (PlanState state)
        {
            clear ();

            var nodes_by_id = new GLib.HashTable<uint, Node> (
                GLib.direct_hash, GLib.direct_equal);
            foreach (var node_state in state.nodes) {
                var node = new Node (node_state.x, node_state.y);
                node.id = node_state.id;
                node_list.add (node);
                nodes_by_id.insert (node_state.id, node);
            }

            var walls_by_id = new GLib.HashTable<uint, WallSegment> (
                GLib.direct_hash, GLib.direct_equal);
            foreach (var wall_state in state.walls) {
                var start = nodes_by_id.lookup (wall_state.start_id);
                var end = nodes_by_id.lookup (wall_state.end_id);
                if (start == null || end == null || start == end) {
                    continue;
                }
                var wall = new WallSegment.with_dimensions (start, end,
                    wall_state.thickness, wall_state.height);
                wall.id = wall_state.id;
                wall_list.add (wall);
                walls_by_id.insert (wall_state.id, wall);
            }

            foreach (var opening_state in state.openings) {
                var wall = walls_by_id.lookup (opening_state.wall_id);
                if (wall == null) {
                    continue;
                }
                var opening = new Opening ((OpeningKind) opening_state.kind, wall);
                opening.id = opening_state.id;
                opening.offset = opening_state.offset;
                opening.width = opening_state.width;
                opening.height = opening_state.height;
                opening.sill = opening_state.sill;
                opening.model_id = opening_state.model_id;
                opening_list.add (opening);
            }

            next_node_id = state.next_node_id;
            next_wall_id = state.next_wall_id;
            next_opening_id = state.next_opening_id;
            remove_orphan_nodes ();
        }

        // Nearest node within tolerance, or null.
        public Node? node_at (double x, double y, double tolerance)
        {
            Node? best = null;
            double best_distance = tolerance;
            foreach (var node in node_list) {
                double distance = node.distance_to_point (x, y);
                if (distance <= best_distance) {
                    best_distance = distance;
                    best = node;
                }
            }
            return best;
        }

        // Nearest wall whose drawn body (centre line plus half thickness)
        // contains the point within tolerance, or null.
        public WallSegment? wall_at (double x, double y, double tolerance)
        {
            WallSegment? best = null;
            double best_distance = double.MAX;
            foreach (var wall in wall_list) {
                double distance = distance_to_segment (x, y, wall) - wall.thickness / 2.0;
                if (distance <= tolerance && distance < best_distance) {
                    best_distance = distance;
                    best = wall;
                }
            }
            return best;
        }

        // Nearest wall by distance to its body, with no distance limit. Used
        // when fitting furniture to the closest wall.
        public WallSegment? nearest_wall (double x, double y)
        {
            WallSegment? best = null;
            double best_distance = double.MAX;
            foreach (var wall in wall_list) {
                double distance = distance_to_wall_body (wall, x, y);
                if (distance < best_distance) {
                    best_distance = distance;
                    best = wall;
                }
            }
            return best;
        }

        // Distance from a point to the drawn body of a wall (zero when the
        // point lies inside or on the wall). Used for furniture wall snapping.
        public double distance_to_wall_body (WallSegment wall, double x, double y)
        {
            if (wall == null) {
                return double.MAX;
            }
            return Math.fmax (0.0,
                distance_to_segment (x, y, wall) - wall.thickness / 2.0);
        }

        // Resolves the point where a click or a drag ended. Reuses a nearby
        // node, splits the wall under the point when there is one (adhesion
        // of a new wall to an existing one), or creates a node in empty
        // space.
        public Node acquire_node (double x, double y, double tolerance)
        {
            var existing = node_at (x, y, tolerance);
            if (existing != null) {
                return existing;
            }

            var wall = wall_at (x, y, tolerance);
            if (wall != null) {
                double parameter = projection_parameter (wall, x, y);
                double length = wall.length;
                if (parameter * length < MINIMUM_SEGMENT_LENGTH) {
                    return wall.start;
                }
                if ((1.0 - parameter) * length < MINIMUM_SEGMENT_LENGTH) {
                    return wall.end;
                }
                var split = split_wall (wall, parameter);
                if (split != null) {
                    return split;
                }
            }

            return add_node (x, y);
        }

        // Adds a wall between two nodes, splitting every wall it crosses so
        // the result stays planar. Returns the created pieces (more than one
        // when the wall crosses existing ones) or an empty array plus a
        // localized error message.
        public WallSegment[] add_wall (Node start, Node end, double thickness, double height,
            out string? error)
        {
            error = null;

            if (!contains_node (start) || !contains_node (end)) {
                error = _("Both ends of the wall must belong to the plan.");
                return {};
            }
            if (start == end) {
                error = _("A wall needs two different ends.");
                return {};
            }
            if (!(thickness >= MINIMUM_THICKNESS)) {
                error = _("The wall thickness is too small.");
                return {};
            }
            if (!(height >= MINIMUM_HEIGHT)) {
                error = _("The wall height is too small.");
                return {};
            }
            if (start.distance_to (end) < MINIMUM_SEGMENT_LENGTH) {
                error = _("The wall is too short.");
                return {};
            }
            if (find_wall_between (start, end, null) != null) {
                error = _("There is already a wall between these points.");
                return {};
            }

            // Endpoints may sit in the middle of an older wall (for instance
            // after a weld), so split those walls first.
            split_walls_through_node (start);
            split_walls_through_node (end);

            // Crossings are kept in parallel arrays and ordered by their
            // parameter along the new wall before the wall is built.
            double[] crossing_parameters = {};
            double[] crossing_xs = {};
            double[] crossing_ys = {};
            Node[] crossing_nodes = {};

            foreach (var wall in walls ()) {
                if (wall.touches (start) || wall.touches (end)) {
                    continue;
                }

                double new_parameter;
                double wall_parameter;
                if (!segment_intersection (start.x, start.y, end.x, end.y,
                    wall.start.x, wall.start.y, wall.end.x, wall.end.y,
                    out new_parameter, out wall_parameter)) {
                    continue;
                }
                if (new_parameter <= POSITION_EPSILON
                    || new_parameter >= 1.0 - POSITION_EPSILON
                    || wall_parameter <= POSITION_EPSILON
                    || wall_parameter >= 1.0 - POSITION_EPSILON) {
                    continue;
                }

                double x = start.x + (end.x - start.x) * new_parameter;
                double y = start.y + (end.y - start.y) * new_parameter;
                var node = add_node (x, y);
                crossing_parameters += new_parameter;
                crossing_xs += x;
                crossing_ys += y;
                crossing_nodes += node;

                split_wall_with_node (wall, node);
            }

            sort_crossings (ref crossing_parameters, ref crossing_xs, ref crossing_ys,
                ref crossing_nodes);

            WallSegment[] created = {};
            Node previous = start;
            for (uint index = 0; index < crossing_parameters.length; index++) {
                if (previous.distance_to_point (crossing_xs[index], crossing_ys[index])
                    < MINIMUM_SEGMENT_LENGTH) {
                    continue;
                }
                var node = crossing_nodes[index];
                var piece = create_piece (previous, node, thickness, height);
                if (piece != null) {
                    created += piece;
                }
                previous = node;
            }
            var last_piece = create_piece (previous, end, thickness, height);
            if (last_piece != null) {
                created += last_piece;
            }

            return created;
        }

        private WallSegment? create_piece (Node start, Node end, double thickness, double height)
        {
            if (start == end || start.distance_to (end) < MINIMUM_SEGMENT_LENGTH) {
                return null;
            }
            var wall = new WallSegment.with_dimensions (start, end, thickness, height);
            wall.id = next_wall_id++;
            wall_list.add (wall);
            return wall;
        }

        // Splits a wall at a parameter in 0..1 and returns the new node.
        // Near the ends it returns the existing node instead of creating a
        // sliver wall.
        public Node? split_wall (WallSegment wall, double parameter)
        {
            if (!contains_wall (wall)) {
                return null;
            }

            double length = wall.length;
            if (length < MINIMUM_SEGMENT_LENGTH) {
                return null;
            }

            parameter = parameter.clamp (0.0, 1.0);
            if (parameter * length < MINIMUM_SEGMENT_LENGTH) {
                return wall.start;
            }
            if ((1.0 - parameter) * length < MINIMUM_SEGMENT_LENGTH) {
                return wall.end;
            }

            var node = add_node (wall.start.x + (wall.end.x - wall.start.x) * parameter,
                wall.start.y + (wall.end.y - wall.start.y) * parameter);
            split_wall_with_node (wall, node);
            return node;
        }

        // Splits a wall at an existing node, keeping the original wall object
        // for the first half and the original id, so selections survive.
        private void split_wall_with_node (WallSegment wall, Node node)
        {
            if (node == null || wall.touches (node)) {
                return;
            }
            if (distance_to_segment (node.x, node.y, wall) > POSITION_EPSILON) {
                return;
            }

            uint index = index_of_wall (wall);
            if (index == uint.MAX) {
                return;
            }

            var original_openings = openings_on (wall);
            double split_distance = wall.start.distance_to (node);
            var tail = new WallSegment.with_dimensions (node, wall.end, wall.thickness, wall.height);
            tail.id = next_wall_id++;
            wall.set_endpoints (wall.start, node);
            wall_list.insert ((int) index + 1, tail);
            migrate_openings (original_openings, wall, tail, split_distance);
        }

        // Keeps openings when a wall is split: each opening follows the half
        // that contains its centre and its offset is rebased on the new start.
        private void migrate_openings (Opening[] openings, WallSegment first,
            WallSegment second, double split_distance)
        {
            foreach (var opening in openings) {
                if (opening.offset >= split_distance) {
                    opening.wall = second;
                    opening.offset -= split_distance;
                }
            }
            fit_openings_on_wall (first);
            fit_openings_on_wall (second);
        }

        // Re-fits the openings of a wall after the wall shrank or was split.
        // Openings keep their order and never overlap: one that no longer
        // fits between its neighbours and the wall ends is dropped rather
        // than left in an invalid position.
        private void fit_openings_on_wall (WallSegment wall)
        {
            double wall_length = wall.length;
            double previous_end = 0.0;
            foreach (var opening in openings_on (wall)) {
                if (wall_length + POSITION_EPSILON < Opening.MINIMUM_WIDTH
                    || opening.width > wall_length + POSITION_EPSILON) {
                    remove_opening_internal (opening);
                    continue;
                }
                double minimum_offset = opening.width / 2.0;
                double maximum_offset = wall_length - opening.width / 2.0;
                double offset = opening.offset.clamp (minimum_offset, maximum_offset);
                double start = offset - opening.width / 2.0;
                if (start < previous_end - POSITION_EPSILON) {
                    offset = previous_end + opening.width / 2.0;
                    if (offset > maximum_offset + POSITION_EPSILON) {
                        remove_opening_internal (opening);
                        continue;
                    }
                    offset = offset.clamp (minimum_offset, maximum_offset);
                }
                opening.offset = offset;
                previous_end = offset + opening.width / 2.0;
            }
        }

        public bool remove_wall (WallSegment wall)
        {
            uint index = index_of_wall (wall);
            if (index == uint.MAX) {
                return false;
            }
            wall_list.remove_index (index);
            remove_openings_for_wall (wall);
            remove_orphan_nodes ();
            return true;
        }

        // Removes a node and every wall attached to it.
        public bool remove_node (Node node)
        {
            if (!contains_node (node)) {
                return false;
            }
            uint index = 0;
            while (index < wall_list.length) {
                if (wall_list[index].touches (node)) {
                    var wall = wall_list[index];
                    wall_list.remove_index (index);
                    remove_openings_for_wall (wall);
                } else {
                    index++;
                }
            }
            node_list.remove (node);
            remove_orphan_nodes ();
            return true;
        }

        // ---- Openings --------------------------------------------------

        // Adds a door or window to a wall. The offset is the centre of the
        // opening from the wall start; invalid sizes or overlaps are
        // rejected with a localized message.
        public Opening? add_opening (WallSegment wall, OpeningKind kind, double offset,
            double width, double height, double sill, out string? error)
        {
            error = null;
            if (!validate_opening (wall, null, offset, width, height, sill, out error)) {
                return null;
            }

            var opening = new Opening (kind, wall);
            opening.id = next_opening_id++;
            opening.offset = offset;
            opening.width = width;
            opening.height = height;
            opening.sill = kind == OpeningKind.DOOR ? 0.0 : sill;
            opening_list.add (opening);
            return opening;
        }

        // Slides an opening along its wall, keeping every other property.
        public bool move_opening (Opening opening, double offset, out string? error)
        {
            error = null;
            if (opening == null || !contains_opening (opening)) {
                error = _("The opening does not belong to the plan.");
                return false;
            }
            if (!validate_opening (opening.wall, opening, offset, opening.width,
                opening.height, opening.sill, out error)) {
                return false;
            }
            opening.offset = offset;
            return true;
        }

        // Changes the cut of an opening; its centre stays where it was.
        public bool resize_opening (Opening opening, double width, double height,
            double sill, out string? error)
        {
            error = null;
            if (opening == null || !contains_opening (opening)) {
                error = _("The opening does not belong to the plan.");
                return false;
            }
            if (!validate_opening (opening.wall, opening, opening.offset, width,
                height, sill, out error)) {
                return false;
            }
            opening.width = width;
            opening.height = height;
            opening.sill = opening.kind == OpeningKind.DOOR ? 0.0 : sill;
            return true;
        }

        public bool remove_opening (Opening opening)
        {
            if (opening == null || !contains_opening (opening)) {
                return false;
            }
            return remove_opening_internal (opening);
        }

        private bool remove_opening_internal (Opening opening)
        {
            for (uint index = 0; index < opening_list.length; index++) {
                if (opening_list[index] == opening) {
                    opening_list.remove_index (index);
                    return true;
                }
            }
            return false;
        }

        private void remove_openings_for_wall (WallSegment wall)
        {
            uint index = 0;
            while (index < opening_list.length) {
                if (opening_list[index].wall == wall) {
                    opening_list.remove_index (index);
                } else {
                    index++;
                }
            }
        }

        // Opening under the point, or null. Ties go to the opening whose
        // centre is closest.
        public Opening? opening_at (double x, double y, double tolerance)
        {
            Opening? best = null;
            double best_score = double.MAX;
            foreach (var opening in opening_list) {
                if (!opening.contains (x, y, tolerance)) {
                    continue;
                }
                double score = Math.fabs (opening.wall.offset_at (x, y) - opening.offset);
                if (score < best_score) {
                    best_score = score;
                    best = opening;
                }
            }
            return best;
        }

        private bool contains_opening (Opening opening)
        {
            for (uint index = 0; index < opening_list.length; index++) {
                if (opening_list[index] == opening) {
                    return true;
                }
            }
            return false;
        }

        private bool validate_opening (WallSegment wall, Opening? ignored,
            double offset, double width, double height, double sill, out string? error)
        {
            error = null;
            if (wall == null || !contains_wall (wall)) {
                error = _("The opening must be hosted by a wall of the plan.");
                return false;
            }
            if (!(offset == offset) || !(width == width) || !(height == height)
                || !(sill == sill)) {
                error = _("The opening has an invalid size.");
                return false;
            }
            if (!(width >= Opening.MINIMUM_WIDTH)) {
                error = _("The opening is too narrow.");
                return false;
            }
            if (!(height >= Opening.MINIMUM_HEIGHT)) {
                error = _("The opening is too low.");
                return false;
            }
            if (!(sill >= Opening.MINIMUM_SILL)) {
                error = _("The opening sill cannot be negative.");
                return false;
            }
            double start = offset - width / 2.0;
            double end = offset + width / 2.0;
            if (start < -POSITION_EPSILON || end > wall.length + POSITION_EPSILON) {
                error = _("The opening does not fit along the wall.");
                return false;
            }
            if (sill + height > wall.height + POSITION_EPSILON) {
                error = _("The opening is taller than the wall.");
                return false;
            }
            foreach (var other in opening_list) {
                if (other == ignored || other.wall != wall) {
                    continue;
                }
                if (start < other.end_offset - POSITION_EPSILON
                    && end > other.start_offset + POSITION_EPSILON) {
                    error = _("The opening overlaps another opening on this wall.");
                    return false;
                }
            }
            return true;
        }

        // Merges every pair of nodes closer than tolerance, then drops walls
        // that became degenerate or duplicated. Used after dragging nodes.
        public void weld (double tolerance)
        {
            bool merged = true;
            while (merged) {
                merged = false;
                for (uint first = 0; first < node_list.length && !merged; first++) {
                    for (uint second = first + 1; second < node_list.length; second++) {
                        if (node_list[first].distance_to (node_list[second]) <= tolerance) {
                            merge_node_into (node_list[second], node_list[first]);
                            merged = true;
                            break;
                        }
                    }
                }
            }
            prune_walls ();
            remove_orphan_nodes ();
            foreach (var wall in walls ()) {
                fit_openings_on_wall (wall);
            }
        }

        private void merge_node_into (Node absorbed, Node keeper)
        {
            foreach (var wall in wall_list) {
                if (wall.start == absorbed) {
                    wall.set_endpoints (keeper, wall.end);
                }
                if (wall.end == absorbed) {
                    wall.set_endpoints (wall.start, keeper);
                }
            }
            node_list.remove (absorbed);
            prune_walls ();
        }

        private void prune_walls ()
        {
            uint index = 0;
            while (index < wall_list.length) {
                var wall = wall_list[index];
                bool degenerate = wall.start == wall.end
                    || wall.length < MINIMUM_SEGMENT_LENGTH
                    || find_wall_between (wall.start, wall.end, wall) != null;
                if (degenerate) {
                    wall_list.remove_index (index);
                    remove_openings_for_wall (wall);
                } else {
                    index++;
                }
            }
        }

        private void remove_orphan_nodes ()
        {
            uint index = 0;
            while (index < node_list.length) {
                if (walls_at (node_list[index]).length == 0) {
                    node_list.remove_index (index);
                } else {
                    index++;
                }
            }
        }

        public WallSegment[] walls_at (Node node)
        {
            WallSegment[] attached = {};
            foreach (var wall in wall_list) {
                if (wall.touches (node)) {
                    attached += wall;
                }
            }
            return attached;
        }

        public int degree (Node node)
        {
            return walls_at (node).length;
        }

        // Closest point on a wall to (x, y), clamped to the segment. Returns
        // false when the wall does not belong to this graph.
        public bool project_on_wall (WallSegment wall, double x, double y,
            out double projected_x, out double projected_y)
        {
            projected_x = x;
            projected_y = y;
            if (!contains_wall (wall)) {
                return false;
            }
            double parameter = projection_parameter (wall, x, y);
            projected_x = wall.start.x + (wall.end.x - wall.start.x) * parameter;
            projected_y = wall.start.y + (wall.end.y - wall.start.y) * parameter;
            return true;
        }

        // Restores the planarity invariants after an edit: merges coincident
        // nodes, splits walls that pass through a node or cross another
        // wall, and drops degenerate pieces. Used after dragging.
        public void normalize (double tolerance)
        {
            weld (tolerance);
            foreach (var node in nodes ()) {
                split_walls_through_node (node);
            }
            split_all_crossings ();
            prune_walls ();
            remove_orphan_nodes ();
            foreach (var wall in walls ()) {
                fit_openings_on_wall (wall);
            }
        }

        // Splits every pair of walls that properly cross. Each split makes
        // the two pieces share the new node, so the loop converges.
        private void split_all_crossings ()
        {
            bool changed = true;
            int guard = wall_list.length * wall_list.length + 16;

            while (changed && guard > 0) {
                changed = false;
                guard--;
                var snapshot = walls ();
                for (int first = 0; first < snapshot.length && !changed; first++) {
                    for (int second = first + 1; second < snapshot.length; second++) {
                        var first_wall = snapshot[first];
                        var second_wall = snapshot[second];
                        if (!contains_wall (first_wall) || !contains_wall (second_wall)) {
                            continue;
                        }
                        if (first_wall.touches (second_wall.start)
                            || first_wall.touches (second_wall.end)) {
                            continue;
                        }

                        double first_parameter;
                        double second_parameter;
                        if (!segment_intersection (first_wall.start.x, first_wall.start.y,
                            first_wall.end.x, first_wall.end.y,
                            second_wall.start.x, second_wall.start.y,
                            second_wall.end.x, second_wall.end.y,
                            out first_parameter, out second_parameter)) {
                            continue;
                        }
                        if (first_parameter <= POSITION_EPSILON
                            || first_parameter >= 1.0 - POSITION_EPSILON
                            || second_parameter <= POSITION_EPSILON
                            || second_parameter >= 1.0 - POSITION_EPSILON) {
                            continue;
                        }

                        var node = add_node (
                            first_wall.start.x
                            + (first_wall.end.x - first_wall.start.x) * first_parameter,
                            first_wall.start.y
                            + (first_wall.end.y - first_wall.start.y) * first_parameter);
                        split_wall_with_node (first_wall, node);
                        split_wall_with_node (second_wall, node);
                        changed = true;
                        break;
                    }
                }
            }
        }

        // Splits every wall whose interior contains the node.
        private void split_walls_through_node (Node node)
        {
            foreach (var wall in walls ()) {
                if (wall.touches (node)) {
                    continue;
                }
                if (distance_to_segment (node.x, node.y, wall) <= POSITION_EPSILON) {
                    split_wall_with_node (wall, node);
                }
            }
        }

        private bool contains_node (Node node)
        {
            for (uint index = 0; index < node_list.length; index++) {
                if (node_list[index] == node) {
                    return true;
                }
            }
            return false;
        }

        private bool contains_wall (WallSegment wall)
        {
            return index_of_wall (wall) != uint.MAX;
        }

        private WallSegment? find_wall_between (Node start, Node end, WallSegment? excluded)
        {
            foreach (var wall in wall_list) {
                if (wall == excluded) {
                    continue;
                }
                if ((wall.start == start && wall.end == end)
                    || (wall.start == end && wall.end == start)) {
                    return wall;
                }
            }
            return null;
        }

        private uint index_of_wall (WallSegment wall)
        {
            for (uint index = 0; index < wall_list.length; index++) {
                if (wall_list[index] == wall) {
                    return index;
                }
            }
            return uint.MAX;
        }

        // Closed faces of the graph, as rooms. The outer face of every
        // connected component has negative signed area and is discarded, and
        // zero-area faces produced by dangling walls are filtered out.
        public Room[] rooms ()
        {
            Room[] result = {};
            var visited_walls = new GLib.GenericArray<WallSegment> ();
            var visited_starts = new GLib.GenericArray<Node> ();

            foreach (var wall in wall_list) {
                for (int direction = 0; direction < 2; direction++) {
                    var from = direction == 0 ? wall.start : wall.end;
                    var to = direction == 0 ? wall.end : wall.start;
                    if (was_visited (visited_walls, visited_starts, wall, from)) {
                        continue;
                    }

                    Node[] loop = {};
                    var current_wall = wall;
                    var current_from = from;
                    var current_to = to;
                    int guard = wall_list.length * 4 + 16;

                    do {
                        loop += current_from;
                        visited_walls.add (current_wall);
                        visited_starts.add (current_from);

                        WallSegment? next_wall;
                        Node? next_to;
                        if (!next_half_edge (current_to, current_from,
                                out next_wall, out next_to)) {
                            break;
                        }
                        current_wall = next_wall;
                        current_from = current_to;
                        current_to = next_to;
                        guard--;
                    } while (guard > 0 && !(current_wall == wall && current_from == from));

                    var outline = clean_loop (loop);
                    if (outline.length < 6) {
                        continue;
                    }
                    if (signed_area (outline) <= MINIMUM_ROOM_AREA) {
                        continue;
                    }
                    result += new Room (outline);
                }
            }

            return result;
        }

        public double total_room_area ()
        {
            double total = 0.0;
            foreach (var room in rooms ()) {
                total += room.area;
            }
            return total;
        }

        private bool was_visited (GLib.GenericArray<WallSegment> walls,
            GLib.GenericArray<Node> starts, WallSegment wall, Node start)
        {
            for (uint index = 0; index < walls.length; index++) {
                if (walls[index] == wall && starts[index] == start) {
                    return true;
                }
            }
            return false;
        }

        // Walks the face that leaves `at` towards the edge immediately
        // clockwise from the way we came in. This enumerates each face once,
        // with the interior on the left (positive signed area).
        private bool next_half_edge (Node at, Node came_from,
            out WallSegment? wall, out Node? next)
        {
            wall = null;
            next = null;

            double target = Math.atan2 (came_from.y - at.y, came_from.x - at.x);
            if (target < 0.0) {
                target += 2.0 * Math.PI;
            }

            double best_below = -1.0;
            WallSegment? below_wall = null;
            Node? below_next = null;

            double largest = -1.0;
            WallSegment? largest_wall = null;
            Node? largest_next = null;

            foreach (var candidate in wall_list) {
                var neighbor = candidate.other_end (at);
                if (neighbor == null) {
                    continue;
                }
                double angle = Math.atan2 (neighbor.y - at.y, neighbor.x - at.x);
                if (angle < 0.0) {
                    angle += 2.0 * Math.PI;
                }

                if (angle > largest) {
                    largest = angle;
                    largest_wall = candidate;
                    largest_next = neighbor;
                }
                if (angle < target - ANGLE_EPSILON && angle > best_below) {
                    best_below = angle;
                    below_wall = candidate;
                    below_next = neighbor;
                }
            }

            if (below_wall != null) {
                wall = below_wall;
                next = below_next;
                return true;
            }
            if (largest_wall != null) {
                wall = largest_wall;
                next = largest_next;
                return true;
            }
            return false;
        }

        // Removes duplicated points and out-and-back spurs (a, b, a) from a
        // face loop. Without the cleanup, a dangling wall would leave a
        // zero-width spike in the room outline.
        private double[] clean_loop (Node[] loop)
        {
            double[] coordinates = {};
            foreach (var node in loop) {
                coordinates += node.x;
                coordinates += node.y;
            }

            bool changed = true;
            int count = coordinates.length / 2;
            while (changed && count >= 3) {
                changed = false;
                for (int index = 0; index < count; index++) {
                    int previous = (index - 1 + count) % count;
                    int next = (index + 1) % count;
                    if (same_point (coordinates, previous, index)
                        || same_point (coordinates, previous, next)) {
                        coordinates = remove_point (coordinates, index);
                        count = coordinates.length / 2;
                        changed = true;
                        break;
                    }
                }
            }
            return coordinates;
        }

        // Removes the (x, y) pair at point_index from a flat coordinate array.
        private static double[] remove_point (double[] coordinates, int point_index)
        {
            double[] reduced = {};
            int count = coordinates.length / 2;
            for (int index = 0; index < count; index++) {
                if (index != point_index) {
                    reduced += coordinates[index * 2];
                    reduced += coordinates[index * 2 + 1];
                }
            }
            return reduced;
        }

        private static bool same_point (double[] coordinates, int first, int second)
        {
            return Math.fabs (coordinates[first * 2] - coordinates[second * 2])
                <= POSITION_EPSILON
                && Math.fabs (coordinates[first * 2 + 1] - coordinates[second * 2 + 1])
                <= POSITION_EPSILON;
        }

        private static double signed_area (double[] coordinates)
        {
            int count = coordinates.length / 2;
            double doubled = 0.0;
            for (int index = 0; index < count; index++) {
                int next = (index + 1) % count;
                doubled += coordinates[index * 2] * coordinates[next * 2 + 1]
                    - coordinates[next * 2] * coordinates[index * 2 + 1];
            }
            return doubled / 2.0;
        }

        // Axis-aligned bounds of every node. All zeros when the plan is empty.
        public void bounds (out double minimum_x, out double minimum_y,
            out double maximum_x, out double maximum_y)
        {
            minimum_x = 0.0;
            minimum_y = 0.0;
            maximum_x = 0.0;
            maximum_y = 0.0;
            if (node_list.length == 0) {
                return;
            }

            minimum_x = node_list[0].x;
            maximum_x = node_list[0].x;
            minimum_y = node_list[0].y;
            maximum_y = node_list[0].y;
            foreach (var node in node_list) {
                minimum_x = Math.fmin (minimum_x, node.x);
                maximum_x = Math.fmax (maximum_x, node.x);
                minimum_y = Math.fmin (minimum_y, node.y);
                maximum_y = Math.fmax (maximum_y, node.y);
            }
        }

        private static double distance_to_segment (double x, double y, WallSegment wall)
        {
            double delta_x = wall.end.x - wall.start.x;
            double delta_y = wall.end.y - wall.start.y;
            double length_squared = delta_x * delta_x + delta_y * delta_y;
            if (length_squared <= 0.0) {
                return wall.start.distance_to_point (x, y);
            }
            double parameter = ((x - wall.start.x) * delta_x + (y - wall.start.y) * delta_y)
                / length_squared;
            parameter = parameter.clamp (0.0, 1.0);
            double projected_x = wall.start.x + delta_x * parameter;
            double projected_y = wall.start.y + delta_y * parameter;
            return Math.sqrt ((x - projected_x) * (x - projected_x)
                + (y - projected_y) * (y - projected_y));
        }

        private static double projection_parameter (WallSegment wall, double x, double y)
        {
            double delta_x = wall.end.x - wall.start.x;
            double delta_y = wall.end.y - wall.start.y;
            double length_squared = delta_x * delta_x + delta_y * delta_y;
            if (length_squared <= 0.0) {
                return 0.0;
            }
            return (((x - wall.start.x) * delta_x + (y - wall.start.y) * delta_y)
                / length_squared).clamp (0.0, 1.0);
        }

        private static bool segment_intersection (double first_start_x, double first_start_y,
            double first_end_x, double first_end_y,
            double second_start_x, double second_start_y,
            double second_end_x, double second_end_y,
            out double first_parameter, out double second_parameter)
        {
            first_parameter = 0.0;
            second_parameter = 0.0;

            double first_delta_x = first_end_x - first_start_x;
            double first_delta_y = first_end_y - first_start_y;
            double second_delta_x = second_end_x - second_start_x;
            double second_delta_y = second_end_y - second_start_y;

            double denominator = first_delta_x * second_delta_y - first_delta_y * second_delta_x;
            if (Math.fabs (denominator) <= 1e-12) {
                return false;
            }

            double offset_x = second_start_x - first_start_x;
            double offset_y = second_start_y - first_start_y;
            first_parameter = (offset_x * second_delta_y - offset_y * second_delta_x) / denominator;
            second_parameter = (offset_x * first_delta_y - offset_y * first_delta_x) / denominator;
            return true;
        }

        // Insertion sort by parameter: a wall rarely crosses more than a
        // handful of others, so this stays cheap and allocation free. The
        // coordinates and nodes travel with their parameter.
        private static void sort_crossings (ref double[] parameters,
            ref double[] xs, ref double[] ys, ref Node[] nodes)
        {
            for (int index = 1; index < parameters.length; index++) {
                double parameter = parameters[index];
                double x = xs[index];
                double y = ys[index];
                var node = nodes[index];
                int position = index - 1;
                while (position >= 0 && parameters[position] > parameter) {
                    parameters[position + 1] = parameters[position];
                    xs[position + 1] = xs[position];
                    ys[position + 1] = ys[position];
                    nodes[position + 1] = nodes[position];
                    position--;
                }
                parameters[position + 1] = parameter;
                xs[position + 1] = x;
                ys[position + 1] = y;
                nodes[position + 1] = node;
            }
        }
    }
}
