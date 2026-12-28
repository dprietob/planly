using Planly.Domain;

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
        private unowned Gtk.Label lbl_save_status;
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
        private Editor.ToolBar tool_bar;
        private Editor.Inspector inspector;
        private Rendering3D.Viewport3D? viewport = null;
        private Editor.ObjectDrag? object_drag = null;
        private Project.ProjectStore store;
        private string? current_path = null;
        private bool closing_after_confirm = false;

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
            tool_bar = new Editor.ToolBar ();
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

            inspector.import_model_requested.connect ((category) => {
                import_model_dialog.begin (category);
            });
            inspector.import_finish_requested.connect ((category) => {
                import_finish_dialog.begin ();
            });

            setup_menus ();
            register_actions ();
            connect_signals ();
            close_request.connect (on_close_request);
            load_library_assets ();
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

            var library_menu = new GLib.Menu ();
            library_menu.append_item (new GLib.MenuItem (
                _("Import 3D model…"), "win.import-model"));
            library_menu.append_item (new GLib.MenuItem (
                _("Import finish…"), "win.import-finish"));

            var settings_menu = new GLib.Menu ();
            settings_menu.append_submenu (_("Project"), project_menu);
            settings_menu.append_submenu (_("Appearance"), theme_menu);
            settings_menu.append_submenu (_("Units"), units_menu);
            settings_menu.append_submenu (_("Library"), library_menu);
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

            var preferences_action = new GLib.SimpleAction ("preferences", null);
            preferences_action.activate.connect (on_preferences_activated);
            add_action (preferences_action);

            var import_model_action = new GLib.SimpleAction ("import-model", null);
            import_model_action.activate.connect (() => {
                import_model_dialog.begin (ModelCategory.FURNITURE);
            });
            add_action (import_model_action);

            var import_finish_action = new GLib.SimpleAction ("import-finish", null);
            import_finish_action.activate.connect (() => {
                import_finish_dialog.begin ();
            });
            add_action (import_finish_action);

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
            zoom_in_action.activate.connect (() => {
                if (is_3d_view ()) {
                    if (viewport != null) {
                        viewport.zoom_in ();
                    }
                } else {
                    controller.zoom_in ();
                }
            });
            add_action (zoom_in_action);

            var zoom_out_action = new GLib.SimpleAction ("zoom-out", null);
            zoom_out_action.activate.connect (() => {
                if (is_3d_view ()) {
                    if (viewport != null) {
                        viewport.zoom_out ();
                    }
                } else {
                    controller.zoom_out ();
                }
            });
            add_action (zoom_out_action);

            var zoom_reset_action = new GLib.SimpleAction ("zoom-reset", null);
            zoom_reset_action.activate.connect (() => {
                if (is_3d_view ()) {
                    if (viewport != null) {
                        viewport.reset_view ();
                    }
                } else {
                    controller.zoom_reset ();
                }
            });
            add_action (zoom_reset_action);

            var zoom_fit_action = new GLib.SimpleAction ("zoom-fit", null);
            zoom_fit_action.activate.connect (() => {
                if (is_3d_view ()) {
                    if (viewport != null) {
                        viewport.reset_view ();
                    }
                } else {
                    controller.zoom_to_fit ();
                }
            });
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

        // Asks before discarding unsaved work when the window is closed
        // from the titlebar, the keyboard shortcut or the application quit
        // action.
        private bool on_close_request ()
        {
            if (closing_after_confirm || !controller.modified) {
                return false;
            }
            confirm_discard (_("Close Planly?"), () => {
                closing_after_confirm = true;
                close ();
            });
            return true;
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
            load_library_assets ();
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
            load_library_assets ();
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
            string save_status = controller.modified
                ? _("Unsaved changes")
                : current_path != null ? _("Saved") : _("Not saved yet");
            if (lbl_save_status.label != save_status) {
                lbl_save_status.label = save_status;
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

        // Registers the installed global asset library in the current plan
        // so imported models and finishes are selectable in every project.
        private void load_library_assets ()
        {
            var models = store.library_models ();
            var finishes = store.library_finishes ();
            if (models.length == 0 && finishes.length == 0) {
                return;
            }
            controller.register_library_assets (models, finishes);
        }

        private void on_preferences_activated ()
        {
            var dialog = new Adw.PreferencesDialog ();
            dialog.title = _("Settings");
            var page = new Adw.PreferencesPage ();
            var group = new Adw.PreferencesGroup ();
            group.title = _("General");

            var units_row = new Adw.ComboRow ();
            units_row.title = _("Measurement system");
            var units_model = new Gtk.StringList (null);
            units_model.append (_("Metric (m)"));
            units_model.append (_("Imperial (ft, in)"));
            units_row.model = units_model;
            units_row.selected = settings.get_string ("unit-system") == "imperial"
                ? 1 : 0;
            units_row.notify["selected"].connect (() => {
                if (units_row.selected > 1) {
                    return;
                }
                settings.set_string ("unit-system",
                    units_row.selected == 1 ? "imperial" : "metric");
            });
            group.add (units_row);

            var theme_row = new Adw.ComboRow ();
            theme_row.title = _("Appearance");
            var theme_model = new Gtk.StringList (null);
            theme_model.append (_("Follow system"));
            theme_model.append (_("Light"));
            theme_model.append (_("Dark"));
            theme_row.model = theme_model;
            string scheme = settings.get_string ("color-scheme");
            theme_row.selected = scheme == "light" ? 1
                : scheme == "dark" ? 2 : 0;
            theme_row.notify["selected"].connect (() => {
                switch (theme_row.selected) {
                case 1:
                    settings.set_string ("color-scheme", "light");
                    break;
                case 2:
                    settings.set_string ("color-scheme", "dark");
                    break;
                default:
                    settings.set_string ("color-scheme", "system");
                    break;
                }
            });
            group.add (theme_row);

            page.add (group);
            dialog.add (page);
            dialog.present (this);
        }

        private async void import_model_dialog (ModelCategory initial_category)
        {
            var chooser = new Gtk.FileDialog ();
            chooser.title = _("Import 3D model");
            chooser.accept_label = _("Choose");
            var filter = new Gtk.FileFilter ();
            filter.name = _("Wavefront OBJ model");
            filter.add_pattern ("*.obj");
            filter.add_pattern ("*.OBJ");
            chooser.default_filter = filter;
            try {
                var file = yield chooser.open (this, null);
                string? path = file.get_path ();
                if (path != null) {
                    show_model_import_form (path, initial_category);
                }
            } catch (GLib.Error error) {
                if (error.code != GLib.IOError.CANCELLED) {
                    report ("%s: %s".printf (_("Could not import the model"),
                        error.message));
                }
            }
        }

        private void show_model_import_form (string path,
            ModelCategory initial_category)
        {
            string base_name = Path.get_basename (path);
            if (base_name.down ().has_suffix (".obj")) {
                base_name = base_name.substring (0, base_name.length - 4);
            }

            var dialog = new Adw.Dialog ();
            dialog.title = _("Import 3D model");
            dialog.content_width = 440;
            dialog.content_height = 420;

            var outer = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
            var page = new Adw.PreferencesPage ();
            var group = new Adw.PreferencesGroup ();
            group.title = _("Model details");
            group.description = _(
                "The OBJ file and its referenced MTL files are installed in the shared library and embedded in projects that use them.");

            var name_row = new Adw.EntryRow ();
            name_row.title = _("Name");
            name_row.text = base_name;
            name_row.show_apply_button = false;
            group.add (name_row);

            var category_row = new Adw.ComboRow ();
            category_row.title = _("Category");
            var categories = new Gtk.StringList (null);
            for (int index = 0; index <= (int) ModelCategory.DOOR; index++) {
                categories.append (ModelDefinition.category_label (
                    (ModelCategory) index));
            }
            category_row.model = categories;
            category_row.selected = (uint) initial_category
                <= (uint) ModelCategory.DOOR ? (uint) initial_category : 0;
            group.add (category_row);

            var price_row = new Adw.SpinRow.with_range (0.0, 1000000.0, 1.0);
            price_row.title = _("Price");
            price_row.subtitle = controller.units.price_suffix ();
            price_row.digits = 2;
            group.add (price_row);

            page.add (group);
            outer.append (page);

            var footer = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 12);
            footer.halign = Gtk.Align.END;
            footer.margin_start = 18;
            footer.margin_end = 18;
            footer.margin_top = 12;
            footer.margin_bottom = 18;
            var cancel_button = new Gtk.Button.with_label (_("Cancel"));
            cancel_button.clicked.connect (() => dialog.close ());
            footer.append (cancel_button);
            var import_button = new Gtk.Button.with_label (_("Import"));
            import_button.add_css_class ("suggested-action");
            import_button.clicked.connect (() => {
                string chosen_name = name_row.text.strip ();
                if (chosen_name.length == 0) {
                    chosen_name = base_name;
                }
                uint selected_category = category_row.selected;
                if (selected_category > (uint) ModelCategory.DOOR) {
                    selected_category = 0;
                }
                string? error = null;
                ModelDefinition? model = null;
                if (!store.import_model (path, chosen_name,
                    (ModelCategory) selected_category, price_row.value,
                    out model, out error) || model == null) {
                    report (error ?? _("The model could not be imported."));
                    return;
                }
                controller.add_imported_model (model);
                if (model.category == ModelCategory.FURNITURE) {
                    controller.furniture_model_id = model.hash;
                } else if (controller.selected_opening != null
                    && model.category == ModelDefinition.category_for_opening (
                        controller.selected_opening.kind)) {
                    controller.set_opening_model (
                        controller.selected_opening, model.hash);
                } else if (controller.selected_installation_point != null
                    && ModelDefinition.point_accepts_model (
                        controller.selected_installation_point.kind,
                        model.category)) {
                    controller.set_installation_point_model (
                        controller.selected_installation_point, model.hash);
                }
                inspector.refresh ();
                dialog.close ();
                report (_("Imported model: %s").printf (model.name));
            });
            footer.append (import_button);
            outer.append (footer);

            dialog.child = outer;
            dialog.present (this);
        }

        private async void import_finish_dialog ()
        {
            var chooser = new Gtk.FileDialog ();
            chooser.title = _("Import finish");
            chooser.accept_label = _("Import");
            var filter = new Gtk.FileFilter ();
            filter.name = _("Planly finish");
            filter.add_pattern ("*.json");
            chooser.default_filter = filter;
            try {
                var file = yield chooser.open (this, null);
                string? path = file.get_path ();
                if (path == null) {
                    return;
                }
                string? error = null;
                FinishDefinition? finish = null;
                if (!store.import_finish (path, out finish, out error)
                    || finish == null) {
                    report (error ?? _("The finish could not be imported."));
                    return;
                }
                controller.register_library_finish (finish);
                inspector.refresh ();
                report (_("Imported finish: %s").printf (finish.name));
            } catch (GLib.Error error) {
                if (error.code != GLib.IOError.CANCELLED) {
                    report ("%s: %s".printf (_("Could not import the finish"),
                        error.message));
                }
            }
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
                if (is_3d_view () && tool == Editor.EditorTool.WALL) {
                    controller.tool = Editor.EditorTool.SELECT;
                    return;
                }
                tool_action.set_state (new GLib.Variant.string (tool_key (tool)));
                if (viewport != null) {
                    viewport.set_pick_enabled (tool != Editor.EditorTool.SELECT);
                }
            });
            controller.history_changed.connect (update_history_actions);
            controller.modified_changed.connect (update_document_title);
            controller.selection_changed.connect (update_viewport_selection);
            controller.changed.connect (update_document_title);
            controller.changed.connect (() => {
                if (viewport != null) {
                    viewport.set_plan (controller.plan);
                    viewport.set_route_draft (
                        controller.route_draft_vertices (),
                        controller.installation_route_system);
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

        private bool is_3d_view ()
        {
            return view_stack.visible_child_name == "view3d";
        }

        private void update_zoom ()
        {
            lbl_zoom.label = is_3d_view ()
                ? _("3D") : "%.0f%%".printf (controller.camera.zoom * 100.0);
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
            bool in_3d = is_3d_view ();
            tool_bar.set_3d_mode (in_3d);
            if (in_3d && controller.tool == Editor.EditorTool.WALL) {
                controller.tool = Editor.EditorTool.SELECT;
            }
            update_zoom ();
            if (!in_3d) {
                return;
            }

            if (viewport == null) {
                var created = new Rendering3D.Viewport3D ();
                created.set_dark (color_theme.is_dark);
                created.set_plan (controller.plan, true);
                created.set_route_draft (controller.route_draft_vertices (),
                    controller.installation_route_system);
                created.set_pick_enabled (
                    controller.tool != Editor.EditorTool.SELECT);
                created.surface_clicked.connect (on_viewport_surface_clicked);
                created.part_clicked.connect (on_viewport_part_clicked);
                created.part_drag_started.connect (
                    on_viewport_part_drag_started);
                created.part_dragged.connect (on_viewport_part_dragged);
                created.part_drag_ended.connect (on_viewport_part_drag_ended);
                created.selection_cleared.connect (() => {
                    controller.clear_selection ();
                });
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
                update_viewport_selection ();
            } else {
                viewport.queue_render ();
            }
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
            } else {
                controller.place_at (x, y);
            }
        }

        // Selects the corresponding plan object when clicking a solid in
        // the 3D view; the inspector then edits position, size and rotation.
        private void on_viewport_part_clicked(
            Rendering3D.ScenePartKind kind, uint source_id)
        {
            select_scene_part (kind, source_id);
        }

        private void select_scene_part (Rendering3D.ScenePartKind kind,
            uint source_id)
        {
            switch (kind) {
            case Rendering3D.ScenePartKind.WALL:
                controller.select_wall (controller.plan.wall_by_id (source_id));
                break;
            case Rendering3D.ScenePartKind.DOOR:
            case Rendering3D.ScenePartKind.WINDOW:
                controller.select_opening (
                    controller.plan.opening_by_id (source_id));
                break;
            case Rendering3D.ScenePartKind.COLUMN:
                controller.select_column (
                    controller.plan.column_by_id (source_id));
                break;
            case Rendering3D.ScenePartKind.FURNITURE:
                controller.select_furniture (controller.furniture_by_id (source_id));
                break;
            case Rendering3D.ScenePartKind.INSTALLATION_POINT:
                controller.select_installation_point (
                    controller.installation_point_by_id (source_id));
                break;
            case Rendering3D.ScenePartKind.INSTALLATION_ROUTE:
                controller.select_installation_route (
                    controller.installation_route_by_id (source_id));
                break;
            default:
                break;
            }
        }

        private static Editor.ObjectDragKind drag_kind_for (
            Rendering3D.ScenePartKind kind)
        {
            switch (kind) {
            case Rendering3D.ScenePartKind.DOOR:
            case Rendering3D.ScenePartKind.WINDOW:
                return Editor.ObjectDragKind.OPENING;
            case Rendering3D.ScenePartKind.COLUMN:
                return Editor.ObjectDragKind.COLUMN;
            case Rendering3D.ScenePartKind.FURNITURE:
                return Editor.ObjectDragKind.FURNITURE;
            case Rendering3D.ScenePartKind.INSTALLATION_POINT:
                return Editor.ObjectDragKind.INSTALLATION_POINT;
            default:
                return Editor.ObjectDragKind.NONE;
            }
        }

        // Pressing a 3D object selects it and starts a single undoable drag
        // transaction; the viewport streams the pointer ray while dragging.
        private void on_viewport_part_drag_started (
            Rendering3D.ScenePartKind kind, uint source_id,
            Geometry.Ray ray, bool shift, bool control)
        {
            select_scene_part (kind, source_id);
            var drag_kind = drag_kind_for (kind);
            if (drag_kind == Editor.ObjectDragKind.NONE) {
                return;
            }
            var drag_mode = Editor.ObjectDrag.mode_for (drag_kind, shift,
                control);
            controller.begin_edit ();
            object_drag = new Editor.ObjectDrag (controller);
            if (!object_drag.begin (drag_kind, source_id, ray, drag_mode)) {
                object_drag = null;
                controller.finish_edit ();
            }
        }

        private void on_viewport_part_dragged (Geometry.Ray ray)
        {
            if (object_drag != null) {
                object_drag.drag_to (ray);
            }
        }

        private void on_viewport_part_drag_ended ()
        {
            if (object_drag == null) {
                return;
            }
            object_drag.end ();
            object_drag = null;
            controller.finish_edit ();
        }

        // Mirrors the controller selection into the 3D scene so the selected
        // object is highlighted regardless of whether it was picked in 2D
        // or in 3D.
        private void update_viewport_selection ()
        {
            if (viewport == null) {
                return;
            }
            Rendering3D.ScenePartKind kind = Rendering3D.ScenePartKind.FLOOR;
            uint source_id = 0;
            bool active = true;
            if (controller.selected_opening != null) {
                var opening = controller.selected_opening;
                kind = opening.is_door ? Rendering3D.ScenePartKind.DOOR
                    : Rendering3D.ScenePartKind.WINDOW;
                source_id = opening.id;
            } else if (controller.selected_column != null) {
                kind = Rendering3D.ScenePartKind.COLUMN;
                source_id = controller.selected_column.id;
            } else if (controller.selected_furniture != null) {
                kind = Rendering3D.ScenePartKind.FURNITURE;
                source_id = controller.selected_furniture.id;
            } else if (controller.selected_installation_point != null) {
                kind = Rendering3D.ScenePartKind.INSTALLATION_POINT;
                source_id = controller.selected_installation_point.id;
            } else if (controller.selected_wall != null) {
                kind = Rendering3D.ScenePartKind.WALL;
                source_id = controller.selected_wall.id;
            } else if (controller.selected_installation_route != null) {
                kind = Rendering3D.ScenePartKind.INSTALLATION_ROUTE;
                source_id = controller.selected_installation_route.id;
            } else {
                active = false;
            }
            viewport.set_selection (active, kind, source_id);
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
