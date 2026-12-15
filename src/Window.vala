namespace Planly {

    // Application shell. It owns the shared CanvasController, declares the
    // header bar, tool palette, canvas and status bar in window.ui, and
    // wires every widget signal to the controller in connect_signals().
    // Following queue's Window, it only composes and connects: no canvas
    // logic and no dialogs live here.
    [GtkTemplate(ui = "/io/github/dprietob/planly/ui/window.ui")]
    public class Window : Adw.ApplicationWindow
    {

        [GtkChild]
        private unowned Adw.ToastOverlay toast_overlay;
        [GtkChild]
        private unowned Gtk.Box tool_bar_slot;
        [GtkChild]
        private unowned Gtk.ScrolledWindow scrolled_window;
        [GtkChild]
        private unowned Gtk.Stack view_stack;
        [GtkChild]
        private unowned Gtk.Box viewport_slot;
        [GtkChild]
        private unowned Gtk.Box view_switcher_slot;
        [GtkChild]
        private unowned Gtk.Label lbl_version;
        [GtkChild]
        private unowned Gtk.Label lbl_size_px;
        [GtkChild]
        private unowned Gtk.Label lbl_size_m;
        [GtkChild]
        private unowned Gtk.Label lbl_area;
        [GtkChild]
        private unowned Gtk.Label lbl_zoom;
        [GtkChild]
        private unowned Gtk.MenuButton settings_menu_button;
        [GtkChild]
        private unowned Gtk.MenuButton export_menu_button;

        private Canvas.CanvasController controller;
        private Canvas.ColorTheme color_theme;
        private Settings settings;
        private Canvas.Scene scene;
        private Rendering3D.Viewport3D? viewport = null;

        public Window(Gtk.Application application, Canvas.CanvasController controller,
            Canvas.ColorTheme color_theme)
        {
            Object(application: application);
            this.controller = controller;
            this.color_theme = color_theme;

            settings = new Settings(Config.APP_ID);
            settings.bind("window-width", this, "default-width", SettingsBindFlags.DEFAULT);
            settings.bind("window-height", this, "default-height", SettingsBindFlags.DEFAULT);
            settings.bind("window-maximized", this, "maximized", SettingsBindFlags.DEFAULT);

            // Custom widgets are created in code and plugged into the
            // slots declared in window.ui, like queue does with its
            // sidebar and panel: GtkBuilder cannot instantiate unregistered
            // custom types from the template.
            var tool_bar = new Canvas.ToolBar();
            tool_bar_slot.append(tool_bar);

            scene = new Canvas.Scene();
            scene.hexpand = true;
            scene.vexpand = true;
            scrolled_window.set_child(scene);
            scene.bind_controller(controller, color_theme);

            var view_switcher = new Gtk.StackSwitcher();
            view_switcher.stack = view_stack;
            view_switcher_slot.append(view_switcher);
            view_stack.notify["visible-child"].connect(on_view_changed);

            lbl_version.label = Config.VERSION;

            setup_menus();
            register_actions();
            connect_signals();
        }

        // Menus for the header bar buttons declared in window.ui.
        private void setup_menus()
        {
            var theme_menu = new GLib.Menu();
            theme_menu.append(_("Follow System"), "app.color-scheme::system");
            theme_menu.append(_("Light"), "app.color-scheme::light");
            theme_menu.append(_("Dark"), "app.color-scheme::dark");

            var settings_menu = new GLib.Menu();
            settings_menu.append_submenu(_("Appearance"), theme_menu);
            settings_menu.append_item(new GLib.MenuItem(_("Settings"), "win.preferences"));
            settings_menu.append_item(new GLib.MenuItem(_("Keyboard Shortcuts"), "app.shortcuts"));
            settings_menu.append_item(new GLib.MenuItem(_("About Planly"), "app.about"));
            settings_menu_button.menu_model = settings_menu;

            var export_menu = new GLib.Menu();
            export_menu.append_item(new GLib.MenuItem(_("Export"), "win.export-doc"));
            export_menu.append_item(new GLib.MenuItem(_("Render"), "win.render-doc"));
            export_menu_button.menu_model = export_menu;
        }

        // Window actions and their accelerators. The document actions are
        // placeholders until project files exist.
        private void register_actions()
        {
            add_placeholder_action("new-doc");
            add_placeholder_action("open-doc");
            add_placeholder_action("save-doc");
            add_placeholder_action("export-doc");
            add_placeholder_action("render-doc");
            add_placeholder_action("preferences");

            var tool_action = new GLib.SimpleAction.stateful(
                "active-tool",
                GLib.VariantType.STRING,
                new GLib.Variant.string("select"));
            tool_action.activate.connect((parameter) => {
                if (parameter == null) {
                    return;
                }
                tool_action.set_state(parameter);
                controller.set_tool(tool_type_from_key(parameter.get_string()));
            });
            add_action(tool_action);

            var zoom_in_action = new GLib.SimpleAction("zoom-in", null);
            zoom_in_action.activate.connect(() => controller.zoom_in());
            add_action(zoom_in_action);

            var zoom_out_action = new GLib.SimpleAction("zoom-out", null);
            zoom_out_action.activate.connect(() => controller.zoom_out());
            add_action(zoom_out_action);

            var zoom_reset_action = new GLib.SimpleAction("zoom-reset", null);
            zoom_reset_action.activate.connect(() => controller.zoom_reset());
            add_action(zoom_reset_action);

            var application = (Gtk.Application) this.application;
            application.set_accels_for_action("win.new-doc", { "<Control>n" });
            application.set_accels_for_action("win.open-doc", { "<Control>o" });
            application.set_accels_for_action("win.save-doc", { "<Control>s" });
            application.set_accels_for_action("win.export-doc", { "F12" });
            application.set_accels_for_action("win.render-doc", { "<Control>r" });
            application.set_accels_for_action("win.active-tool('select')", { "<Alt>1" });
            application.set_accels_for_action("win.active-tool('wall')", { "<Alt>2" });
            application.set_accels_for_action("win.active-tool('column')", { "<Alt>3" });
            application.set_accels_for_action("win.active-tool('bulb')", { "<Alt>4" });
            application.set_accels_for_action("win.active-tool('outlet')", { "<Alt>5" });
            application.set_accels_for_action("win.active-tool('door')", { "<Alt>6" });
            application.set_accels_for_action("win.active-tool('window')", { "<Alt>7" });
            application.set_accels_for_action("win.active-tool('faucet')", { "<Alt>8" });
            application.set_accels_for_action("win.active-tool('furniture')", { "<Alt>9" });
            application.set_accels_for_action("win.zoom-in", { "<Control>plus" });
            application.set_accels_for_action("win.zoom-out", { "<Control>minus" });
            application.set_accels_for_action("win.zoom-reset", { "<Control>0" });
        }

        private void add_placeholder_action(string name)
        {
            var action = new GLib.SimpleAction(name, null);
            // TODO: implement once project files exist.
            action.activate.connect(() => {
            });
            add_action(action);
        }

        // Converts an action target key into its ToolType.
        private Canvas.ToolType tool_type_from_key(string key)
        {
            switch (key) {
            case "wall": return Canvas.ToolType.WALL;
            case "column": return Canvas.ToolType.COLUMN;
            case "bulb": return Canvas.ToolType.BULB;
            case "outlet": return Canvas.ToolType.OUTLET;
            case "door": return Canvas.ToolType.DOOR;
            case "window": return Canvas.ToolType.WINDOW;
            case "faucet": return Canvas.ToolType.FAUCET;
            case "furniture": return Canvas.ToolType.FURNITURE;
            default: return Canvas.ToolType.SELECT;
            }
        }

        // Connects canvas/controller signals to the shell widgets.
        private void connect_signals()
        {
            scene.metrics_updated.connect(update_metrics);
            controller.zoom_changed.connect((level) => {
                lbl_zoom.label = "%.0f%%".printf(level * 100.0);
            });
            controller.error_reported.connect(report);
        }

        // Shows an error message coming from a controller or validator.
        public void report(string message)
        {
            toast_overlay.add_toast(new Adw.Toast(message));
        }

        // Updates the status bar metrics, with an em dash for empty values.
        private void update_metrics(string size_px, string size_m, string area_m2)
        {
            lbl_size_px.label = size_px.length > 0 ? size_px : "—";
            lbl_size_m.label = size_m.length > 0 ? size_m : "—";
            lbl_area.label = area_m2.length > 0 ? area_m2 : "—";
        }

        // Creates the 3D viewport the first time the 3D page is shown, so a
        // session that stays in 2D never pays for a GL context. If the driver
        // cannot provide OpenGL 3.3, the view falls back to 2D with a toast.
        private void on_view_changed()
        {
            if (view_stack.visible_child_name != "view3d") {
                return;
            }

            if (viewport == null) {
                var created = new Rendering3D.Viewport3D();
                created.set_dark(color_theme.is_dark);
                created.context_failed.connect((message) => {
                    GLib.Idle.add(() => {
                        report(message);
                        view_stack.visible_child_name = "plan";
                        return GLib.Source.REMOVE;
                    });
                });
                viewport_slot.append(created);
                viewport = created;
            } else {
                viewport.queue_render();
            }
        }

        // Redraws the canvas with the new palette after a theme change.
        public void theme_changed()
        {
            scene.theme_changed();
            if (viewport != null) {
                viewport.set_dark(color_theme.is_dark);
            }
        }
    }
}
