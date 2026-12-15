namespace Planly.Geometry {

    // Builders for the simplest solid the renderer needs: an axis-aligned
    // box. Walls, columns, openings and simple 2D furniture are all boxes
    // (or unions of boxes) once they reach 3D, so this is the primitive the
    // wall extruder composes.
    public class BoxBuilder
    {

        // Box spanning the two opposite corners. Every face gets its own
        // vertices so normals are flat and texture coordinates start at zero
        // on each face, with one unit per meter.
        public static MeshData create_box (Vec3 minimum, Vec3 maximum)
        {
            var mesh = new MeshData ();

            float x0 = Math.fminf (minimum.x, maximum.x);
            float y0 = Math.fminf (minimum.y, maximum.y);
            float z0 = Math.fminf (minimum.z, maximum.z);
            float x1 = Math.fmaxf (minimum.x, maximum.x);
            float y1 = Math.fmaxf (minimum.y, maximum.y);
            float z1 = Math.fmaxf (minimum.z, maximum.z);

            float dx = x1 - x0;
            float dy = y1 - y0;
            float dz = z1 - z0;

            // Each face is (origin, tangent_u, tangent_v, outward normal) with
            // u x v = normal, so the two triangles wind counter-clockwise when
            // looking at the face from outside.
            add_face (mesh, Vec3 (x0, y1, z0), Vec3 (0.0f, 0.0f, dz), Vec3 (dx, 0.0f, 0.0f),
                Vec3 (0.0f, 1.0f, 0.0f));
            add_face (mesh, Vec3 (x0, y0, z0), Vec3 (dx, 0.0f, 0.0f), Vec3 (0.0f, 0.0f, dz),
                Vec3 (0.0f, -1.0f, 0.0f));
            add_face (mesh, Vec3 (x1, y0, z0), Vec3 (0.0f, dy, 0.0f), Vec3 (0.0f, 0.0f, dz),
                Vec3 (1.0f, 0.0f, 0.0f));
            add_face (mesh, Vec3 (x0, y0, z0), Vec3 (0.0f, 0.0f, dz), Vec3 (0.0f, dy, 0.0f),
                Vec3 (-1.0f, 0.0f, 0.0f));
            add_face (mesh, Vec3 (x0, y0, z1), Vec3 (dx, 0.0f, 0.0f), Vec3 (0.0f, dy, 0.0f),
                Vec3 (0.0f, 0.0f, 1.0f));
            add_face (mesh, Vec3 (x0, y0, z0), Vec3 (0.0f, dy, 0.0f), Vec3 (dx, 0.0f, 0.0f),
                Vec3 (0.0f, 0.0f, -1.0f));

            return mesh;
        }

        // Adds one planar quad spanned by u and v from origin.
        public static void add_face (MeshData mesh, Vec3 origin, Vec3 u, Vec3 v, Vec3 normal)
        {
            float u_length = u.length ();
            float v_length = v.length ();
            Vec3 second = origin.add (u);
            Vec3 fourth = origin.add (v);
            Vec3 third = origin.add (u).add (v);

            uint first_index = mesh.add_vertex (origin, normal, 0.0f, 0.0f);
            uint second_index = mesh.add_vertex (second, normal, u_length, 0.0f);
            uint third_index = mesh.add_vertex (third, normal, u_length, v_length);
            uint fourth_index = mesh.add_vertex (fourth, normal, 0.0f, v_length);
            mesh.add_quad (first_index, second_index, third_index, fourth_index);
        }
    }
}
