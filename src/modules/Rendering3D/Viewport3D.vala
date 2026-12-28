using Planly.Domain;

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
        public signal void surface_clicked (double x, double y, double height,
            InstallationMount mount);
        public signal void part_clicked (ScenePartKind kind, uint source_id);
        public signal void part_drag_started (ScenePartKind kind,
            uint source_id, Geometry.Ray ray, bool shift, bool control);
        public signal void part_dragged (Geometry.Ray ray);
        public signal void part_drag_ended ();
        public signal void selection_cleared ();
        public signal void finish_requested ();
        public signal void cancel_requested ();
        public signal void delete_requested ();
        public signal void photo_rendered (string path);
        public signal void photo_failed (string message);

        private SceneRenderer? renderer = null;
        private OrbitCamera camera;
        private SceneModel? scene = null;
        private SceneModel? render_scene = null;
        private InstallationVertex[] route_draft = {};
        private InstallationSystem route_draft_system =
            InstallationSystem.ELECTRICAL;
        private PlanState? last_plan_state = null;
        private Planly.Domain.FloorPlan? plan = null;
        private SunPosition sun = SolarLighting.compute (
            SolarLighting.NOON_HOUR, 0.0);
        private string last_appearance_key = "";
        private bool dark = false;
        private bool failed = false;
        private int rendered_frames = 0;
        private bool photo_pending = false;
        private string photo_path = "";
        private int photo_width = PhotoExporter.DEFAULT_WIDTH;
        private int photo_height = PhotoExporter.DEFAULT_HEIGHT;

        private double orbit_last_x = 0.0;
        private double orbit_last_y = 0.0;
        private double pan_last_x = 0.0;
        private double pan_last_y = 0.0;
        private bool orbit_moved = false;
        private double orbit_start_x = 0.0;
        private double orbit_start_y = 0.0;
        private bool pick_enabled = false;
        private bool dragging_part = false;
        private bool drag_moved = false;
        private float ceiling_height = 2.5f;
        private bool has_selection = false;
        private ScenePartKind selected_kind = ScenePartKind.FLOOR;
        private uint selected_id = 0;

        construct {
            set_required_version (3, 3);
            set_has_depth_buffer (true);
            set_has_stencil_buffer (false);
            set_auto_render (false);
            set_focusable (true);
            hexpand = true;
            vexpand = true;

            camera = new OrbitCamera ();
            camera.frame_sphere (Geometry.Vec3.zero (), 5.0f);

            render.connect (on_render);
            realize.connect (on_realize);
            unrealize.connect (on_unrealize);
            resize.connect (on_resize);

            var orbit_gesture = new Gtk.GestureDrag ();
            orbit_gesture.button = 1;
            orbit_gesture.drag_begin.connect ((start_x, start_y) => {
                orbit_last_x = 0.0;
                orbit_last_y = 0.0;
                orbit_moved = false;
                dragging_part = false;
                drag_moved = false;
                orbit_start_x = start_x;
                orbit_start_y = start_y;
                if (!pick_enabled) {
                    var ray = ray_at (start_x, start_y);
                    if (ray != null) {
                        ScenePartKind kind;
                        uint source_id;
                        if (ScenePicker.pick (scene, ray, out kind,
                            out source_id) && is_draggable (kind)) {
                            dragging_part = true;
                            var modifiers =
                                orbit_gesture.get_current_event_state ();
                            bool shift = (modifiers
                                & Gdk.ModifierType.SHIFT_MASK) != 0;
                            bool control = (modifiers
                                & Gdk.ModifierType.CONTROL_MASK) != 0;
                            part_drag_started (kind, source_id, ray, shift,
                                control);
                        }
                    }
                }
            });
            orbit_gesture.drag_update.connect ((offset_x, offset_y) => {
                if (dragging_part) {
                    if (Math.fabs (offset_x) + Math.fabs (offset_y) > 4.0) {
                        drag_moved = true;
                    }
                    if (drag_moved) {
                        var ray = ray_at (orbit_start_x + offset_x,
                            orbit_start_y + offset_y);
                        if (ray != null) {
                            part_dragged (ray);
                        }
                    }
                    return;
                }
                double delta_x = offset_x - orbit_last_x;
                double delta_y = offset_y - orbit_last_y;
                orbit_last_x = offset_x;
                orbit_last_y = offset_y;
                if (Math.fabs (offset_x) + Math.fabs (offset_y) > 4.0) {
                    orbit_moved = true;
                }
                camera.orbit ((float) (delta_x * 0.008), (float) (-delta_y * 0.008));
                queue_render ();
            });
            orbit_gesture.drag_end.connect ((offset_x, offset_y) => {
                if (dragging_part) {
                    dragging_part = false;
                    drag_moved = false;
                    grab_focus ();
                    part_drag_ended ();
                    return;
                }
                if (!orbit_moved) {
                    grab_focus ();
                    if (pick_enabled) {
                        pick_at (orbit_start_x, orbit_start_y);
                    } else {
                        pick_part_at (orbit_start_x, orbit_start_y);
                    }
                }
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

            var keys = new Gtk.EventControllerKey ();
            keys.key_pressed.connect ((keyval, keycode, state) => {
                switch (keyval) {
                case Gdk.Key.Return:
                case Gdk.Key.KP_Enter:
                    finish_requested ();
                    return true;
                case Gdk.Key.Escape:
                    cancel_requested ();
                    return true;
                case Gdk.Key.Delete:
                case Gdk.Key.BackSpace:
                    delete_requested ();
                    return true;
                default:
                    return false;
                }
            });
            add_controller (keys);
        }

        // Enables surface picking while a placement tool is active, so a
        // plain click places the current item on the surface under the
        // cursor while dragging still orbits the camera. With the select
        // tool, a plain click picks an existing scene object instead.
        public void set_pick_enabled (bool enabled)
        {
            pick_enabled = enabled;
        }

        // Objects that support direct 3D dragging. Walls and routes remain
        // selection-only because their shapes are edited in 2D or the panel.
        private static bool is_draggable (ScenePartKind kind)
        {
            switch (kind) {
            case ScenePartKind.DOOR:
            case ScenePartKind.WINDOW:
            case ScenePartKind.COLUMN:
            case ScenePartKind.FURNITURE:
            case ScenePartKind.INSTALLATION_POINT:
                return true;
            default:
                return false;
            }
        }

        private Geometry.Ray? ray_at (double screen_x, double screen_y)
        {
            int width = get_width ();
            int height = get_height ();
            if (width <= 0 || height <= 0) {
                return null;
            }
            return camera.screen_point_to_ray ((float) screen_x,
                (float) screen_y, (float) width, (float) height);
        }

        private void pick_at (double screen_x, double screen_y)
        {
            var ray = ray_at (screen_x, screen_y);
            if (ray == null) {
                return;
            }
            double x;
            double y;
            double world_height;
            InstallationMount mount;
            if (!SurfacePicker.pick (scene, ray, ceiling_height, out x, out y,
                out world_height, out mount)) {
                return;
            }
            surface_clicked (x, y, world_height, mount);
        }

        private void pick_part_at (double screen_x, double screen_y)
        {
            var ray = ray_at (screen_x, screen_y);
            if (ray == null) {
                return;
            }
            ScenePartKind kind;
            uint source_id;
            if (ScenePicker.pick (scene, ray, out kind, out source_id)) {
                part_clicked (kind, source_id);
            } else {
                selection_cleared ();
            }
        }

        // Highlights the selected part in the real-time 3D view. The photo
        // renderer ignores this state so exported images stay clean.
        public void set_selection (bool active, ScenePartKind kind, uint source_id)
        {
            if (has_selection == active && selected_kind == kind
                && selected_id == source_id) {
                return;
            }
            has_selection = active;
            selected_kind = kind;
            selected_id = source_id;
            if (renderer != null) {
                queue_render ();
            }
        }

        // Queues a high-quality offscreen render to the given image path.
        // The actual work runs in on_render while the GL context is current.
        public void render_photo_to (string path, int width = 1920,
            int height = 1080)
        {
            if (path.length == 0) {
                return;
            }
            photo_path = path;
            photo_width = width;
            photo_height = height;
            photo_pending = true;
            queue_render ();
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

        // Supplies the plan the viewport renders. The CPU scene is rebuilt
        // only when the plan geometry changed; reframe also re-centres the
        // camera on the new bounds (used when opening or starting a project).
        public void set_plan (FloorPlan plan, bool reframe = false)
        {
            if (plan == null) {
                return;
            }
            ceiling_height = (float) plan.default_height;
            foreach (var wall in plan.walls.walls ()) {
                ceiling_height = Math.fmaxf (ceiling_height, (float) wall.height);
            }
            this.plan = plan;
            this.sun = SolarLighting.for_plan (plan);
            string appearance_key = appearance_key_for (plan);
            var state = plan.capture_state ();
            bool geometry_changed = scene == null || last_plan_state == null
                || !last_plan_state.equals (state);
            bool appearance_changed = last_appearance_key != appearance_key;
            if (geometry_changed || appearance_changed) {
                last_plan_state = state;
                last_appearance_key = appearance_key;
                scene = SceneBuilder.build (plan);
                rebuild_render_scene ();
            }
            if (reframe) {
                frame_scene ();
            }
            if (geometry_changed || appearance_changed || reframe) {
                queue_render ();
            }
        }

        // Updates the temporary route preview shown while drawing a conduit
        // or pipe in 3D. Empty vertices clear it.
        public void set_route_draft (InstallationVertex[] vertices,
            InstallationSystem system)
        {
            if (same_route_draft (route_draft, vertices)
                && route_draft_system == system) {
                return;
            }
            route_draft = new InstallationVertex[vertices.length];
            for (int index = 0; index < vertices.length; index++) {
                route_draft[index] = vertices[index];
            }
            route_draft_system = system;
            rebuild_render_scene ();
            queue_render ();
        }

        private static bool same_route_draft (InstallationVertex[] first,
            InstallationVertex[] second)
        {
            if (first.length != second.length) {
                return false;
            }
            for (int index = 0; index < first.length; index++) {
                if (Math.fabs (first[index].x - second[index].x) > 1e-9
                    || Math.fabs (first[index].y - second[index].y) > 1e-9
                    || Math.fabs (first[index].height - second[index].height)
                        > 1e-9) {
                    return false;
                }
            }
            return true;
        }

        private void rebuild_render_scene ()
        {
            render_scene = SceneBuilder.with_route_draft (scene,
                route_draft, route_draft_system);
        }

        public void zoom_in ()
        {
            camera.dolly (1.0f);
            queue_render ();
        }

        public void zoom_out ()
        {
            camera.dolly (-1.0f);
            queue_render ();
        }

        public void reset_view ()
        {
            camera.yaw_radians = 0.0f;
            camera.pitch_radians = 0.6f;
            frame_scene ();
            queue_render ();
        }

        // Finish, trim and lighting settings affect the generated scene even
        // though they are not part of the structural PlanState snapshot.
        private static string appearance_key_for (Planly.Domain.FloorPlan plan)
        {
            return "%s|%s|%s|%d|%.4f|%d|%s|%.4f|%.4f|%.4f".printf (
                plan.floor_material_id, plan.wall_material_id,
                plan.skirting_material_id, plan.skirting_enabled ? 1 : 0,
                plan.skirting_height, plan.crown_enabled ? 1 : 0,
                plan.crown_material_id, plan.crown_height,
                plan.orientation_degrees, plan.sun_hour);
        }

        private void frame_scene ()
        {
            Geometry.Vec3 minimum = Geometry.Vec3.zero ();
            Geometry.Vec3 maximum = Geometry.Vec3.zero ();
            if (scene == null || !scene.bounds (out minimum, out maximum)) {
                camera.frame_sphere (Geometry.Vec3.zero (), 5.0f);
                return;
            }
            var center = Geometry.Vec3 (
                (minimum.x + maximum.x) * 0.5f,
                (minimum.y + maximum.y) * 0.5f,
                (minimum.z + maximum.z) * 0.5f);
            var size = maximum.subtract (minimum);
            float radius = Math.fmaxf (0.5f, size.length () * 0.5f);
            camera.frame_sphere (center, radius);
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
            queue_render ();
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

            renderer.set_selection (has_selection, selected_kind, selected_id);
            renderer.render (width, height, camera, dark, render_scene, sun);
            if (photo_pending && renderer != null) {
                photo_pending = false;
                string path = photo_path;
                int target_width = photo_width;
                int target_height = photo_height;
                uint8[] rgb;
                string render_error = "";
                bool rendered = renderer.render_photo (target_width,
                    target_height, camera, dark, scene, sun, out rgb,
                    out render_error);
                if (rendered) {
                    rendered = PhotoExporter.save_rgb (path, target_width,
                        target_height, rgb, out render_error);
                }
                GL.glBindFramebuffer (GL.FRAMEBUFFER, 0);
                GL.glViewport (0, 0, width, height);
                if (rendered) {
                    GLib.Idle.add (() => {
                        photo_rendered (path);
                        return GLib.Source.REMOVE;
                    });
                } else {
                    string message = render_error;
                    GLib.Idle.add (() => {
                        photo_failed (message);
                        return GLib.Source.REMOVE;
                    });
                }
            }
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
