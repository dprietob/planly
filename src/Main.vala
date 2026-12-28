namespace Planly {

    public class Application : Adw.Application
    {

        private Settings settings;
        private Editor.ColorTheme? color_theme = null;
        private Editor.EditorController? editor_controller = null;

        public Application()
        {
            Object(
                application_id: Config.APP_ID,
                flags: ApplicationFlags.DEFAULT_FLAGS | ApplicationFlags.HANDLES_OPEN
                );
        }

        construct
        {
            settings = new Settings(Config.APP_ID);
            register_actions();
        }

        protected override void startup()
        {
            base.startup();
            // Adw.Application installs app.shortcuts with Ctrl+? when the
            // shortcuts dialog resource is present; F1 is a second accelerator
            // for the same action.
            set_accels_for_action("app.shortcuts", { "F1", "<Control>question" });
            set_accels_for_action("app.about", { "<Control>comma" });
            // Make the bundled application icon resolvable by name, both when
            // installed and when running from the build tree.
            Gtk.IconTheme.get_for_display(Gdk.Display.get_default())
            .add_resource_path("/io/github/dprietob/planly/icons");
            // Applied here, not in construct: the style manager needs GTK/Adw
            // to be initialized first.
            bind_color_scheme();
            // Following the system means reacting to the system switching
            // between light and dark while the app is open.
            Adw.StyleManager.get_default().notify["dark"].connect(() => {
                if (settings.get_string("color-scheme") == "system") {
                    apply_color_scheme("system");
                }
            });
        }

        protected override void activate()
        {
            if (active_window != null) {
                active_window.present();
                return;
            }

            color_theme = new Editor.ColorTheme();
            color_theme.load();
            apply_color_scheme(settings.get_string("color-scheme"));

            var unit_system = settings.get_string("unit-system") == "imperial"
                ? Editor.UnitSystem.IMPERIAL : Editor.UnitSystem.METRIC;
            editor_controller = new Editor.EditorController(unit_system);

            var window = new Window(this, editor_controller, color_theme);
            window.present();
        }

        // Handles files passed on the command line or through the desktop
        // association: focus the existing window and open the first project.
        public override void open(File[] files, string hint)
        {
            activate();
            if (files.length > 0 && active_window is Window) {
                string? path = files[0].get_path();
                if (path != null) {
                    ((Window) active_window).request_open_file(path);
                }
            }
        }

        // Registers the application-wide actions and their accelerators.
        private void register_actions()
        {
            var quit_action = new SimpleAction("quit", null);
            quit_action.activate.connect(() => {
                if (active_window != null) {
                    active_window.close();
                } else {
                    quit();
                }
            });
            add_action(quit_action);
            set_accels_for_action("app.quit", { "<Control>q" });

            // Stateful actions backed by GSettings, so the choices persist.
            add_action(settings.create_action("color-scheme"));
            add_action(settings.create_action("unit-system"));

            var about_action = new SimpleAction("about", null);
            about_action.activate.connect(show_about);
            add_action(about_action);
        }

        // Shows the about dialog with version, author and license information.
        private void show_about()
        {
            var about = new Adw.AboutDialog() {
                application_name = "Planly",
                application_icon = Config.APP_ID,
                developer_name = "Daniel Prieto",
                version = Config.VERSION,
                license_type = Gtk.License.GPL_3_0,
                copyright = "© 2026 Daniel Prieto"
            };
            about.present(active_window);
        }

        // Applies the saved color scheme on startup and whenever it changes.
        private void bind_color_scheme()
        {
            apply_color_scheme(settings.get_string("color-scheme"));
            settings.changed["color-scheme"].connect(() => {
                apply_color_scheme(settings.get_string("color-scheme"));
            });
        }

        // Applies the chosen color scheme to Adwaita and to the drawing
        // palette: follow the system, force light or force dark.
        private void apply_color_scheme(string scheme)
        {
            var style_manager = Adw.StyleManager.get_default();
            switch (scheme) {
            case "light":
                style_manager.color_scheme = Adw.ColorScheme.FORCE_LIGHT;
                break;
            case "dark":
                style_manager.color_scheme = Adw.ColorScheme.FORCE_DARK;
                break;
            default:
                style_manager.color_scheme = Adw.ColorScheme.DEFAULT;
                break;
            }

            if (color_theme != null) {
                bool use_dark = scheme == "dark"
                    || (scheme != "light" && style_manager.dark);
                bool palette_changed = color_theme.is_dark != use_dark;
                color_theme.set_dark_mode(use_dark);
                if (palette_changed && active_window is Window) {
                    ((Window) active_window).theme_changed();
                }
            }
        }
    }
}

// Returns the directory of the running executable, or null if it cannot be
// resolved.
string? executable_directory()
{
    try {
        return Path.get_dirname(FileUtils.read_link("/proc/self/exe"));
    } catch (FileError error) {
        return null;
    }
}

// When running from the build tree the compiled GSettings schema sits next to
// the executable in data/; point GSettings there so the app works uninstalled.
// Installed runs find the schema in the system directory and skip this.
void use_local_schemas_if_present()
{
    var directory = executable_directory();
    if (directory == null) {
        return;
    }

    var schema_directory = Path.build_filename(directory, "data");
    if (FileUtils.test(Path.build_filename(schema_directory, "gschemas.compiled"), FileTest.EXISTS)) {
        Environment.set_variable("GSETTINGS_SCHEMA_DIR", schema_directory, true);
    }
}

// Resolves the message-catalog directory: the build tree's po/ when running
// uninstalled, otherwise the installed locale directory.
string locale_directory()
{
    var directory = executable_directory();
    if (directory != null) {
        var local_locale = Path.build_filename(directory, "po");
        if (FileUtils.test(local_locale, FileTest.IS_DIR)) {
            return local_locale;
        }
    }
    return Config.LOCALEDIR;
}

int main(string[] arguments)
{
    use_local_schemas_if_present();

    Intl.setlocale(LocaleCategory.ALL, "");
    Intl.bindtextdomain(Config.GETTEXT_PACKAGE, locale_directory());
    Intl.bind_textdomain_codeset(Config.GETTEXT_PACKAGE, "UTF-8");
    Intl.textdomain(Config.GETTEXT_PACKAGE);

    var application = new Planly.Application();
    return application.run(arguments);
}
