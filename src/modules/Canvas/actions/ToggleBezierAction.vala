namespace Planly.Canvas {

    public class ToggleBezierAction : Object
    {

        private Wall wall;

        public ToggleBezierAction(Wall wall)
        {
            this.wall = wall;
        }

        public void execute(int index)
        {
            wall.toggle_bezier(index);
        }
    }
}
