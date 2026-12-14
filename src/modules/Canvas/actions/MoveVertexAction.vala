namespace Planly.Canvas {

    public class MoveVertexAction : Object
    {

        private Wall wall;

        public MoveVertexAction(Wall wall)
        {
            this.wall = wall;
        }

        public void execute(int index, double x, double y)
        {
            wall.move_vertex(index, x, y);
        }
    }
}
