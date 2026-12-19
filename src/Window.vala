namespace Planly {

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

        private GLib.SimpleAction tool_action;
        private GLib.SimpleAction undo_action;
        private GLib.SimpleAction redo_action;

        public Window (Gtk.Application application, Editor.EditorController controller,
            Editor.ColorTheme color_theme)
        {
            Object (application: application);
            this.controller = controller;
            this.color_theme = color_theme;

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

            var settings_menu = new GLib.Menu ();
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
            add_placeholder_action ("new-doc");
            add_placeholder_action ("open-doc");
            add_placeholder_action ("save-doc");
            add_placeholder_action ("render-doc");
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
            application.set_accels_for_action ("win.export-doc", { "F12" });
            application.set_accels_for_action ("win.render-doc", { "<Control>r" });
            application.set_accels_for_action ("win.active-tool('select')", { "<Alt>1" });
            application.set_accels_for_action ("win.active-tool('wall')", { "<Alt>2" });
            application.set_accels_for_action ("win.active-tool('door')", { "<Alt>3" });
            application.set_accels_for_action ("win.active-tool('window')", { "<Alt>4" });
            application.set_accels_for_action ("win.active-tool('column')", { "<Alt>5" });
            application.set_accels_for_action ("win.active-tool('furniture')", { "<Alt>6" });
            application.set_accels_for_action ("win.zoom-in", { "<Control>plus" });
            application.set_accels_for_action ("win.zoom-out", { "<Control>minus" });
            application.set_accels_for_action ("win.zoom-reset", { "<Control>0" });
            application.set_accels_for_action ("win.zoom-fit", { "<Control>9" });
            application.set_accels_for_action ("win.undo", { "<Control>z" });
            application.set_accels_for_action ("win.redo", { "<Control><Shift>z", "<Control>y" });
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
            });
            controller.history_changed.connect (update_history_actions);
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
