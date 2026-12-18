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

    // Immutable copy of the wall graph. The editor keeps one of these per
    // undo step: plans are small and copying plain values is far simpler to
    // get right than inverse operations for every edit.
    public class PlanState : Object
    {

        public NodeState[] nodes;
        public WallState[] walls;

        public uint next_node_id = 1;
        public uint next_wall_id = 1;

        public PlanState (NodeState[] nodes, WallState[] walls)
        {
            this.nodes = nodes;
            this.walls = walls;
        }

        // Structural comparison, used by the tests and by the editor to drop
        // no-op undo entries.
        public bool equals (PlanState other)
        {
            if (nodes.length != other.nodes.length || walls.length != other.walls.length) {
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
            return true;
        }

        private static bool doubles_close (double first, double second)
        {
            return Math.fabs (first - second) <= 1e-9;
        }
    }
}
