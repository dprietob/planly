namespace Planly.Canvas {

    public class DeleteShapeAction : Object
    {

        private CanvasController controller;

        public DeleteShapeAction(CanvasController controller)
        {
            this.controller = controller;
        }

        public void execute(Shape shape)
        {
            uint position;
            if (controller.shapes.find(shape, out position)) {
                controller.shapes.remove(position);
            }
        }
    }
}
