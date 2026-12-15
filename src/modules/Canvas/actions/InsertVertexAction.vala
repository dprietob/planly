namespace Planly.Canvas {

    public class InsertVertexAction : Object
    {

        private Wall wall;

        public InsertVertexAction(Wall wall)
        {
            this.wall = wall;
        }

        // Inserts a vertex on segment seg_index. Returns its new index.
        public int execute(int seg_index, double x, double y)
        {
            return wall.insert_vertex(seg_index, x, y);
        }
    }
}
