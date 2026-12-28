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
        private unowned Gtk.ToggleButton tool_door_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_window_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_column_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_furniture_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_installation_point_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_installation_route_button;
        [GtkChild]
        private unowned Gtk.Button zoom_fit_button;

        construct
        {
            tool_wall_button.group = tool_select_button;
            tool_door_button.group = tool_select_button;
            tool_window_button.group = tool_select_button;
            tool_column_button.group = tool_select_button;
            tool_furniture_button.group = tool_select_button;
            tool_installation_point_button.group = tool_select_button;
            tool_installation_route_button.group = tool_select_button;
            wire_tool_button (tool_select_button, "select");
            wire_tool_button (tool_wall_button, "wall");
            wire_tool_button (tool_door_button, "door");
            wire_tool_button (tool_window_button, "window");
            wire_tool_button (tool_column_button, "column");
            wire_tool_button (tool_furniture_button, "furniture");
            wire_tool_button (tool_installation_point_button, "point");
            wire_tool_button (tool_installation_route_button, "route");
            zoom_fit_button.action_name = "win.zoom-fit";
        }

        // Wall drawing is a 2D-only interaction; the rest of the tools also
        // place items against the 3D scene under the pointer.
        public void set_3d_mode (bool in_3d)
        {
            tool_wall_button.sensitive = !in_3d;
        }

        private void wire_tool_button (Gtk.ToggleButton button, string tool_key)
        {
            button.action_name = "win.active-tool";
            button.set_action_target_value (new GLib.Variant.string (tool_key));
        }
    }
}
