namespace Planly.Canvas {

    public class MoveShapeAction : Object
    {

        private Shape shape;

        public MoveShapeAction(Shape shape)
        {
            this.shape = shape;
        }

        public void execute(double delta_x, double delta_y)
        {
            shape.translate(delta_x, delta_y);
        }
    }
}
