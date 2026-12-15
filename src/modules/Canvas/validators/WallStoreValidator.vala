namespace Planly.Canvas {

    // Validates the data used to extend or close a wall: segment lengths
    // and the minimum vertex count of a closed wall. Returns the first
    // localized error message, or null when the data is valid.
    public class WallStoreValidator : Object
    {

        public const int MINIMUM_CLOSED_VERTICES = 3;

        private double segment_length;
        private int vertex_count;

        public WallStoreValidator(double segment_length, int vertex_count)
        {
            this.segment_length = segment_length;
            this.vertex_count = vertex_count;
        }

        public HashTable<string, string> messages()
        {
            var messages = new HashTable<string, string>(str_hash, str_equal);
            messages.set("segment.min_length",
                _("The wall segment is too short."));
            messages.set("wall.min_vertices",
                _("A closed wall needs at least three vertices."));
            return messages;
        }

        // Returns the segment error message, or null when it is long enough.
        public string? validate_segment()
        {
            if (segment_length < Wall.MIN_SEGMENT_LENGTH) {
                return messages().get("segment.min_length");
            }
            return null;
        }

        // Returns the closing error message, or null when the wall can be closed.
        public string? validate_close()
        {
            if (vertex_count < MINIMUM_CLOSED_VERTICES) {
                return messages().get("wall.min_vertices");
            }
            return null;
        }

        // Returns the first validation error message, or null when valid.
        public string? validate()
        {
            var error = validate_segment();
            if (error != null) {
                return error;
            }
            return validate_close();
        }
    }
}
