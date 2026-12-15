namespace Planly.Geometry {

    // A triangle mesh ready to be uploaded to the GPU. Vertices are stored
    // interleaved exactly as the shader reads them, so no repacking happens
    // between generating geometry and drawing it:
    //
    //   float offset 0,1,2 -> position (x, y, z) in meters
    //   float offset 3,4,5 -> normal (nx, ny, nz), unit length
    //   float offset 6,7   -> texture coordinates (u, v)
    //
    // The class is mutable while a builder fills it and read-only once it
    // reaches the renderer. The raw arrays stay private: callers read
    // vertices through the accessors and take a copy only when uploading.
    public class MeshData : Object
    {

        public const int FLOATS_PER_VERTEX = 8;

        private float[] vertex_data;
        private uint[] index_data;

        public MeshData ()
        {
            vertex_data = new float[0];
            index_data = new uint[0];
        }

        public int vertex_count {
            get {
                return vertex_data.length / FLOATS_PER_VERTEX;
            }
        }

        public int triangle_count {
            get {
                return index_data.length / 3;
            }
        }

        public int index_count {
            get {
                return index_data.length;
            }
        }

        // Appends a vertex and returns its index.
        public uint add_vertex (Vec3 position, Vec3 normal, float u, float v)
        {
            uint index = (uint) vertex_count;
            vertex_data += position.x;
            vertex_data += position.y;
            vertex_data += position.z;
            vertex_data += normal.x;
            vertex_data += normal.y;
            vertex_data += normal.z;
            vertex_data += u;
            vertex_data += v;
            return index;
        }

        public void add_index (uint index)
        {
            index_data += index;
        }

        public void add_triangle (uint first, uint second, uint third)
        {
            index_data += first;
            index_data += second;
            index_data += third;
        }

        // Appends a quad as two counter-clockwise triangles.
        public void add_quad (uint first, uint second, uint third, uint fourth)
        {
            add_triangle (first, second, third);
            add_triangle (first, third, fourth);
        }

        // Appends another mesh at the same coordinates, sharing no vertex
        // data. Used to compose furniture and openings into one buffer.
        public void append (MeshData other)
        {
            uint offset = (uint) vertex_count;
            float[] other_vertices = other.vertex_data_copy ();
            foreach (var value in other_vertices) {
                vertex_data += value;
            }
            uint[] other_indices = other.index_data_copy ();
            foreach (var index in other_indices) {
                index_data += index + offset;
            }
        }

        public Vec3 position_at (int vertex)
        {
            int offset = vertex * FLOATS_PER_VERTEX;
            return Vec3 (vertex_data[offset], vertex_data[offset + 1], vertex_data[offset + 2]);
        }

        public Vec3 normal_at (int vertex)
        {
            int offset = vertex * FLOATS_PER_VERTEX;
            return Vec3 (vertex_data[offset + 3], vertex_data[offset + 4], vertex_data[offset + 5]);
        }

        public Vec2 texture_coordinate_at (int vertex)
        {
            int offset = vertex * FLOATS_PER_VERTEX;
            return Vec2 (vertex_data[offset + 6], vertex_data[offset + 7]);
        }

        public void set_normal (int vertex, Vec3 normal)
        {
            int offset = vertex * FLOATS_PER_VERTEX;
            vertex_data[offset + 3] = normal.x;
            vertex_data[offset + 4] = normal.y;
            vertex_data[offset + 5] = normal.z;
        }

        public uint index_at (int position)
        {
            return index_data[position];
        }

        // Copies for the GPU upload. Copying once per mesh creation is cheap
        // and keeps the builder's internal arrays out of the renderer.
        public float[] vertex_data_copy ()
        {
            return vertex_data.copy ();
        }

        public uint[] index_data_copy ()
        {
            return index_data.copy ();
        }

        // Axis-aligned bounds of the positions, as (min, max) corners.
        public void bounds (out Vec3 minimum, out Vec3 maximum)
        {
            if (vertex_count == 0) {
                minimum = Vec3.zero ();
                maximum = Vec3.zero ();
                return;
            }

            float min_x = float.MAX, min_y = float.MAX, min_z = float.MAX;
            float max_x = -float.MAX, max_y = -float.MAX, max_z = -float.MAX;
            for (int vertex = 0; vertex < vertex_count; vertex++) {
                var position = position_at (vertex);
                min_x = Math.fminf (min_x, position.x);
                min_y = Math.fminf (min_y, position.y);
                min_z = Math.fminf (min_z, position.z);
                max_x = Math.fmaxf (max_x, position.x);
                max_y = Math.fmaxf (max_y, position.y);
                max_z = Math.fmaxf (max_z, position.z);
            }
            minimum = Vec3 (min_x, min_y, min_z);
            maximum = Vec3 (max_x, max_y, max_z);
        }
    }
}
