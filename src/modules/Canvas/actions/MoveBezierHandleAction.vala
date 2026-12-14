namespace Planly.Canvas {

    public class MoveBezierHandleAction : Object
    {

        private Wall wall;

        public MoveBezierHandleAction(Wall wall)
        {
            this.wall = wall;
        }

        public void execute(int index, bool is_outgoing, double x, double y)
        {
            wall.move_bezier_cp(index, is_outgoing, x, y);
        }
    }
}
