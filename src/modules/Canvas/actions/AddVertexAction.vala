namespace Planly.Canvas {

    public class AddVertexAction : Object
    {

        private Wall wall;

        public AddVertexAction(Wall wall)
        {
            this.wall = wall;
        }

        // Adds a vertex at (x, y) when the new segment is long enough.
        // Returns the validation error message, or null on success.
        public string? execute(double x, double y)
        {
            int last_index = wall.vertex_count - 1;
            double last_x = wall.get_vertex_x(last_index);
            double last_y = wall.get_vertex_y(last_index);
            double segment_length = Math.sqrt(
                (x - last_x) * (x - last_x) + (y - last_y) * (y - last_y));
            var error = new WallStoreValidator(
                segment_length, wall.vertex_count).validate_segment();
            if (error != null) {
                return error;
            }
            wall.add_vertex(x, y);
            return null;
        }
    }
}
