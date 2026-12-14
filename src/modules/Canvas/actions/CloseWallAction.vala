namespace Planly.Canvas {

    public class CloseWallAction : Object
    {

        private Wall wall;

        public CloseWallAction(Wall wall)
        {
            this.wall = wall;
        }

        // Closes the wall when it has enough vertices.
        // Returns the validation error message, or null on success.
        public string? execute()
        {
            var error = new WallStoreValidator(
                Wall.MIN_SEGMENT_LENGTH, wall.vertex_count).validate_close();
            if (error != null) {
                return error;
            }
            wall.close();
            return null;
        }
    }
}
