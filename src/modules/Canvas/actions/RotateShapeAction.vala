namespace Planly.Canvas {

    public class RotateShapeAction : Object
    {

        private Wall wall;

        public RotateShapeAction(Wall wall)
        {
            this.wall = wall;
        }

        public void execute(double angle, double center_x, double center_y)
        {
            wall.rotate_vertices(angle, center_x, center_y);
        }
    }
}
