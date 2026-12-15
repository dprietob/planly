namespace Planly.Canvas {

    public class RemoveLastVertexAction : Object
    {

        private Wall wall;

        public RemoveLastVertexAction(Wall wall)
        {
            this.wall = wall;
        }

        public void execute()
        {
            wall.remove_last_vertex();
        }
    }
}
