/*
 * Minimal OpenGL 3.3 Core binding for Planly.
 *
 * Only the entry points the renderer actually uses are declared, and they
 * are resolved through libepoxy: epoxy dispatches to the GL implementation
 * behind whichever context GDK created (EGL on Wayland, GLX on X11), which
 * a direct link against libGL would not do.
 */

[CCode (cheader_filename = "epoxy/gl.h")]
namespace GL {

    // ------------------------------------------------------------------
    // Constants: buffer and clear bits
    // ------------------------------------------------------------------
    [CCode (cname = "GL_COLOR_BUFFER_BIT")]
    public const int COLOR_BUFFER_BIT;
    [CCode (cname = "GL_DEPTH_BUFFER_BIT")]
    public const int DEPTH_BUFFER_BIT;
    [CCode (cname = "GL_STENCIL_BUFFER_BIT")]
    public const int STENCIL_BUFFER_BIT;

    // ------------------------------------------------------------------
    // Constants: primitives and state
    // ------------------------------------------------------------------
    [CCode (cname = "GL_POINTS")]
    public const int POINTS;
    [CCode (cname = "GL_LINES")]
    public const int LINES;
    [CCode (cname = "GL_TRIANGLES")]
    public const int TRIANGLES;
    [CCode (cname = "GL_DEPTH_TEST")]
    public const int DEPTH_TEST;
    [CCode (cname = "GL_CULL_FACE")]
    public const int CULL_FACE;
    [CCode (cname = "GL_BLEND")]
    public const int BLEND;
    [CCode (cname = "GL_SCISSOR_TEST")]
    public const int SCISSOR_TEST;
    [CCode (cname = "GL_MULTISAMPLE")]
    public const int MULTISAMPLE;
    [CCode (cname = "GL_POLYGON_OFFSET_FILL")]
    public const int POLYGON_OFFSET_FILL;
    [CCode (cname = "GL_LESS")]
    public const int LESS;
    [CCode (cname = "GL_LEQUAL")]
    public const int LEQUAL;
    [CCode (cname = "GL_SRC_ALPHA")]
    public const int SRC_ALPHA;
    [CCode (cname = "GL_ONE_MINUS_SRC_ALPHA")]
    public const int ONE_MINUS_SRC_ALPHA;
    [CCode (cname = "GL_ONE")]
    public const int ONE;
    [CCode (cname = "GL_BACK")]
    public const int BACK;
    [CCode (cname = "GL_FRONT")]
    public const int FRONT;
    [CCode (cname = "GL_CCW")]
    public const int CCW;
    [CCode (cname = "GL_CW")]
    public const int CW;

    // ------------------------------------------------------------------
    // Constants: buffers
    // ------------------------------------------------------------------
    [CCode (cname = "GL_ARRAY_BUFFER")]
    public const int ARRAY_BUFFER;
    [CCode (cname = "GL_ELEMENT_ARRAY_BUFFER")]
    public const int ELEMENT_ARRAY_BUFFER;
    [CCode (cname = "GL_STATIC_DRAW")]
    public const int STATIC_DRAW;
    [CCode (cname = "GL_DYNAMIC_DRAW")]
    public const int DYNAMIC_DRAW;

    // ------------------------------------------------------------------
    // Constants: vertex attributes
    // ------------------------------------------------------------------
    [CCode (cname = "GL_FLOAT")]
    public const int FLOAT;
    [CCode (cname = "GL_UNSIGNED_INT")]
    public const int UNSIGNED_INT;
    [CCode (cname = "GL_UNSIGNED_BYTE")]
    public const int UNSIGNED_BYTE;
    [CCode (cname = "GL_INT")]
    public const int INT;
    [CCode (cname = "GL_FALSE")]
    public const int FALSE;
    [CCode (cname = "GL_TRUE")]
    public const int TRUE;

    // ------------------------------------------------------------------
    // Constants: shaders
    // ------------------------------------------------------------------
    [CCode (cname = "GL_VERTEX_SHADER")]
    public const int VERTEX_SHADER;
    [CCode (cname = "GL_FRAGMENT_SHADER")]
    public const int FRAGMENT_SHADER;
    [CCode (cname = "GL_COMPILE_STATUS")]
    public const int COMPILE_STATUS;
    [CCode (cname = "GL_LINK_STATUS")]
    public const int LINK_STATUS;
    [CCode (cname = "GL_INFO_LOG_LENGTH")]
    public const int INFO_LOG_LENGTH;

    // ------------------------------------------------------------------
    // Constants: textures
    // ------------------------------------------------------------------
    [CCode (cname = "GL_TEXTURE_2D")]
    public const int TEXTURE_2D;
    [CCode (cname = "GL_TEXTURE0")]
    public const int TEXTURE0;
    [CCode (cname = "GL_RGB")]
    public const int RGB;
    [CCode (cname = "GL_RGBA")]
    public const int RGBA;
    [CCode (cname = "GL_RGBA8")]
    public const int RGBA8;
    [CCode (cname = "GL_SRGB8_ALPHA8")]
    public const int SRGB8_ALPHA8;
    [CCode (cname = "GL_TEXTURE_MIN_FILTER")]
    public const int TEXTURE_MIN_FILTER;
    [CCode (cname = "GL_TEXTURE_MAG_FILTER")]
    public const int TEXTURE_MAG_FILTER;
    [CCode (cname = "GL_TEXTURE_WRAP_S")]
    public const int TEXTURE_WRAP_S;
    [CCode (cname = "GL_TEXTURE_WRAP_T")]
    public const int TEXTURE_WRAP_T;
    [CCode (cname = "GL_NEAREST")]
    public const int NEAREST;
    [CCode (cname = "GL_LINEAR")]
    public const int LINEAR;
    [CCode (cname = "GL_LINEAR_MIPMAP_LINEAR")]
    public const int LINEAR_MIPMAP_LINEAR;
    [CCode (cname = "GL_REPEAT")]
    public const int REPEAT;
    [CCode (cname = "GL_CLAMP_TO_EDGE")]
    public const int CLAMP_TO_EDGE;
    [CCode (cname = "GL_UNPACK_ALIGNMENT")]
    public const int UNPACK_ALIGNMENT;
    [CCode (cname = "GL_PACK_ALIGNMENT")]
    public const int PACK_ALIGNMENT;

    // ------------------------------------------------------------------
    // Constants: framebuffers
    // ------------------------------------------------------------------
    [CCode (cname = "GL_FRAMEBUFFER")]
    public const int FRAMEBUFFER;
    [CCode (cname = "GL_RENDERBUFFER")]
    public const int RENDERBUFFER;
    [CCode (cname = "GL_FRAMEBUFFER_COMPLETE")]
    public const int FRAMEBUFFER_COMPLETE;
    [CCode (cname = "GL_COLOR_ATTACHMENT0")]
    public const int COLOR_ATTACHMENT0;
    [CCode (cname = "GL_DEPTH_ATTACHMENT")]
    public const int DEPTH_ATTACHMENT;
    [CCode (cname = "GL_DEPTH_COMPONENT")]
    public const int DEPTH_COMPONENT;
    [CCode (cname = "GL_DEPTH_COMPONENT16")]
    public const int DEPTH_COMPONENT16;
    [CCode (cname = "GL_DEPTH_COMPONENT24")]
    public const int DEPTH_COMPONENT24;
    [CCode (cname = "GL_DEPTH24_STENCIL8")]
    public const int DEPTH24_STENCIL8;
    [CCode (cname = "GL_NONE")]
    public const int NONE;

    // ------------------------------------------------------------------
    // Constants: queries
    // ------------------------------------------------------------------
    [CCode (cname = "GL_VENDOR")]
    public const int VENDOR;
    [CCode (cname = "GL_RENDERER")]
    public const int RENDERER;
    [CCode (cname = "GL_VERSION")]
    public const int VERSION;
    [CCode (cname = "GL_SHADING_LANGUAGE_VERSION")]
    public const int SHADING_LANGUAGE_VERSION;
    [CCode (cname = "GL_NO_ERROR")]
    public const int NO_ERROR;

    // ------------------------------------------------------------------
    // State
    // ------------------------------------------------------------------
    [CCode (cname = "glClearColor", cheader_filename = "epoxy/gl.h")]
    public extern void glClearColor (float red, float green, float blue, float alpha);
    [CCode (cname = "glClear", cheader_filename = "epoxy/gl.h")]
    public extern void glClear (int mask);
    [CCode (cname = "glViewport", cheader_filename = "epoxy/gl.h")]
    public extern void glViewport (int x, int y, int width, int height);
    [CCode (cname = "glScissor", cheader_filename = "epoxy/gl.h")]
    public extern void glScissor (int x, int y, int width, int height);
    [CCode (cname = "glEnable", cheader_filename = "epoxy/gl.h")]
    public extern void glEnable (int capability);
    [CCode (cname = "glDisable", cheader_filename = "epoxy/gl.h")]
    public extern void glDisable (int capability);
    [CCode (cname = "glDepthFunc", cheader_filename = "epoxy/gl.h")]
    public extern void glDepthFunc (int func);
    [CCode (cname = "glDepthMask", cheader_filename = "epoxy/gl.h")]
    public extern void glDepthMask (int flag);
    [CCode (cname = "glBlendFunc", cheader_filename = "epoxy/gl.h")]
    public extern void glBlendFunc (int source, int destination);
    [CCode (cname = "glBlendFuncSeparate", cheader_filename = "epoxy/gl.h")]
    public extern void glBlendFuncSeparate (int source_rgb, int destination_rgb,
        int source_alpha, int destination_alpha);
    [CCode (cname = "glCullFace", cheader_filename = "epoxy/gl.h")]
    public extern void glCullFace (int mode);
    [CCode (cname = "glFrontFace", cheader_filename = "epoxy/gl.h")]
    public extern void glFrontFace (int mode);
    [CCode (cname = "glPolygonOffset", cheader_filename = "epoxy/gl.h")]
    public extern void glPolygonOffset (float factor, float units);
    [CCode (cname = "glLineWidth", cheader_filename = "epoxy/gl.h")]
    public extern void glLineWidth (float width);
    [CCode (cname = "glGetError", cheader_filename = "epoxy/gl.h")]
    public extern int glGetError ();
    [CCode (cname = "glGetString", cheader_filename = "epoxy/gl.h")]
    public extern unowned string? glGetString (int name);

    // ------------------------------------------------------------------
    // Buffers
    // ------------------------------------------------------------------
    [CCode (cname = "glGenBuffers", cheader_filename = "epoxy/gl.h")]
    public extern void glGenBuffers (int count, out uint buffers);
    [CCode (cname = "glBindBuffer", cheader_filename = "epoxy/gl.h")]
    public extern void glBindBuffer (int target, uint buffer);
    [CCode (cname = "glBufferData", cheader_filename = "epoxy/gl.h")]
    public extern void glBufferData (int target, intptr size, void* data, int usage);
    [CCode (cname = "glBufferSubData", cheader_filename = "epoxy/gl.h")]
    public extern void glBufferSubData (int target, intptr offset, intptr size, void* data);
    [CCode (cname = "glDeleteBuffers", cheader_filename = "epoxy/gl.h")]
    public extern void glDeleteBuffers (int count, ref uint buffers);

    // ------------------------------------------------------------------
    // Vertex arrays
    // ------------------------------------------------------------------
    [CCode (cname = "glGenVertexArrays", cheader_filename = "epoxy/gl.h")]
    public extern void glGenVertexArrays (int count, out uint arrays);
    [CCode (cname = "glBindVertexArray", cheader_filename = "epoxy/gl.h")]
    public extern void glBindVertexArray (uint array);
    [CCode (cname = "glDeleteVertexArrays", cheader_filename = "epoxy/gl.h")]
    public extern void glDeleteVertexArrays (int count, ref uint arrays);
    [CCode (cname = "glVertexAttribPointer", cheader_filename = "epoxy/gl.h")]
    public extern void glVertexAttribPointer (uint index, int size, int type,
        int normalized, int stride, void* pointer);
    [CCode (cname = "glEnableVertexAttribArray", cheader_filename = "epoxy/gl.h")]
    public extern void glEnableVertexAttribArray (uint index);
    [CCode (cname = "glVertexAttribDivisor", cheader_filename = "epoxy/gl.h")]
    public extern void glVertexAttribDivisor (uint index, uint divisor);

    // ------------------------------------------------------------------
    // Drawing
    // ------------------------------------------------------------------
    [CCode (cname = "glDrawArrays", cheader_filename = "epoxy/gl.h")]
    public extern void glDrawArrays (int mode, int first, int count);
    [CCode (cname = "glDrawElements", cheader_filename = "epoxy/gl.h")]
    public extern void glDrawElements (int mode, int count, int type, void* indices);
    [CCode (cname = "glDrawElementsInstanced", cheader_filename = "epoxy/gl.h")]
    public extern void glDrawElementsInstanced (int mode, int count, int type,
        void* indices, int instance_count);

    // ------------------------------------------------------------------
    // Shaders
    // ------------------------------------------------------------------
    [CCode (cname = "glCreateShader", cheader_filename = "epoxy/gl.h")]
    public extern uint glCreateShader (int type);
    [CCode (cname = "glShaderSource", cheader_filename = "epoxy/gl.h")]
    public extern void glShaderSource (uint shader, int count,
        [CCode (array_length = false, type = "const char* const*")] string[] strings, int* length);
    [CCode (cname = "glCompileShader", cheader_filename = "epoxy/gl.h")]
    public extern void glCompileShader (uint shader);
    [CCode (cname = "glGetShaderiv", cheader_filename = "epoxy/gl.h")]
    public extern void glGetShaderiv (uint shader, int parameter, out int value);
    [CCode (cname = "glGetShaderInfoLog", cheader_filename = "epoxy/gl.h")]
    public extern void glGetShaderInfoLog (uint shader, int max_length, out int length, char* log);
    [CCode (cname = "glDeleteShader", cheader_filename = "epoxy/gl.h")]
    public extern void glDeleteShader (uint shader);
    [CCode (cname = "glCreateProgram", cheader_filename = "epoxy/gl.h")]
    public extern uint glCreateProgram ();
    [CCode (cname = "glAttachShader", cheader_filename = "epoxy/gl.h")]
    public extern void glAttachShader (uint program, uint shader);
    [CCode (cname = "glDetachShader", cheader_filename = "epoxy/gl.h")]
    public extern void glDetachShader (uint program, uint shader);
    [CCode (cname = "glLinkProgram", cheader_filename = "epoxy/gl.h")]
    public extern void glLinkProgram (uint program);
    [CCode (cname = "glGetProgramiv", cheader_filename = "epoxy/gl.h")]
    public extern void glGetProgramiv (uint program, int parameter, out int value);
    [CCode (cname = "glGetProgramInfoLog", cheader_filename = "epoxy/gl.h")]
    public extern void glGetProgramInfoLog (uint program, int max_length, out int length, char* log);
    [CCode (cname = "glUseProgram", cheader_filename = "epoxy/gl.h")]
    public extern void glUseProgram (uint program);
    [CCode (cname = "glDeleteProgram", cheader_filename = "epoxy/gl.h")]
    public extern void glDeleteProgram (uint program);

    // ------------------------------------------------------------------
    // Uniforms
    // ------------------------------------------------------------------
    [CCode (cname = "glGetUniformLocation", cheader_filename = "epoxy/gl.h")]
    public extern int glGetUniformLocation (uint program, string name);
    [CCode (cname = "glUniform1i", cheader_filename = "epoxy/gl.h")]
    public extern void glUniform1i (int location, int value);
    [CCode (cname = "glUniform1f", cheader_filename = "epoxy/gl.h")]
    public extern void glUniform1f (int location, float value);
    [CCode (cname = "glUniform2f", cheader_filename = "epoxy/gl.h")]
    public extern void glUniform2f (int location, float x, float y);
    [CCode (cname = "glUniform3f", cheader_filename = "epoxy/gl.h")]
    public extern void glUniform3f (int location, float x, float y, float z);
    [CCode (cname = "glUniform4f", cheader_filename = "epoxy/gl.h")]
    public extern void glUniform4f (int location, float x, float y, float z, float w);
    [CCode (cname = "glUniformMatrix4fv", cheader_filename = "epoxy/gl.h")]
    public extern void glUniformMatrix4fv (int location, int count, int transpose,
        [CCode (array_length = false)] float[] value);

    // ------------------------------------------------------------------
    // Textures
    // ------------------------------------------------------------------
    [CCode (cname = "glGenTextures", cheader_filename = "epoxy/gl.h")]
    public extern void glGenTextures (int count, out uint textures);
    [CCode (cname = "glBindTexture", cheader_filename = "epoxy/gl.h")]
    public extern void glBindTexture (int target, uint texture);
    [CCode (cname = "glDeleteTextures", cheader_filename = "epoxy/gl.h")]
    public extern void glDeleteTextures (int count, ref uint textures);
    [CCode (cname = "glActiveTexture", cheader_filename = "epoxy/gl.h")]
    public extern void glActiveTexture (int texture);
    [CCode (cname = "glTexImage2D", cheader_filename = "epoxy/gl.h")]
    public extern void glTexImage2D (int target, int level, int internal_format,
        int width, int height, int border, int format, int type, void* pixels);
    [CCode (cname = "glTexParameteri", cheader_filename = "epoxy/gl.h")]
    public extern void glTexParameteri (int target, int parameter, int value);
    [CCode (cname = "glGenerateMipmap", cheader_filename = "epoxy/gl.h")]
    public extern void glGenerateMipmap (int target);
    [CCode (cname = "glPixelStorei", cheader_filename = "epoxy/gl.h")]
    public extern void glPixelStorei (int parameter, int value);

    // ------------------------------------------------------------------
    // Framebuffers (render-to-texture, shadows, photo export)
    // ------------------------------------------------------------------
    [CCode (cname = "glGenFramebuffers", cheader_filename = "epoxy/gl.h")]
    public extern void glGenFramebuffers (int count, out uint framebuffers);
    [CCode (cname = "glBindFramebuffer", cheader_filename = "epoxy/gl.h")]
    public extern void glBindFramebuffer (int target, uint framebuffer);
    [CCode (cname = "glDeleteFramebuffers", cheader_filename = "epoxy/gl.h")]
    public extern void glDeleteFramebuffers (int count, ref uint framebuffers);
    [CCode (cname = "glFramebufferTexture2D", cheader_filename = "epoxy/gl.h")]
    public extern void glFramebufferTexture2D (int target, int attachment,
        int texture_target, uint texture, int level);
    [CCode (cname = "glGenRenderbuffers", cheader_filename = "epoxy/gl.h")]
    public extern void glGenRenderbuffers (int count, out uint renderbuffers);
    [CCode (cname = "glBindRenderbuffer", cheader_filename = "epoxy/gl.h")]
    public extern void glBindRenderbuffer (int target, uint renderbuffer);
    [CCode (cname = "glDeleteRenderbuffers", cheader_filename = "epoxy/gl.h")]
    public extern void glDeleteRenderbuffers (int count, ref uint renderbuffers);
    [CCode (cname = "glRenderbufferStorage", cheader_filename = "epoxy/gl.h")]
    public extern void glRenderbufferStorage (int target, int internal_format,
        int width, int height);
    [CCode (cname = "glFramebufferRenderbuffer", cheader_filename = "epoxy/gl.h")]
    public extern void glFramebufferRenderbuffer (int target, int attachment,
        int renderbuffer_target, uint renderbuffer);
    [CCode (cname = "glCheckFramebufferStatus", cheader_filename = "epoxy/gl.h")]
    public extern int glCheckFramebufferStatus (int target);
    [CCode (cname = "glReadPixels", cheader_filename = "epoxy/gl.h")]
    public extern void glReadPixels (int x, int y, int width, int height,
        int format, int type, void* pixels);
}
