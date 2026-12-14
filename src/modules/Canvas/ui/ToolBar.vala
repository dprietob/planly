namespace Planly.Canvas {

    // Vertical tool palette. The buttons are declared in tool-bar.ui and
    // wired here to the shared win.active-tool radio action: activating a
    // button sets the action state, and GTK keeps the group in sync.
    [GtkTemplate(ui = "/io/github/dprietob/planly/ui/tool-bar.ui")]
    public class ToolBar : Gtk.Box
    {

        [GtkChild]
        private unowned Gtk.ToggleButton tool_select_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_wall_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_column_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_bulb_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_outlet_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_door_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_window_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_faucet_button;
        [GtkChild]
        private unowned Gtk.ToggleButton tool_furniture_button;

        construct
        {
            wire_tool_button(tool_wall_button, "wall", tool_select_button);
            wire_tool_button(tool_column_button, "column", tool_select_button);
            wire_tool_button(tool_bulb_button, "bulb", tool_select_button);
            wire_tool_button(tool_outlet_button, "outlet", tool_select_button);
            wire_tool_button(tool_door_button, "door", tool_select_button);
            wire_tool_button(tool_window_button, "window", tool_select_button);
            wire_tool_button(tool_faucet_button, "faucet", tool_select_button);
            wire_tool_button(tool_furniture_button, "furniture", tool_select_button);
            wire_tool_button(tool_select_button, "select", null);
        }

        // Connects one palette button to the active-tool action and makes
        // it part of the radio group led by group_leader (null for the leader).
        private void wire_tool_button(Gtk.ToggleButton button, string tool_key,
            Gtk.ToggleButton? group_leader)
        {
            button.action_name = "win.active-tool";
            button.set_action_target_value(new GLib.Variant.string(tool_key));
            if (group_leader != null) {
                button.group = group_leader;
            }
        }
    }
}
