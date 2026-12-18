using Planly.Domain;

namespace Planly.Editor {

    // Vertical tool palette. The buttons are declared in tool-bar.ui and
    // wired here to the window actions, so the keyboard shortcuts and the
    // palette stay in sync.
    [GtkTemplate(ui = "/io/github/dprietob/planly/ui/tool-bar.ui")]
    public class ToolBar : Gtk.Box
    {

        [GtkChild]
        private unowned Gtk.ToggleButton tool_select_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_wall_button;
        [GtkChild]
        private unowned Gtk.Button zoom_fit_button;

        construct
        {
            tool_wall_button.group = tool_select_button;
            wire_tool_button (tool_select_button, "select");
            wire_tool_button (tool_wall_button, "wall");
            zoom_fit_button.action_name = "win.zoom-fit";
        }

        private void wire_tool_button (Gtk.ToggleButton button, string tool_key)
        {
            button.action_name = "win.active-tool";
            button.set_action_target_value (new GLib.Variant.string (tool_key));
        }
    }
}
