namespace Planly.Rendering3D {

    // One uploaded drawable: a GPU mesh and the linear-space color applied
    // to it. Meshes are already in world coordinates.
    private class GpuPart : Object
    {
        public GpuMesh mesh;
        public Geometry.Vec3 color;
        public bool unlit;
        public ScenePartKind kind;
        public uint source_id;

        public GpuPart (GpuMesh mesh, Geometry.Vec3 color, bool unlit,
            ScenePartKind kind, uint source_id)
        {
            this.mesh = mesh;
            this.color = color;
            this.unlit = unlit;
            this.kind = kind;
            this.source_id = source_id;
        }
    }

    // Owns every GPU resource for the 3D viewport: programs, the uploaded
    // plan parts and the reference grid. It knows nothing about GTK; the
    // viewport only makes the context current, passes the current SceneModel
    // to render() and disposes everything on unrealize.
    public class SceneRenderer : Object
    {

        private const float GRID_HEIGHT = -0.045f;
        private const int MINIMUM_GRID_SPAN = 8;
        private const int MAXIMUM_GRID_SPAN = 300;

        private ShaderProgram? surface_shader = null;
        private ShaderProgram? line_shader = null;
        private GLib.GenericArray<GpuPart> gpu_parts =
            new GLib.GenericArray<GpuPart> ();
        private GpuMesh? grid_mesh = null;
        private SceneModel? active_scene = null;
        private bool has_selection = false;
        private ScenePartKind selected_kind = ScenePartKind.FLOOR;
        private uint selected_id = 0;

        public string backend_info { get; private set; default = ""; }
        public double last_frame_ms { get; private set; default = 0.0; }
        public int last_draw_calls { get; private set; default = 0; }
        public int last_triangle_count { get; private set; default = 0; }

        // Compiles the programs. Must be called with the GL context current;
        // returns false and fills error when the driver cannot use OpenGL 3.3
        // core.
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
            return true;
        }

        // Uploads the scene on first use or when the plan changes. Requires
        // the GL context to be current.
        private void update_scene (SceneModel? scene)
        {
            if (scene == active_scene) {
                return;
            }

            release_scene_resources ();
            active_scene = scene;

            if (scene != null) {
                foreach (var part in scene.parts ()) {
                    if (part.mesh.index_count == 0) {
                        continue;
                    }
                    var mesh = new GpuMesh (part.mesh);
                    gpu_parts.add (new GpuPart (mesh, part.color,
                        part.unlit, part.kind, part.source_id));
                }
            }

            int min_x = -5;
            int max_x = 5;
            int min_z = -5;
            int max_z = 5;
            Geometry.Vec3 minimum = Geometry.Vec3.zero ();
            Geometry.Vec3 maximum = Geometry.Vec3.zero ();
            if (scene != null && scene.bounds (out minimum, out maximum)) {
                min_x = (int) Math.floorf (minimum.x) - 2;
                max_x = (int) Math.ceilf (maximum.x) + 2;
                min_z = (int) Math.floorf (minimum.z) - 2;
                max_z = (int) Math.ceilf (maximum.z) + 2;
                expand_span (ref min_x, ref max_x, MINIMUM_GRID_SPAN,
                    MAXIMUM_GRID_SPAN);
                expand_span (ref min_z, ref max_z, MINIMUM_GRID_SPAN,
                    MAXIMUM_GRID_SPAN);
            }

            grid_mesh = new GpuMesh (build_grid (min_x, max_x, min_z, max_z));
            grid_mesh.primitive = GL.LINES;
        }

        private static void expand_span (ref int minimum, ref int maximum,
            int minimum_span, int maximum_span)
        {
            if (maximum - minimum < minimum_span) {
                int center = (minimum + maximum) / 2;
                int half = minimum_span / 2;
                minimum = center - half;
                maximum = minimum + minimum_span;
            }
            if (maximum - minimum > maximum_span) {
                int center = (minimum + maximum) / 2;
                int half = maximum_span / 2;
                minimum = center - half;
                maximum = minimum + maximum_span;
            }
        }

        // A one-meter reference grid under the plan, sized to the scene.
        private static Geometry.MeshData build_grid (int min_x, int max_x,
            int min_z, int max_z)
        {
            var mesh = new Geometry.MeshData ();
            for (int x = min_x; x <= max_x; x++) {
                add_line (mesh,
                    Geometry.Vec3 ((float) x, GRID_HEIGHT, (float) min_z),
                    Geometry.Vec3 ((float) x, GRID_HEIGHT, (float) max_z));
            }
            for (int z = min_z; z <= max_z; z++) {
                add_line (mesh,
                    Geometry.Vec3 ((float) min_x, GRID_HEIGHT, (float) z),
                    Geometry.Vec3 ((float) max_x, GRID_HEIGHT, (float) z));
            }
            return mesh;
        }

        private static void add_line (Geometry.MeshData mesh,
            Geometry.Vec3 from, Geometry.Vec3 to)
        {
            uint first = mesh.add_vertex (from, Geometry.Vec3.up (), 0.0f, 0.0f);
            uint second = mesh.add_vertex (to, Geometry.Vec3.up (), 0.0f, 0.0f);
            mesh.add_index (first);
            mesh.add_index (second);
        }

        public void set_selection (bool active, ScenePartKind kind,
            uint source_id)
        {
            has_selection = active;
            selected_kind = kind;
            selected_id = source_id;
        }

        public void render (int width, int height, OrbitCamera camera, bool dark,
            SceneModel? scene, SunPosition? sun = null)
        {
            if (surface_shader == null || line_shader == null
                || width <= 0 || height <= 0) {
                return;
            }

            update_scene (scene);
            var timer = new GLib.Timer ();
            timer.start ();
            draw_scene (width, height, camera, dark, sun, true);
            last_frame_ms = timer.elapsed () * 1000.0;
        }

        // Draws the uploaded scene into the currently bound framebuffer.
        private void draw_scene (int width, int height, OrbitCamera camera,
            bool dark, SunPosition? sun, bool include_grid)
        {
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

            var sun_position = sun ?? SolarLighting.compute (
                SolarLighting.NOON_HOUR, 0.0);
            float daylight = sun_position.daylight;
            float ambient_level = 0.35f + 0.65f * daylight;
            var ambient_color = dark
                ? Geometry.Vec3 (0.22f, 0.23f, 0.26f)
                : Geometry.Vec3 (0.36f, 0.37f, 0.40f);
            ambient_color = new Geometry.Vec3 (
                ambient_color.x * ambient_level,
                ambient_color.y * ambient_level,
                ambient_color.z * ambient_level);
            var light_color = new Geometry.Vec3 (
                sun_position.light_color.x * sun_position.intensity,
                sun_position.light_color.y * sun_position.intensity,
                sun_position.light_color.z * sun_position.intensity);

            surface_shader.use ();
            surface_shader.set_matrix4 ("u_view_projection", view_projection);
            surface_shader.set_matrix4 ("u_model", Geometry.Mat4.identity ());
            surface_shader.set_vec3 ("u_light_direction",
                sun_position.direction);
            surface_shader.set_vec3 ("u_light_color", light_color);
            surface_shader.set_vec3 ("u_ambient_color", ambient_color);
            surface_shader.set_int ("u_use_texture", 0);
            surface_shader.set_float ("u_alpha", 1.0f);

            for (uint index = 0; index < gpu_parts.length; index++) {
                var part = gpu_parts[index];
                bool selected = include_grid && has_selection
                    && part.kind == selected_kind
                    && part.source_id == selected_id;
                surface_shader.set_vec3 ("u_base_color", part.color);
                surface_shader.set_int ("u_unlit", part.unlit ? 1 : 0);
                surface_shader.set_float ("u_highlight", selected ? 1.0f : 0.0f);
                part.mesh.draw ();
                draw_calls++;
                triangles += part.mesh.triangle_count;
            }

            if (include_grid && grid_mesh != null) {
                line_shader.use ();
                line_shader.set_matrix4 ("u_view_projection", view_projection);
                GL.glEnable (GL.BLEND);
                GL.glBlendFunc (GL.SRC_ALPHA, GL.ONE_MINUS_SRC_ALPHA);
                line_shader.set_vec4 ("u_color",
                    dark ? 0.55f : 0.35f, dark ? 0.58f : 0.37f,
                    dark ? 0.62f : 0.40f, 0.45f);
                grid_mesh.draw ();
                draw_calls++;
                GL.glDisable (GL.BLEND);
            }

            last_draw_calls = draw_calls;
            last_triangle_count = triangles;
        }

        // Renders the scene offscreen at a supersampled resolution, reads
        // the RGBA pixels back and box-filters them to width x height. The
        // viewport keeps drawing its real-time reduced-quality frame; only
        // the photo/render action pays for the offscreen target.
        public bool render_photo (int width, int height, OrbitCamera camera,
            bool dark, SceneModel? scene, SunPosition? sun,
            out uint8[] rgb, out string error)
        {
            rgb = {};
            error = "";
            if (surface_shader == null || line_shader == null
                || width <= 0 || height <= 0) {
                error = _("The 3D view is not ready to render.");
                return false;
            }
            update_scene (scene);

            int factor = PhotoExporter.SUPERSAMPLE;
            int source_width = width * factor;
            int source_height = height * factor;

            uint framebuffer = 0;
            uint texture = 0;
            uint depth_buffer = 0;
            GL.glGenFramebuffers (1, out framebuffer);
            GL.glBindFramebuffer (GL.FRAMEBUFFER, framebuffer);

            GL.glGenTextures (1, out texture);
            GL.glBindTexture (GL.TEXTURE_2D, texture);
            GL.glTexImage2D (GL.TEXTURE_2D, 0, GL.RGBA8, source_width,
                source_height, 0, GL.RGBA, GL.UNSIGNED_BYTE, null);
            GL.glTexParameteri (GL.TEXTURE_2D, GL.TEXTURE_MIN_FILTER,
                GL.LINEAR);
            GL.glTexParameteri (GL.TEXTURE_2D, GL.TEXTURE_MAG_FILTER,
                GL.LINEAR);
            GL.glFramebufferTexture2D (GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0,
                GL.TEXTURE_2D, texture, 0);

            GL.glGenRenderbuffers (1, out depth_buffer);
            GL.glBindRenderbuffer (GL.RENDERBUFFER, depth_buffer);
            GL.glRenderbufferStorage (GL.RENDERBUFFER, GL.DEPTH_COMPONENT24,
                source_width, source_height);
            GL.glFramebufferRenderbuffer (GL.FRAMEBUFFER, GL.DEPTH_ATTACHMENT,
                GL.RENDERBUFFER, depth_buffer);

            if (GL.glCheckFramebufferStatus (GL.FRAMEBUFFER)
                != GL.FRAMEBUFFER_COMPLETE) {
                error = _("The GPU could not create an offscreen render target.");
                GL.glBindFramebuffer (GL.FRAMEBUFFER, 0);
                GL.glDeleteRenderbuffers (1, ref depth_buffer);
                GL.glDeleteTextures (1, ref texture);
                GL.glDeleteFramebuffers (1, ref framebuffer);
                return false;
            }

            var photo_camera = new OrbitCamera ();
            photo_camera.target = camera.target;
            photo_camera.yaw_radians = camera.yaw_radians;
            photo_camera.pitch_radians = camera.pitch_radians;
            photo_camera.distance_to_target = camera.distance_to_target;
            photo_camera.vertical_field_of_view_radians =
                camera.vertical_field_of_view_radians;
            photo_camera.aspect_ratio = (float) width / (float) height;

            draw_scene (source_width, source_height, photo_camera, dark, sun,
                false);

            var rgba = new uint8[source_width * source_height * 4];
            GL.glPixelStorei (GL.PACK_ALIGNMENT, 1);
            GL.glReadPixels (0, 0, source_width, source_height, GL.RGBA,
                GL.UNSIGNED_BYTE, (void*) rgba);

            GL.glBindFramebuffer (GL.FRAMEBUFFER, 0);
            GL.glBindRenderbuffer (GL.RENDERBUFFER, 0);
            GL.glBindTexture (GL.TEXTURE_2D, 0);
            GL.glDeleteRenderbuffers (1, ref depth_buffer);
            GL.glDeleteTextures (1, ref texture);
            GL.glDeleteFramebuffers (1, ref framebuffer);

            rgb = PhotoExporter.downsample_rgb (rgba, source_width,
                source_height, width, height);
            if (rgb.length != width * height * 3) {
                error = _("The GPU returned no image for the render.");
                return false;
            }
            return true;
        }

        private void release_scene_resources ()
        {
            for (uint index = 0; index < gpu_parts.length; index++) {
                gpu_parts[index].mesh.release ();
            }
            gpu_parts = new GLib.GenericArray<GpuPart> ();
            if (grid_mesh != null) {
                grid_mesh.release ();
                grid_mesh = null;
            }
        }

        // Releases every GPU object. Requires the GL context to be current.
        public void release ()
        {
            release_scene_resources ();
            active_scene = null;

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
