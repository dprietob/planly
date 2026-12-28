namespace Planly.Rendering3D {

    // GLSL 330 core sources. They are plain strings instead of resource
    // files so the renderer has no I/O at startup and the whole pipeline
    // stays testable as source text.
    //
    // Lighting is one directional sun plus ambient, with two-sided normals
    // (walls are seen from inside rooms) and linear-space colors: the CPU
    // converts sRGB material colors to linear, and the fragment shader
    // converts the lit result back to sRGB for display.
    public class Shaders
    {

        public const string SURFACE_VERTEX = """
            #version 330 core

            layout (location = 0) in vec3 a_position;
            layout (location = 1) in vec3 a_normal;
            layout (location = 2) in vec2 a_uv;

            uniform mat4 u_model;
            uniform mat4 u_view_projection;

            out vec3 v_world_position;
            out vec3 v_normal;
            out vec2 v_uv;

            void main ()
            {
                vec4 world = u_model * vec4 (a_position, 1.0);
                v_world_position = world.xyz;
                v_normal = mat3 (u_model) * a_normal;
                v_uv = a_uv;
                gl_Position = u_view_projection * world;
            }
            """;

        public const string SURFACE_FRAGMENT = """
            #version 330 core

            in vec3 v_world_position;
            in vec3 v_normal;
            in vec2 v_uv;

            uniform vec3 u_base_color;
            uniform vec3 u_light_direction;
            uniform vec3 u_light_color;
            uniform vec3 u_ambient_color;
            uniform float u_alpha;
            uniform float u_highlight;
            uniform int u_use_texture;
            uniform int u_unlit;
            uniform sampler2D u_texture;

            out vec4 fragment_color;

            void main ()
            {
                vec3 normal = normalize (v_normal);
                if (!gl_FrontFacing) {
                    normal = -normal;
                }

                float incidence = max (dot (normal, normalize (u_light_direction)), 0.0);
                vec3 albedo = u_base_color;
                if (u_use_texture == 1) {
                    albedo *= texture (u_texture, v_uv).rgb;
                }
                if (u_highlight > 0.0) {
                    albedo = mix (albedo, vec3 (0.10, 0.42, 0.95),
                        0.45 * u_highlight);
                }
                if (u_unlit == 1) {
                    fragment_color = vec4 (pow (albedo, vec3 (1.0 / 2.2)), u_alpha);
                    return;
                }

                vec3 lit = albedo * (u_ambient_color + u_light_color * incidence);
                lit += vec3 (0.02, 0.10, 0.24) * u_highlight;
                fragment_color = vec4 (pow (lit, vec3 (1.0 / 2.2)), u_alpha);
            }
            """;

        public const string LINE_VERTEX = """
            #version 330 core

            layout (location = 0) in vec3 a_position;

            uniform mat4 u_view_projection;

            void main ()
            {
                gl_Position = u_view_projection * vec4 (a_position, 1.0);
            }
            """;

        public const string LINE_FRAGMENT = """
            #version 330 core

            uniform vec4 u_color;

            out vec4 fragment_color;

            void main ()
            {
                fragment_color = u_color;
            }
            """;
    }
}
