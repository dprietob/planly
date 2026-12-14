namespace Planly.Canvas {

    public class ResizeShapeAction : Object
    {

        private Wall wall;

        public ResizeShapeAction(Wall wall)
        {
            this.wall = wall;
        }

        public void execute(double scale_x, double scale_y, double origin_x, double origin_y)
        {
            wall.scale_vertices(scale_x, scale_y, origin_x, origin_y);
        }
    }
}
