namespace Planly.Domain {

    // A point of the floor plan where walls meet. Coordinates are always in
    // meters and shared: moving a node moves every wall attached to it, which
    // is what keeps rooms closed while the user edits the plan.
    public class Node : Object
    {

        // Identifier assigned by the graph. Zero while the node is detached.
        public uint id { get; internal set; default = 0; }

        public double x { get; private set; default = 0.0; }
        public double y { get; private set; default = 0.0; }

        public Node (double x, double y)
        {
            this.x = x;
            this.y = y;
        }

        public void move_to (double x, double y)
        {
            this.x = x;
            this.y = y;
        }

        public double distance_to (Node other)
        {
            return distance_to_point (other.x, other.y);
        }

        public double distance_to_point (double x, double y)
        {
            double delta_x = x - this.x;
            double delta_y = y - this.y;
            return Math.sqrt (delta_x * delta_x + delta_y * delta_y);
        }

        public bool is_near (double x, double y, double tolerance)
        {
            return distance_to_point (x, y) <= tolerance;
        }
    }
}
