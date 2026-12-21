namespace Planly {

    private delegate void PendingAction ();

    // Application shell. It owns the editor controller and composes the
    // header bar, tool palette, plan view, inspector and status bar declared
    // in window.ui. Following queue's Window, it only composes and connects:
    // no drawing or document logic lives here.
    [GtkTemplate(ui = "/io/github/dprietob/planly/ui/window.ui")]
    public class Window : Adw.ApplicationWindow
    {

        [GtkChild]
        private unowned Adw.ToastOverlay toast_overlay;
        [GtkChild]
        private unowned Gtk.Box tool_bar_slot;
        [GtkChild]
        private unowned Gtk.Box canvas_slot;
        [GtkChild]
        private unowned Gtk.Box inspector_slot;
        [GtkChild]
        private unowned Gtk.Stack view_stack;
        [GtkChild]
        private unowned Gtk.Box viewport_slot;
        [GtkChild]
        private unowned Gtk.Box view_switcher_slot;
        [GtkChild]
        private unowned Gtk.Label lbl_version;
        [GtkChild]
        private unowned Gtk.Label lbl_project;
        [GtkChild]
        private unowned Gtk.Label lbl_selection;
        [GtkChild]
        private unowned Gtk.Label lbl_plan;
        [GtkChild]
        private unowned Gtk.Label lbl_cursor;
        [GtkChild]
        private unowned Gtk.Label lbl_units;
        [GtkChild]
        private unowned Gtk.Label lbl_zoom;
        [GtkChild]
        private unowned Gtk.MenuButton settings_menu_button;
        [GtkChild]
        private unowned Gtk.MenuButton export_menu_button;

        private Editor.EditorController controller;
        private Editor.ColorTheme color_theme;
        private Settings settings;
        private Editor.PlanView plan_view;
        private Editor.Inspector inspector;
        private Rendering3D.Viewport3D? viewport = null;
        private Project.ProjectStore store;
        private string? current_path = null;

        private GLib.SimpleAction tool_action;
        private GLib.SimpleAction undo_action;
        private GLib.SimpleAction redo_action;

        public Window (Gtk.Application application, Editor.EditorController controller,
            Editor.ColorTheme color_theme)
        {
            Object (application: application);
            this.controller = controller;
            this.color_theme = color_theme;
            store = new Project.ProjectStore ();

            settings = new Settings (Config.APP_ID);
            settings.bind ("window-width", this, "default-width", SettingsBindFlags.DEFAULT);
            settings.bind ("window-height", this, "default-height", SettingsBindFlags.DEFAULT);
            settings.bind ("window-maximized", this, "maximized", SettingsBindFlags.DEFAULT);

            // Custom widgets are created in code and plugged into the slots
            // declared in window.ui: GtkBuilder cannot instantiate
            // unregistered custom types from the template.
            var tool_bar = new Editor.ToolBar ();
            tool_bar_slot.append (tool_bar);

            plan_view = new Editor.PlanView (controller, color_theme);
            canvas_slot.append (plan_view);

            inspector = new Editor.Inspector (controller);
            inspector_slot.append (inspector);

            var view_switcher = new Gtk.StackSwitcher ();
            view_switcher.stack = view_stack;
            view_switcher_slot.append (view_switcher);
            view_stack.notify["visible-child"].connect (on_view_changed);

            lbl_version.label = Config.VERSION;

            setup_menus ();
            register_actions ();
            connect_signals ();
            apply_unit_system ();
            update_status ();
            update_zoom ();
            update_document_title ();
        }

        // Menus for the header bar buttons declared in window.ui.
        private void setup_menus ()
        {
            var theme_menu = new GLib.Menu ();
            theme_menu.append (_("Follow System"), "app.color-scheme::system");
            theme_menu.append (_("Light"), "app.color-scheme::light");
            theme_menu.append (_("Dark"), "app.color-scheme::dark");

            var units_menu = new GLib.Menu ();
            units_menu.append (_("Metric (m)"), "app.unit-system::metric");
            units_menu.append (_("Imperial (ft, in)"), "app.unit-system::imperial");

            var project_menu = new GLib.Menu ();
            project_menu.append_item (new GLib.MenuItem (_("New plan"), "win.new-doc"));
            project_menu.append_item (new GLib.MenuItem (_("Open plan…"), "win.open-doc"));
            project_menu.append_item (new GLib.MenuItem (_("Save"), "win.save-doc"));
            project_menu.append_item (new GLib.MenuItem (_("Save As…"), "win.save-as-doc"));

            var settings_menu = new GLib.Menu ();
            settings_menu.append_submenu (_("Project"), project_menu);
            settings_menu.append_submenu (_("Appearance"), theme_menu);
            settings_menu.append_submenu (_("Units"), units_menu);
            settings_menu.append_item (new GLib.MenuItem (_("Settings"), "win.preferences"));
            settings_menu.append_item (new GLib.MenuItem (_("Keyboard Shortcuts"), "app.shortcuts"));
            settings_menu.append_item (new GLib.MenuItem (_("About Planly"), "app.about"));
            settings_menu_button.menu_model = settings_menu;

            var export_menu = new GLib.Menu ();
            export_menu.append_item (new GLib.MenuItem (_("Export"), "win.export-doc"));
            export_menu.append_item (new GLib.MenuItem (_("Render"), "win.render-doc"));
            export_menu_button.menu_model = export_menu;
        }

        // Window actions and their accelerators.
        private void register_actions ()
        {
            var new_action = new GLib.SimpleAction ("new-doc", null);
            new_action.activate.connect (on_new_doc_activated);
            add_action (new_action);

            var open_action = new GLib.SimpleAction ("open-doc", null);
            open_action.activate.connect (on_open_doc_activated);
            add_action (open_action);

            var save_action = new GLib.SimpleAction ("save-doc", null);
            save_action.activate.connect (on_save_doc_activated);
            add_action (save_action);

            var save_as_action = new GLib.SimpleAction ("save-as-doc", null);
            save_as_action.activate.connect (on_save_as_activated);
            add_action (save_as_action);

            var render_action = new GLib.SimpleAction ("render-doc", null);
            render_action.activate.connect (on_render_activated);
            add_action (render_action);

            add_placeholder_action ("preferences");

            tool_action = new GLib.SimpleAction.stateful ("active-tool",
                GLib.VariantType.STRING, new GLib.Variant.string ("select"));
            tool_action.activate.connect ((parameter) => {
                if (parameter == null) {
                    return;
                }
                controller.tool = tool_from_key (parameter.get_string ());
            });
            add_action (tool_action);

            var zoom_in_action = new GLib.SimpleAction ("zoom-in", null);
            zoom_in_action.activate.connect (() => controller.zoom_in ());
            add_action (zoom_in_action);

            var zoom_out_action = new GLib.SimpleAction ("zoom-out", null);
            zoom_out_action.activate.connect (() => controller.zoom_out ());
            add_action (zoom_out_action);

            var zoom_reset_action = new GLib.SimpleAction ("zoom-reset", null);
            zoom_reset_action.activate.connect (() => controller.zoom_reset ());
            add_action (zoom_reset_action);

            var zoom_fit_action = new GLib.SimpleAction ("zoom-fit", null);
            zoom_fit_action.activate.connect (() => controller.zoom_to_fit ());
            add_action (zoom_fit_action);

            undo_action = new GLib.SimpleAction ("undo", null);
            undo_action.activate.connect (() => controller.undo ());
            undo_action.set_enabled (false);
            add_action (undo_action);

            redo_action = new GLib.SimpleAction ("redo", null);
            redo_action.activate.connect (() => controller.redo ());
            redo_action.set_enabled (false);
            add_action (redo_action);

            var delete_action = new GLib.SimpleAction ("delete-selection", null);
            delete_action.activate.connect (() => controller.delete_selection ());
            add_action (delete_action);

            var export_action = new GLib.SimpleAction ("export-doc", null);
            export_action.activate.connect (on_export_activated);
            add_action (export_action);

            var application = (Gtk.Application) this.application;
            application.set_accels_for_action ("win.new-doc", { "<Control>n" });
            application.set_accels_for_action ("win.open-doc", { "<Control>o" });
            application.set_accels_for_action ("win.save-doc", { "<Control>s" });
            application.set_accels_for_action ("win.save-as-doc", { "<Control><Shift>s" });
            application.set_accels_for_action ("win.export-doc", { "F12" });
            application.set_accels_for_action ("win.render-doc", { "<Control>r" });
            application.set_accels_for_action ("win.active-tool('select')", { "<Alt>1" });
            application.set_accels_for_action ("win.active-tool('wall')", { "<Alt>2" });
            application.set_accels_for_action ("win.active-tool('door')", { "<Alt>3" });
            application.set_accels_for_action ("win.active-tool('window')", { "<Alt>4" });
            application.set_accels_for_action ("win.active-tool('column')", { "<Alt>5" });
            application.set_accels_for_action ("win.active-tool('furniture')", { "<Alt>6" });
            application.set_accels_for_action ("win.active-tool('point')", { "<Alt>7" });
            application.set_accels_for_action ("win.active-tool('route')", { "<Alt>8" });
            application.set_accels_for_action ("win.zoom-in", { "<Control>plus" });
            application.set_accels_for_action ("win.zoom-out", { "<Control>minus" });
            application.set_accels_for_action ("win.zoom-reset", { "<Control>0" });
            application.set_accels_for_action ("win.zoom-fit", { "<Control>9" });
            application.set_accels_for_action ("win.undo", { "<Control>z" });
            application.set_accels_for_action ("win.redo", { "<Control><Shift>z", "<Control>y" });
        }

        // ---- Project persistence ---------------------------------------

        private void on_new_doc_activated ()
        {
            if (controller.modified) {
                confirm_discard (_("Discard unsaved changes?"), () => {
                    start_new_document ();
                });
            } else {
                start_new_document ();
            }
        }

        private void start_new_document ()
        {
            controller.new_document ();
            current_path = null;
            if (viewport != null) {
                viewport.set_plan (controller.plan, true);
            }
            update_document_title ();
        }

        private void on_open_doc_activated ()
        {
            if (controller.modified) {
                confirm_discard (_("Discard unsaved changes?"), () => {
                    open_dialog_async.begin ();
                });
            } else {
                open_dialog_async.begin ();
            }
        }

        private async void open_dialog_async ()
        {
            var dialog = new Gtk.FileDialog ();
            dialog.title = _("Open plan");
            dialog.accept_label = _("Open");

            var filter = new Gtk.FileFilter ();
            filter.name = _("Planly project");
            filter.add_pattern ("*" + Project.ProjectStore.EXTENSION);
            dialog.default_filter = filter;

            try {
                var file = yield dialog.open (this, null);
                string? path = file.get_path ();
                if (path != null) {
                    open_file (path);
                }
            } catch (GLib.Error error) {
                if (error.code != GLib.IOError.CANCELLED) {
                    report ("%s: %s".printf (_("Could not open the plan"),
                        error.message));
                }
            }
        }

        private void on_save_doc_activated ()
        {
            if (current_path != null) {
                save_to_path (current_path);
            } else {
                on_save_as_activated ();
            }
        }

        private void on_save_as_activated ()
        {
            save_dialog_async.begin ();
        }

        private async void save_dialog_async ()
        {
            var dialog = new Gtk.FileDialog ();
            dialog.title = _("Save plan");
            dialog.accept_label = _("Save");
            dialog.initial_name = Editor.PlanExporter.suggested_name (
                controller.plan.title) + Project.ProjectStore.EXTENSION;
            if (current_path != null) {
                dialog.initial_folder = File.new_for_path (
                    Path.get_dirname (current_path));
            }

            var filter = new Gtk.FileFilter ();
            filter.name = _("Planly project");
            filter.add_pattern ("*" + Project.ProjectStore.EXTENSION);
            dialog.default_filter = filter;

            try {
                var file = yield dialog.save (this, null);
                string? path = file.get_path ();
                if (path != null) {
                    save_to_path (Project.ProjectStore.ensure_extension (path));
                }
            } catch (GLib.Error error) {
                if (error.code != GLib.IOError.CANCELLED) {
                    report ("%s: %s".printf (_("Could not save the plan"),
                        error.message));
                }
            }
        }

        private bool save_to_path (string path)
        {
            string error_message = "";
            if (!store.save (path, controller.plan, controller.project_assets (),
                out error_message)) {
                report (error_message);
                return false;
            }
            current_path = path;
            controller.mark_saved ();
            update_document_title ();
            report (_("Plan saved"));
            return true;
        }

        // Loads a project file directly (the caller has already dealt with
        // unsaved changes, if any).
        public void open_file (string path)
        {
            Domain.FloorPlan? loaded_plan;
            Project.ProjectAsset[] loaded_assets;
            string error_message = "";
            if (!store.load (path, out loaded_plan, out loaded_assets,
                out error_message)) {
                report (error_message);
                return;
            }
            controller.load_plan (loaded_plan, loaded_assets);
            current_path = path;
            if (viewport != null) {
                viewport.set_plan (controller.plan, true);
            }
            if (loaded_plan.walls.node_count > 0
                || loaded_plan.column_count > 0
                || loaded_plan.furniture_count > 0) {
                GLib.Idle.add (() => {
                    controller.zoom_to_fit ();
                    return GLib.Source.REMOVE;
                });
            }
            update_document_title ();
            report (_("Plan opened"));
        }

        // Entry point used when the application receives a file to open,
        // asking first if the current document has unsaved changes.
        public void request_open_file (string path)
        {
            if (controller.modified) {
                confirm_discard (_("Discard unsaved changes?"), () => {
                    open_file (path);
                });
            } else {
                open_file (path);
            }
        }

        private void confirm_discard (string heading, owned PendingAction callback)
        {
            var dialog = new Adw.AlertDialog (heading,
                _("Your unsaved changes will be lost."));
            dialog.add_response ("cancel", _("Cancel"));
            dialog.add_response ("discard", _("Discard"));
            dialog.set_response_appearance ("discard",
                Adw.ResponseAppearance.DESTRUCTIVE);
            dialog.default_response = "cancel";
            dialog.close_response = "cancel";
            dialog.response.connect ((response) => {
                if (response == "discard") {
                    callback ();
                }
            });
            dialog.present (this);
        }

        private void update_document_title ()
        {
            string name = controller.plan.title.strip ();
            if (name.length == 0) {
                name = current_path != null
                    ? Path.get_basename (current_path) : _("Untitled");
            }
            string project_label = _("Project: %s").printf (name);
            if (controller.modified) {
                project_label += " •";
            }
            if (lbl_project.label != project_label) {
                lbl_project.label = project_label;
            }
            string window_title = controller.modified
                ? _("%s (modified) — Planly").printf (name)
                : _("%s — Planly").printf (name);
            if (this.title != window_title) {
                this.title = window_title;
            }
        }

        // Exports the current plan to a PDF or JPG file chosen by the user.
        private void on_export_activated ()
        {
            var dialog = new Gtk.FileDialog ();
            dialog.title = _("Export plan");
            dialog.accept_label = _("Export");
            dialog.initial_name = Editor.PlanExporter.suggested_name (
                controller.plan.title) + ".pdf";

            var filter = new Gtk.FileFilter ();
            filter.name = _("PDF or JPG");
            filter.add_pattern ("*.pdf");
            filter.add_pattern ("*.jpg");
            filter.add_pattern ("*.jpeg");
            dialog.default_filter = filter;

            export_async.begin (dialog);
        }

        private async void export_async (Gtk.FileDialog dialog)
        {
            try {
                var file = yield dialog.save (this, null);
                string path = file.get_path ();
                if (path == null) {
                    return;
                }
                string error_message = "";
                var exporter = new Editor.PlanExporter (controller, color_theme);
                if (exporter.export_to_file (path, out error_message)) {
                    report (_("Plan exported"));
                } else {
                    report (error_message);
                }
            } catch (GLib.Error error) {
                if (error.code != GLib.IOError.CANCELLED) {
                    report ("%s: %s".printf (_("Export failed"), error.message));
                }
            }
        }

        // Renders the current 3D view offscreen as a high-quality image.
        private void on_render_activated ()
        {
            var dialog = new Gtk.FileDialog ();
            dialog.title = _("Render 3D view");
            dialog.accept_label = _("Render");
            dialog.initial_name = Rendering3D.PhotoExporter.suggested_name (
                controller.plan.title);
            var filter = new Gtk.FileFilter ();
            filter.name = _("PNG or JPG image");
            filter.add_pattern ("*.png");
            filter.add_pattern ("*.jpg");
            filter.add_pattern ("*.jpeg");
            dialog.default_filter = filter;
            render_async.begin (dialog);
        }

        private async void render_async (Gtk.FileDialog dialog)
        {
            try {
                var file = yield dialog.save (this, null);
                string path = file.get_path ();
                if (path == null) {
                    return;
                }
                if (view_stack.visible_child_name != "view3d") {
                    view_stack.visible_child_name = "view3d";
                }
                if (viewport == null) {
                    report (_("The 3D view is not ready to render."));
                    return;
                }
                viewport.render_photo_to (path);
            } catch (GLib.Error error) {
                if (error.code != GLib.IOError.CANCELLED) {
                    report ("%s: %s".printf (_("Render failed"),
                        error.message));
                }
            }
        }

        private void add_placeholder_action (string name)
        {
            var action = new GLib.SimpleAction (name, null);
            // TODO: implement once project files exist.
            action.activate.connect (() => {
            });
            add_action (action);
        }

        private static Editor.EditorTool tool_from_key (string key)
        {
            switch (key) {
            case "wall":
                return Editor.EditorTool.WALL;
            case "door":
                return Editor.EditorTool.DOOR;
            case "window":
                return Editor.EditorTool.WINDOW;
            case "column":
                return Editor.EditorTool.COLUMN;
            case "furniture":
                return Editor.EditorTool.FURNITURE;
            case "point":
                return Editor.EditorTool.INSTALLATION_POINT;
            case "route":
                return Editor.EditorTool.INSTALLATION_ROUTE;
            default:
                return Editor.EditorTool.SELECT;
            }
        }

        private static string tool_key (Editor.EditorTool tool)
        {
            switch (tool) {
            case Editor.EditorTool.WALL:
                return "wall";
            case Editor.EditorTool.DOOR:
                return "door";
            case Editor.EditorTool.WINDOW:
                return "window";
            case Editor.EditorTool.COLUMN:
                return "column";
            case Editor.EditorTool.FURNITURE:
                return "furniture";
            case Editor.EditorTool.INSTALLATION_POINT:
                return "point";
            case Editor.EditorTool.INSTALLATION_ROUTE:
                return "route";
            default:
                return "select";
            }
        }

        // Connects controller and view signals to the shell widgets.
        private void connect_signals ()
        {
            plan_view.status_changed.connect (update_status);
            controller.camera_changed.connect (update_zoom);
            controller.error_reported.connect (report);
            controller.tool_changed.connect ((tool) => {
                tool_action.set_state (new GLib.Variant.string (tool_key (tool)));
                if (viewport != null) {
                    viewport.set_pick_enabled (is_installation_tool (tool));
                }
            });
            controller.history_changed.connect (update_history_actions);
            controller.modified_changed.connect (update_document_title);
            controller.changed.connect (update_document_title);
            controller.changed.connect (() => {
                if (viewport != null) {
                    viewport.set_plan (controller.plan);
                }
            });
            settings.changed["unit-system"].connect (apply_unit_system);
        }

        private void update_history_actions ()
        {
            undo_action.set_enabled (controller.can_undo);
            redo_action.set_enabled (controller.can_redo);
        }

        private void update_status ()
        {
            lbl_selection.label = plan_view.selection_text ();
            lbl_plan.label = plan_view.plan_text ();
            lbl_cursor.label = plan_view.cursor_text ();
        }

        private void update_zoom ()
        {
            lbl_zoom.label = "%.0f%%".printf (controller.camera.zoom * 100.0);
        }

        // Applies the metric/imperial preference everywhere it is shown.
        private void apply_unit_system ()
        {
            var system = settings.get_string ("unit-system") == "imperial"
                ? Editor.UnitSystem.IMPERIAL : Editor.UnitSystem.METRIC;
            controller.set_unit_system (system);
            lbl_units.label = system == Editor.UnitSystem.IMPERIAL
                ? _("Units: Imperial") : _("Units: Metric");
            inspector.refresh ();
            update_status ();
        }

        // Shows an error message coming from a controller or validator.
        public void report (string message)
        {
            toast_overlay.add_toast (new Adw.Toast (message));
        }

        // Creates the 3D viewport the first time the 3D page is shown, so a
        // session that stays in 2D never pays for a GL context. If the driver
        // cannot provide OpenGL 3.3, the view falls back to 2D with a toast.
        private void on_view_changed ()
        {
            if (view_stack.visible_child_name != "view3d") {
                return;
            }

            if (viewport == null) {
                var created = new Rendering3D.Viewport3D ();
                created.set_dark (color_theme.is_dark);
                created.set_plan (controller.plan, true);
                created.set_pick_enabled (is_installation_tool (controller.tool));
                created.surface_clicked.connect (on_viewport_surface_clicked);
                created.finish_requested.connect (() => {
                    if (controller.is_drawing_route) {
                        controller.finish_installation_route ();
                    }
                });
                created.cancel_requested.connect (() => {
                    if (controller.is_drawing_route) {
                        controller.cancel_installation_route_draft ();
                    } else {
                        controller.clear_selection ();
                    }
                });
                created.delete_requested.connect (() => {
                    controller.delete_selection ();
                });
                created.photo_rendered.connect ((path) => {
                    report (_("Render saved: %s").printf (
                        Path.get_basename (path)));
                });
                created.photo_failed.connect ((message) => {
                    report (message);
                });
                created.context_failed.connect ((message) => {
                    GLib.Idle.add (() => {
                        report (message);
                        view_stack.visible_child_name = "plan";
                        return GLib.Source.REMOVE;
                    });
                });
                viewport_slot.append (created);
                viewport = created;
            } else {
                viewport.queue_render ();
            }
        }

        private static bool is_installation_tool (Editor.EditorTool tool)
        {
            return tool == Editor.EditorTool.INSTALLATION_POINT
                || tool == Editor.EditorTool.INSTALLATION_ROUTE;
        }

        // Places or routes at the picked surface point, converting world
        // coordinates back to plan coordinates in the domain layer.
        private void on_viewport_surface_clicked (double x, double y,
            double height, Domain.InstallationMount mount)
        {
            if (controller.tool == Editor.EditorTool.INSTALLATION_POINT) {
                controller.add_installation_point_with_mount (
                    controller.installation_point_kind, mount, x, y, height);
            } else if (controller.tool == Editor.EditorTool.INSTALLATION_ROUTE) {
                controller.add_route_draft_vertex (x, y, height);
            }
        }

        // Redraws the views with the new palette after a theme change.
        public void theme_changed ()
        {
            plan_view.theme_changed ();
            if (viewport != null) {
                viewport.set_dark (color_theme.is_dark);
            }
        }
    }
}
