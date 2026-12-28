namespace Planly.Domain {

    // Value snapshot of one node of a plan. Nodes are referenced by their
    // stable id so snapshots survive the object recreation done on restore.
    public struct NodeState
    {
        public uint id;
        public double x;
        public double y;
    }

    // Value snapshot of one wall. Endpoints are node ids; thickness and
    // height belong to the wall itself.
    public struct WallState
    {
        public uint id;
        public uint start_id;
        public uint end_id;
        public double thickness;
        public double height;
    }

    // Value snapshot of one opening. The wall is referenced by its stable
    // id; kind is stored as an int so the struct stays plain data.
    public struct OpeningState
    {
        public uint id;
        public uint wall_id;
        public int kind;
        public double offset;
        public double width;
        public double height;
        public double sill;
        public string model_id;
    }

    // Value snapshot of one column.
    public struct ColumnState
    {
        public uint id;
        public double x;
        public double y;
        public double width;
        public double depth;
        public double height;
    }

    // Value snapshot of one furniture piece.
    public struct FurnitureState
    {
        public uint id;
        public int kind;
        public double x;
        public double y;
        public double width;
        public double depth;
        public double rotation_degrees;
        public double price;
        public string model_id;
    }

    // Immutable copy of the editable plan contents. The editor keeps one of
    // these per undo step: plans are small and copying plain values is far
    // simpler to get right than inverse operations for every edit.
    public class PlanState : Object
    {

        public NodeState[] nodes;
        public WallState[] walls;
        public OpeningState[] openings;
        public ColumnState[] columns;
        public FurnitureState[] furniture;
        public InstallationPointState[] installation_points = {};
        public InstallationRouteState[] installation_routes = {};

        public uint next_node_id = 1;
        public uint next_wall_id = 1;
        public uint next_opening_id = 1;
        public uint next_column_id = 1;
        public uint next_furniture_id = 1;
        public uint next_installation_point_id = 1;
        public uint next_installation_route_id = 1;

        public PlanState (NodeState[] nodes, WallState[] walls,
            OpeningState[] openings, ColumnState[] columns,
            FurnitureState[] furniture)
        {
            this.nodes = nodes;
            this.walls = walls;
            this.openings = openings;
            this.columns = columns;
            this.furniture = furniture;
            this.installation_points = {};
            this.installation_routes = {};
        }

        // Structural comparison, used by the tests and by the editor to drop
        // no-op undo entries.
        public bool equals (PlanState other)
        {
            if (nodes.length != other.nodes.length || walls.length != other.walls.length
                || openings.length != other.openings.length
                || columns.length != other.columns.length
                || furniture.length != other.furniture.length
                || installation_points.length != other.installation_points.length
                || installation_routes.length != other.installation_routes.length) {
                return false;
            }
            for (int index = 0; index < nodes.length; index++) {
                if (nodes[index].id != other.nodes[index].id
                    || !doubles_close (nodes[index].x, other.nodes[index].x)
                    || !doubles_close (nodes[index].y, other.nodes[index].y)) {
                    return false;
                }
            }
            for (int index = 0; index < walls.length; index++) {
                if (walls[index].id != other.walls[index].id
                    || walls[index].start_id != other.walls[index].start_id
                    || walls[index].end_id != other.walls[index].end_id
                    || !doubles_close (walls[index].thickness, other.walls[index].thickness)
                    || !doubles_close (walls[index].height, other.walls[index].height)) {
                    return false;
                }
            }
            for (int index = 0; index < openings.length; index++) {
                if (openings[index].id != other.openings[index].id
                    || openings[index].wall_id != other.openings[index].wall_id
                    || openings[index].kind != other.openings[index].kind
                    || !doubles_close (openings[index].offset, other.openings[index].offset)
                    || !doubles_close (openings[index].width, other.openings[index].width)
                    || !doubles_close (openings[index].height, other.openings[index].height)
                    || !doubles_close (openings[index].sill, other.openings[index].sill)
                    || openings[index].model_id != other.openings[index].model_id) {
                    return false;
                }
            }
            for (int index = 0; index < columns.length; index++) {
                if (columns[index].id != other.columns[index].id
                    || !doubles_close (columns[index].x, other.columns[index].x)
                    || !doubles_close (columns[index].y, other.columns[index].y)
                    || !doubles_close (columns[index].width, other.columns[index].width)
                    || !doubles_close (columns[index].depth, other.columns[index].depth)
                    || !doubles_close (columns[index].height, other.columns[index].height)) {
                    return false;
                }
            }
            for (int index = 0; index < furniture.length; index++) {
                if (furniture[index].id != other.furniture[index].id
                    || furniture[index].kind != other.furniture[index].kind
                    || !doubles_close (furniture[index].x, other.furniture[index].x)
                    || !doubles_close (furniture[index].y, other.furniture[index].y)
                    || !doubles_close (furniture[index].width, other.furniture[index].width)
                    || !doubles_close (furniture[index].depth, other.furniture[index].depth)
                    || !doubles_close (furniture[index].rotation_degrees,
                        other.furniture[index].rotation_degrees)
                    || !doubles_close (furniture[index].price,
                        other.furniture[index].price)
                    || furniture[index].model_id != other.furniture[index].model_id) {
                    return false;
                }
            }
            for (int index = 0; index < installation_points.length; index++) {
                var point = installation_points[index];
                var other_point = other.installation_points[index];
                if (point.id != other_point.id
                    || point.kind != other_point.kind
                    || point.mount != other_point.mount
                    || !doubles_close (point.x, other_point.x)
                    || !doubles_close (point.y, other_point.y)
                    || !doubles_close (point.height, other_point.height)
                    || !doubles_close (point.price, other_point.price)
                    || point.model_id != other_point.model_id) {
                    return false;
                }
            }
            for (int index = 0; index < installation_routes.length; index++) {
                var route = installation_routes[index];
                var other_route = other.installation_routes[index];
                if (route.id != other_route.id
                    || route.system != other_route.system
                    || !doubles_close (route.radius, other_route.radius)
                    || !doubles_close (route.price_per_meter,
                        other_route.price_per_meter)
                    || route.vertices.length != other_route.vertices.length) {
                    return false;
                }
                for (int vertex = 0; vertex < route.vertices.length; vertex++) {
                    var a = route.vertices[vertex];
                    var b = other_route.vertices[vertex];
                    if (!doubles_close (a.x, b.x)
                        || !doubles_close (a.y, b.y)
                        || !doubles_close (a.height, b.height)) {
                        return false;
                    }
                }
            }
            return true;
        }

        private static bool doubles_close (double first, double second)
        {
            return Math.fabs (first - second) <= 1e-9;
        }
    }
}
