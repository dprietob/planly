namespace Planly.Canvas {

    public class DeleteVertexAction : Object
    {

        private Wall wall;

        public DeleteVertexAction(Wall wall)
        {
            this.wall = wall;
        }

        public bool execute(int index)
        {
            return wall.delete_vertex(index);
        }
    }
}
