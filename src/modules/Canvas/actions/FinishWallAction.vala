namespace Planly.Canvas {

    public class FinishWallAction : Object
    {

        private Wall wall;

        public FinishWallAction(Wall wall)
        {
            this.wall = wall;
        }

        // Finishes an open wall when it has at least two vertices.
        public bool execute()
        {
            if (!wall.is_valid()) {
                return false;
            }
            wall.finish();
            return true;
        }
    }
}
