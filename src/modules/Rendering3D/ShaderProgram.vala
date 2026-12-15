namespace Planly.Rendering3D {

    // A linked OpenGL program and the uniform locations it exposes. Uniform
    // names are resolved once and cached: the string lookup is the only
    // expensive part of setting a uniform.
    //
    // Like every GPU object in this module, it must be created and destroyed
    // while the GL context is current.
    public class ShaderProgram : Object
    {

        private uint handle;
        private GLib.HashTable<string, int> uniform_locations;

        public ShaderProgram ()
        {
            uniform_locations = new GLib.HashTable<string, int> (str_hash, str_equal);
        }

        public bool is_valid {
            get {
                return handle != 0;
            }
        }

        // Compiles and links a program. Returns null and fills error when the
        // driver rejects either stage.
        public static ShaderProgram? compile (string vertex_source, string fragment_source, out string? error)
        {
            error = null;

            uint vertex_shader = compile_stage (GL.VERTEX_SHADER, vertex_source, out error);
            if (vertex_shader == 0) {
                return null;
            }

            uint fragment_shader = 0;
            uint program = 0;
            try {
                fragment_shader = compile_stage (GL.FRAGMENT_SHADER, fragment_source, out error);
                if (fragment_shader == 0) {
                    return null;
                }

                program = GL.glCreateProgram ();
                GL.glAttachShader (program, vertex_shader);
                GL.glAttachShader (program, fragment_shader);
                GL.glLinkProgram (program);

                int link_status = 0;
                GL.glGetProgramiv (program, GL.LINK_STATUS, out link_status);
                if (link_status == 0) {
                    error = program_log (program);
                    GL.glDeleteProgram (program);
                    return null;
                }

                GL.glDetachShader (program, vertex_shader);
                GL.glDetachShader (program, fragment_shader);

                var result = new ShaderProgram ();
                result.handle = program;
                return result;
            } finally {
                if (fragment_shader != 0) {
                    GL.glDeleteShader (fragment_shader);
                }
                GL.glDeleteShader (vertex_shader);
            }
        }

        private static uint compile_stage (int type, string source, out string? error)
        {
            error = null;

            uint shader = GL.glCreateShader (type);
            if (shader == 0) {
                error = "The driver did not create the shader.";
                return 0;
            }

            GL.glShaderSource (shader, 1, { source }, null);
            GL.glCompileShader (shader);

            int compile_status = 0;
            GL.glGetShaderiv (shader, GL.COMPILE_STATUS, out compile_status);
            if (compile_status == 0) {
                error = shader_log (shader);
                GL.glDeleteShader (shader);
                return 0;
            }
            return shader;
        }

        private static string shader_log (uint shader)
        {
            int length = 0;
            GL.glGetShaderiv (shader, GL.INFO_LOG_LENGTH, out length);
            if (length <= 1) {
                return "The shader did not compile.";
            }
            var buffer = new char[length];
            int written = 0;
            GL.glGetShaderInfoLog (shader, length, out written, (char*) buffer);
            return ((string) buffer).strip ();
        }

        private static string program_log (uint program)
        {
            int length = 0;
            GL.glGetProgramiv (program, GL.INFO_LOG_LENGTH, out length);
            if (length <= 1) {
                return "The program did not link.";
            }
            var buffer = new char[length];
            int written = 0;
            GL.glGetProgramInfoLog (program, length, out written, (char*) buffer);
            return ((string) buffer).strip ();
        }

        public void use ()
        {
            GL.glUseProgram (handle);
        }

        public int uniform_location (string name)
        {
            if (uniform_locations.contains (name)) {
                return uniform_locations.lookup (name);
            }
            int location = GL.glGetUniformLocation (handle, name);
            uniform_locations.insert (name, location);
            return location;
        }

        public void set_int (string name, int value)
        {
            GL.glUniform1i (uniform_location (name), value);
        }

        public void set_float (string name, float value)
        {
            GL.glUniform1f (uniform_location (name), value);
        }

        public void set_vec3 (string name, Geometry.Vec3 value)
        {
            GL.glUniform3f (uniform_location (name), value.x, value.y, value.z);
        }

        public void set_vec4 (string name, float x, float y, float z, float w)
        {
            GL.glUniform4f (uniform_location (name), x, y, z, w);
        }

        public void set_matrix4 (string name, Geometry.Mat4 value)
        {
            GL.glUniformMatrix4fv (uniform_location (name), 1, GL.FALSE, value.m);
        }

        // Frees the program. Requires the GL context to be current.
        public void release ()
        {
            if (handle != 0) {
                GL.glDeleteProgram (handle);
                handle = 0;
            }
        }
    }
}
