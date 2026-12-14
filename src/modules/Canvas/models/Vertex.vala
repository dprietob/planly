namespace Planly.Canvas {

    // A single point of a wall, with its optional cubic Bézier handles.
    // Replaces the former parallel arrays of Wall: every per-vertex datum
    // now travels together inside this object.
    public class Vertex : Object
    {

        public double x { get; set; default = 0.0; }
        public double y { get; set; default = 0.0; }

        public bool bezier_incoming_active { get; set; default = false; }
        public bool bezier_outgoing_active { get; set; default = false; }

        public double control_outgoing_x { get; set; default = 0.0; }
        public double control_outgoing_y { get; set; default = 0.0; }
        public double control_incoming_x { get; set; default = 0.0; }
        public double control_incoming_y { get; set; default = 0.0; }

        public Vertex (double x, double y)
        {
            this.x = x;
            this.y = y;
        }

        // Returns an independent copy with the same values.
        public Vertex clone()
        {
            var copy = new Vertex(x, y);
            copy.bezier_incoming_active = bezier_incoming_active;
            copy.bezier_outgoing_active = bezier_outgoing_active;
            copy.control_outgoing_x = control_outgoing_x;
            copy.control_outgoing_y = control_outgoing_y;
            copy.control_incoming_x = control_incoming_x;
            copy.control_incoming_y = control_incoming_y;
            return copy;
        }

        // Copies every value from another vertex into this one.
        public void copy_from(Vertex other)
        {
            x = other.x;
            y = other.y;
            bezier_incoming_active = other.bezier_incoming_active;
            bezier_outgoing_active = other.bezier_outgoing_active;
            control_outgoing_x = other.control_outgoing_x;
            control_outgoing_y = other.control_outgoing_y;
            control_incoming_x = other.control_incoming_x;
            control_incoming_y = other.control_incoming_y;
        }
    }
}
