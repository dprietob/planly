namespace Planly.Rendering3D {

    // One drawable solid: a GPU mesh, its linear-space color and the model
    // matrix that places it in the world.
    private class SolidPart : Object
    {
        public GpuMesh mesh;
        public Geometry.Vec3 color;
        public Geometry.Mat4 model;

        public SolidPart (GpuMesh mesh, Geometry.Vec3 color, Geometry.Mat4 model)
        {
            this.mesh = mesh;
            this.color = color;
            this.model = model;
        }
    }

    // Owns every GPU resource for the 3D viewport: programs, meshes and the
    // demo scene used while the project model is still being built. It knows
    // nothing about GTK; the viewport only makes the context current, calls
    // render() and disposes it on unrealize.
    //
    // The scene here is deliberately a fixed demo (floor, grid, a few solids
    // and an imported OBJ). M6 replaces it with geometry derived from the
    // wall graph, keeping this class as the single owner of GL state.
    public class SceneRenderer : Object
    {

        private ShaderProgram? surface_shader = null;
        private ShaderProgram? line_shader = null;
        private GLib.GenericArray<SolidPart> solids;
        private GpuMesh? floor_mesh = null;
        private GpuMesh? grid_mesh = null;

        public string backend_info { get; private set; default = ""; }
        public double last_frame_ms { get; private set; default = 0.0; }
        public int last_draw_calls { get; private set; default = 0; }
        public int last_triangle_count { get; private set; default = 0; }

        public SceneRenderer ()
        {
            solids = new GLib.GenericArray<SolidPart> ();
        }

        // Compiles the programs and uploads the demo geometry. Must be called
        // with the GL context current; returns false and fills error when the
        // driver cannot use OpenGL 3.3 core.
        public bool initialize (out string? error)
        {
            error = null;

            surface_shader = ShaderProgram.compile (
                Shaders.SURFACE_VERTEX, Shaders.SURFACE_FRAGMENT, out error);
            if (surface_shader == null) {
                return false;
            }

            line_shader = ShaderProgram.compile (
                Shaders.LINE_VERTEX, Shaders.LINE_FRAGMENT, out error);
            if (line_shader == null) {
                return false;
            }

            backend_info = "%s / %s".printf (
                GL.glGetString (GL.VERSION) ?? "unknown GL",
                GL.glGetString (GL.RENDERER) ?? "unknown renderer");

            build_demo_scene (out error);
            if (error != null) {
                return false;
            }

            return true;
        }

        private void build_demo_scene (out string? error)
        {
            error = null;

            var floor = Geometry.BoxBuilder.create_box (
                Geometry.Vec3 (-12.0f, -0.04f, -10.0f),
                Geometry.Vec3 (12.0f, 0.0f, 10.0f));
            floor_mesh = new GpuMesh (floor);
            solids.add (new SolidPart (floor_mesh, linear_color (0.86f, 0.85f, 0.82f),
                Geometry.Mat4.identity ()));

            grid_mesh = new GpuMesh (build_grid ());
            grid_mesh.primitive = GL.LINES;

            add_box (Geometry.Vec3 (-1.8f, 0.0f, -1.2f), Geometry.Vec3 (-1.2f, 0.6f, -0.6f),
                linear_color (0.72f, 0.36f, 0.24f));
            add_box (Geometry.Vec3 (0.2f, 0.0f, -2.2f), Geometry.Vec3 (2.2f, 0.45f, -1.4f),
                linear_color (0.30f, 0.45f, 0.60f));
            add_box (Geometry.Vec3 (0.2f, 0.45f, -2.2f), Geometry.Vec3 (2.2f, 0.85f, -2.05f),
                linear_color (0.26f, 0.39f, 0.52f));

            add_demo_model (out error);
        }

        private void add_box (Geometry.Vec3 minimum, Geometry.Vec3 maximum, Geometry.Vec3 color)
        {
            var mesh = new GpuMesh (Geometry.BoxBuilder.create_box (minimum, maximum));
            solids.add (new SolidPart (mesh, color, Geometry.Mat4.identity ()));
        }

        // Loads the bundled stool, which exercises the OBJ path end to end:
        // resource -> parser -> mesh -> GPU.
        private void add_demo_model (out string? error)
        {
            error = null;

            GLib.Bytes? bytes = null;
            try {
                bytes = GLib.resources_lookup_data (
                    "/io/github/dprietob/planly/models/stool.obj", GLib.ResourceLookupFlags.NONE);
            } catch (GLib.Error resource_error) {
                error = resource_error.message;
                return;
            }

            string text = (string) bytes.get_data ();
            var model = AssetImport.ObjModel.parse (text, null, out error);
            if (model == null) {
                return;
            }

            var placement = Geometry.Mat4.translation (Geometry.Vec3 (2.4f, 0.0f, 0.6f))
                .multiply (Geometry.Mat4.rotation_y (0.6f))
                .multiply (Geometry.Mat4.scaling (Geometry.Vec3 (1.0f, 1.0f, 1.0f)));

            for (uint i = 0; i < model.parts.length; i++) {
                var part = model.parts[i];
                var mesh = new GpuMesh (part.mesh);
                solids.add (new SolidPart (mesh,
                    linear_color (part.diffuse_color.x, part.diffuse_color.y, part.diffuse_color.z),
                    placement));
            }
        }

        // A one-meter grid over the floor, with a lit line every five meters
        // drawn as part of the same buffer.
        private Geometry.MeshData build_grid ()
        {
            var mesh = new Geometry.MeshData ();

            const float minimum_x = -12.0f;
            const float maximum_x = 12.0f;
            const float minimum_z = -10.0f;
            const float maximum_z = 10.0f;
            const float height = 0.003f;

            for (float x = minimum_x; x <= maximum_x + 0.001f; x += 1.0f) {
                add_line (mesh, Geometry.Vec3 (x, height, minimum_z), Geometry.Vec3 (x, height, maximum_z));
            }
            for (float z = minimum_z; z <= maximum_z + 0.001f; z += 1.0f) {
                add_line (mesh, Geometry.Vec3 (minimum_x, height, z), Geometry.Vec3 (maximum_x, height, z));
            }
            return mesh;
        }

        private static void add_line (Geometry.MeshData mesh, Geometry.Vec3 from, Geometry.Vec3 to)
        {
            uint first = mesh.add_vertex (from, Geometry.Vec3.up (), 0.0f, 0.0f);
            uint second = mesh.add_vertex (to, Geometry.Vec3.up (), 0.0f, 0.0f);
            mesh.add_index (first);
            mesh.add_index (second);
        }

        // sRGB to linear, so lighting math happens in the space it expects
        // and the shader's final gamma conversion restores the color.
        private static Geometry.Vec3 linear_color (float red, float green, float blue)
        {
            return Geometry.Vec3 (Math.powf (red, 2.2f), Math.powf (green, 2.2f), Math.powf (blue, 2.2f));
        }

        public void render (int width, int height, OrbitCamera camera, bool dark)
        {
            if (surface_shader == null || line_shader == null || width <= 0 || height <= 0) {
                return;
            }

            var timer = new GLib.Timer ();
            timer.start ();

            int draw_calls = 0;
            int triangles = 0;

            GL.glViewport (0, 0, width, height);
            if (dark) {
                GL.glClearColor (0.07f, 0.08f, 0.09f, 1.0f);
            } else {
                GL.glClearColor (0.90f, 0.92f, 0.95f, 1.0f);
            }
            GL.glClear (GL.COLOR_BUFFER_BIT | GL.DEPTH_BUFFER_BIT);

            GL.glEnable (GL.DEPTH_TEST);
            GL.glDepthFunc (GL.LESS);
            GL.glEnable (GL.CULL_FACE);
            GL.glCullFace (GL.BACK);
            GL.glFrontFace (GL.CCW);
            GL.glDisable (GL.BLEND);

            var view_projection = camera.view_projection_matrix ();

            surface_shader.use ();
            surface_shader.set_matrix4 ("u_view_projection", view_projection);
            surface_shader.set_vec3 ("u_light_direction",
                Geometry.Vec3 (0.35f, 0.80f, 0.45f).normalized ());
            surface_shader.set_vec3 ("u_light_color", Geometry.Vec3 (1.0f, 0.98f, 0.94f));
            surface_shader.set_vec3 ("u_ambient_color",
                dark ? Geometry.Vec3 (0.22f, 0.23f, 0.25f) : Geometry.Vec3 (0.36f, 0.37f, 0.39f));
            surface_shader.set_int ("u_use_texture", 0);
            surface_shader.set_float ("u_alpha", 1.0f);

            for (uint i = 0; i < solids.length; i++) {
                var solid = solids[i];
                surface_shader.set_matrix4 ("u_model", solid.model);
                surface_shader.set_vec3 ("u_base_color", solid.color);
                solid.mesh.draw ();
                draw_calls++;
                triangles += solid.mesh.triangle_count;
            }

            if (grid_mesh != null) {
                line_shader.use ();
                line_shader.set_matrix4 ("u_view_projection", view_projection);
                GL.glEnable (GL.BLEND);
                GL.glBlendFunc (GL.SRC_ALPHA, GL.ONE_MINUS_SRC_ALPHA);
                line_shader.set_vec4 ("u_color", dark ? 0.55f : 0.35f, dark ? 0.58f : 0.37f,
                    dark ? 0.62f : 0.40f, 0.45f);
                grid_mesh.draw ();
                draw_calls++;
                GL.glDisable (GL.BLEND);
            }

            last_draw_calls = draw_calls;
            last_triangle_count = triangles;
            last_frame_ms = timer.elapsed () * 1000.0;
        }

        // Releases every GPU object. Requires the GL context to be current.
        public void release ()
        {
            for (uint i = 0; i < solids.length; i++) {
                solids[i].mesh.release ();
            }
            solids = new GLib.GenericArray<SolidPart> ();
            floor_mesh = null;
            if (grid_mesh != null) {
                grid_mesh.release ();
                grid_mesh = null;
            }

            if (surface_shader != null) {
                surface_shader.release ();
                surface_shader = null;
            }
            if (line_shader != null) {
                line_shader.release ();
                line_shader = null;
            }
        }
    }
}
