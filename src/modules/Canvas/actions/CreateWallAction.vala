namespace Planly.Canvas {

    public class CreateWallAction : Object
    {

        private CanvasController controller;

        public CreateWallAction(CanvasController controller)
        {
            this.controller = controller;
        }

        // Adds the wall to the canvas when it is valid. Returns success.
        public bool execute(Wall wall)
        {
            if (!wall.is_valid()) {
                return false;
            }
            controller.append_shape(wall);
            return true;
        }
    }
}
