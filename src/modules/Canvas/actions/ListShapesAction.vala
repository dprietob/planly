namespace Planly.Canvas {

    public class ListShapesAction : Object
    {

        private CanvasController controller;

        public ListShapesAction(CanvasController controller)
        {
            this.controller = controller;
        }

        // Every shape on the canvas, in insertion order.
        public Shape[] execute()
        {
            Shape[] result = {};
            for (uint i = 0; i < controller.shapes.get_n_items(); i++) {
                result += (Shape) controller.shapes.get_item(i);
            }
            return result;
        }
    }
}
