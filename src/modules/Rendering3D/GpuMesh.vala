namespace Planly.Rendering3D {

    // A mesh uploaded to the GPU: one VAO with the interleaved vertex buffer
    // and the index buffer, both static. Moving an object means updating its
    // model matrix, never re-uploading the mesh.
    public class GpuMesh : Object
    {

        private uint vertex_array;
        private uint vertex_buffer;
        private uint index_buffer;
        private int index_count;

        // GL primitive: GL.TRIANGLES for solids and GL.LINES for the grid.
        public int primitive { get; set; default = GL.TRIANGLES; }

        public int triangle_count {
            get {
                return primitive == GL.TRIANGLES ? index_count / 3 : 0;
            }
        }

        public GpuMesh (Geometry.MeshData data)
        {
            float[] vertices = data.vertex_data_copy ();
            uint[] indices = data.index_data_copy ();
            index_count = (int) indices.length;

            GL.glGenVertexArrays (1, out vertex_array);
            GL.glBindVertexArray (vertex_array);

            GL.glGenBuffers (1, out vertex_buffer);
            GL.glBindBuffer (GL.ARRAY_BUFFER, vertex_buffer);
            GL.glBufferData (GL.ARRAY_BUFFER,
                (intptr) (vertices.length * sizeof (float)),
                (void*) vertices, GL.STATIC_DRAW);

            int stride = (int) (Geometry.MeshData.FLOATS_PER_VERTEX * sizeof (float));

            // position: 3 floats at offset 0
            GL.glEnableVertexAttribArray (0);
            GL.glVertexAttribPointer (0, 3, GL.FLOAT, GL.FALSE, stride, (void*) 0);
            // normal: 3 floats at offset 12
            GL.glEnableVertexAttribArray (1);
            GL.glVertexAttribPointer (1, 3, GL.FLOAT, GL.FALSE, stride, (void*) (3 * sizeof (float)));
            // uv: 2 floats at offset 24
            GL.glEnableVertexAttribArray (2);
            GL.glVertexAttribPointer (2, 2, GL.FLOAT, GL.FALSE, stride, (void*) (6 * sizeof (float)));

            GL.glGenBuffers (1, out index_buffer);
            GL.glBindBuffer (GL.ELEMENT_ARRAY_BUFFER, index_buffer);
            GL.glBufferData (GL.ELEMENT_ARRAY_BUFFER,
                (intptr) (indices.length * sizeof (uint)),
                (void*) indices, GL.STATIC_DRAW);

            GL.glBindVertexArray (0);
        }

        public void draw ()
        {
            if (index_count == 0) {
                return;
            }
            GL.glBindVertexArray (vertex_array);
            GL.glDrawElements (primitive, index_count, GL.UNSIGNED_INT, null);
            GL.glBindVertexArray (0);
        }

        // Deletes the GPU buffers. Requires the GL context to be current.
        public void release ()
        {
            if (vertex_array != 0) {
                GL.glDeleteVertexArrays (1, ref vertex_array);
                vertex_array = 0;
            }
            if (vertex_buffer != 0) {
                GL.glDeleteBuffers (1, ref vertex_buffer);
                vertex_buffer = 0;
            }
            if (index_buffer != 0) {
                GL.glDeleteBuffers (1, ref index_buffer);
                index_buffer = 0;
            }
            index_count = 0;
        }
    }
}
