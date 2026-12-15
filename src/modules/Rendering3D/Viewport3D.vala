namespace Planly.Rendering3D {

    // The 3D viewport widget: a Gtk.GLArea that owns the camera and the input
    // gestures, and delegates all drawing to SceneRenderer.
    //
    // Rendering is on demand: auto_render is off and a frame is only queued
    // when the camera moves or the theme changes, so an idle viewport costs
    // no GPU and no CPU.
    public class Viewport3D : Gtk.GLArea
    {

        public signal void context_failed (string message);
        public signal void frame_rendered (double milliseconds, int draw_calls, int triangles);

        private SceneRenderer? renderer = null;
        private OrbitCamera camera;
        private bool dark = false;
        private bool failed = false;
        private int rendered_frames = 0;

        private double orbit_last_x = 0.0;
        private double orbit_last_y = 0.0;
        private double pan_last_x = 0.0;
        private double pan_last_y = 0.0;

        construct {
            set_required_version (3, 3);
            set_has_depth_buffer (true);
            set_has_stencil_buffer (false);
            set_auto_render (false);
            set_focusable (true);
            hexpand = true;
            vexpand = true;

            camera = new OrbitCamera ();
            camera.frame_sphere (Geometry.Vec3.zero (), 7.0f);

            render.connect (on_render);
            realize.connect (on_realize);
            unrealize.connect (on_unrealize);
            resize.connect (on_resize);

            var orbit_gesture = new Gtk.GestureDrag ();
            orbit_gesture.button = 1;
            orbit_gesture.drag_begin.connect ((start_x, start_y) => {
                orbit_last_x = 0.0;
                orbit_last_y = 0.0;
            });
            orbit_gesture.drag_update.connect ((offset_x, offset_y) => {
                double delta_x = offset_x - orbit_last_x;
                double delta_y = offset_y - orbit_last_y;
                orbit_last_x = offset_x;
                orbit_last_y = offset_y;
                camera.orbit ((float) (delta_x * 0.008), (float) (-delta_y * 0.008));
                queue_render ();
            });
            add_controller (orbit_gesture);

            var pan_gesture = new Gtk.GestureDrag ();
            pan_gesture.button = 2;
            pan_gesture.drag_begin.connect ((start_x, start_y) => {
                pan_last_x = 0.0;
                pan_last_y = 0.0;
            });
            pan_gesture.drag_update.connect ((offset_x, offset_y) => {
                double delta_x = offset_x - pan_last_x;
                double delta_y = offset_y - pan_last_y;
                pan_last_x = offset_x;
                pan_last_y = offset_y;
                camera.pan ((float) delta_x, (float) delta_y);
                queue_render ();
            });
            add_controller (pan_gesture);

            var scroll_controller = new Gtk.EventControllerScroll (
                Gtk.EventControllerScrollFlags.VERTICAL);
            scroll_controller.scroll.connect ((delta_x, delta_y) => {
                camera.dolly (-(float) delta_y);
                queue_render ();
                return true;
            });
            add_controller (scroll_controller);
        }

        public void set_dark (bool use_dark)
        {
            if (dark == use_dark) {
                return;
            }
            dark = use_dark;
            if (renderer != null) {
                queue_render ();
            }
        }

        public void reset_view ()
        {
            camera.frame_sphere (Geometry.Vec3.zero (), 7.0f);
            camera.yaw_radians = 0.0f;
            camera.pitch_radians = 0.6f;
            queue_render ();
        }

        private void on_realize ()
        {
            if (failed) {
                return;
            }

            make_current ();
            var scene = new SceneRenderer ();
            string? error = null;
            if (!scene.initialize (out error)) {
                failed = true;
                string message = error ?? "OpenGL 3.3 could not be initialised.";
                var area_error = get_error ();
                if (area_error != null) {
                    message += " (%s)".printf (area_error.message);
                }
                GLib.warning ("3D initialisation failed: %s", message);
                context_failed (message);
                return;
            }
            renderer = scene;
            GLib.debug ("3D viewport ready: %s", scene.backend_info);
        }

        private void on_unrealize ()
        {
            if (renderer == null) {
                return;
            }
            make_current ();
            renderer.release ();
            renderer = null;
        }

        private void on_resize (int width, int height)
        {
            if (height > 0) {
                camera.aspect_ratio = (float) width / (float) height;
            }
            queue_render ();
        }

        private bool on_render (Gdk.GLContext context)
        {
            if (renderer == null) {
                return false;
            }

            int width = get_width ();
            int height = get_height ();
            if (height > 0) {
                camera.aspect_ratio = (float) width / (float) height;
            }

            renderer.render (width, height, camera, dark);
            if (rendered_frames == 0) {
                GLib.debug ("first 3D frame: %.2f ms, %d draw calls, %d triangles",
                    renderer.last_frame_ms, renderer.last_draw_calls,
                    renderer.last_triangle_count);
            }
            rendered_frames++;
            frame_rendered (renderer.last_frame_ms, renderer.last_draw_calls,
                renderer.last_triangle_count);
            return true;
        }
    }
}
