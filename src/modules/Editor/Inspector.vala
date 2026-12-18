using Planly.Domain;

namespace Planly.Editor {

    // Right-hand properties panel. It edits the selected wall or vertex and
    // the project-level defaults, and never owns state: it reads the
    // controller and writes through its operations, which record undo.
    public class Inspector : Gtk.Box
    {

        private EditorController controller;

        private bool updating = false;

        private Adw.PreferencesGroup wall_group;
        private Adw.SpinRow length_row;
        private Adw.SpinRow angle_row;
        private Adw.SpinRow thickness_row;
        private Adw.SpinRow height_row;

        private Adw.PreferencesGroup node_group;
        private Adw.SpinRow node_x_row;
        private Adw.SpinRow node_y_row;

        private Adw.PreferencesGroup project_group;
        private Adw.SpinRow default_thickness_row;
        private Adw.SpinRow default_height_row;
        private Adw.SpinRow orientation_row;

        private Gtk.Button delete_button;

        public Inspector (EditorController controller)
        {
            this.controller = controller;
            orientation = Gtk.Orientation.VERTICAL;
            width_request = 300;

            var title = new Gtk.Label (_("Properties"));
            title.add_css_class ("heading");
            title.xalign = 0.0f;
            title.margin_start = 18;
            title.margin_end = 18;
            title.margin_top = 12;
            title.margin_bottom = 6;
            append (title);

            var content = new Gtk.Box (Gtk.Orientation.VERTICAL, 18);
            content.margin_start = 12;
            content.margin_end = 12;
            content.margin_top = 6;
            content.margin_bottom = 18;

            wall_group = build_wall_group ();
            node_group = build_node_group ();
            project_group = build_project_group ();

            content.append (wall_group);
            content.append (node_group);
            content.append (project_group);
            content.append (build_actions ());

            var scroller = new Gtk.ScrolledWindow ();
            scroller.vexpand = true;
            scroller.set_policy (Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC);
            scroller.set_child (content);
            append (scroller);

            controller.selection_changed.connect (refresh);
            controller.changed.connect (refresh);
            refresh ();
        }

        private Adw.PreferencesGroup build_wall_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Wall");

            length_row = new Adw.SpinRow.with_range (0.01, 100.0, 0.05);
            length_row.title = _("Length");
            length_row.digits = 2;
            length_row.notify["value"].connect (on_length_changed);
            group.add (length_row);

            angle_row = new Adw.SpinRow.with_range (0.0, 360.0, 15.0);
            angle_row.title = _("Angle");
            angle_row.digits = 1;
            angle_row.wrap = true;
            angle_row.notify["value"].connect (on_angle_changed);
            group.add (angle_row);

            thickness_row = new Adw.SpinRow.with_range (0.1, 200.0, 0.5);
            thickness_row.title = _("Thickness");
            thickness_row.digits = 2;
            thickness_row.notify["value"].connect (on_thickness_changed);
            group.add (thickness_row);

            height_row = new Adw.SpinRow.with_range (0.1, 20.0, 0.05);
            height_row.title = _("Height");
            height_row.digits = 2;
            height_row.notify["value"].connect (on_height_changed);
            group.add (height_row);

            return group;
        }

        private Adw.PreferencesGroup build_node_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Vertex");

            node_x_row = new Adw.SpinRow.with_range (-1000.0, 1000.0, 0.01);
            node_x_row.title = _("X");
            node_x_row.digits = 2;
            node_x_row.notify["value"].connect (on_node_position_changed);
            group.add (node_x_row);

            node_y_row = new Adw.SpinRow.with_range (-1000.0, 1000.0, 0.01);
            node_y_row.title = _("Y");
            node_y_row.digits = 2;
            node_y_row.notify["value"].connect (on_node_position_changed);
            group.add (node_y_row);

            return group;
        }

        private Adw.PreferencesGroup build_project_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Project");

            default_thickness_row = new Adw.SpinRow.with_range (0.1, 200.0, 0.5);
            default_thickness_row.title = _("Default thickness");
            default_thickness_row.digits = 2;
            default_thickness_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_default_thickness (
                    controller.units.thickness_from_display (default_thickness_row.value));
            });
            group.add (default_thickness_row);

            default_height_row = new Adw.SpinRow.with_range (0.1, 20.0, 0.05);
            default_height_row.title = _("Default height");
            default_height_row.digits = 2;
            default_height_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_default_height (
                    controller.units.length_from_display (default_height_row.value));
            });
            group.add (default_height_row);

            orientation_row = new Adw.SpinRow.with_range (0.0, 360.0, 15.0);
            orientation_row.title = _("Orientation");
            orientation_row.subtitle = _("Bearing of the top of the plan");
            orientation_row.digits = 1;
            orientation_row.wrap = true;
            orientation_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_orientation (orientation_row.value);
            });
            group.add (orientation_row);

            return group;
        }

        private Adw.PreferencesGroup build_actions ()
        {
            var group = new Adw.PreferencesGroup ();
            delete_button = new Gtk.Button.with_label (_("Delete selection"));
            delete_button.add_css_class ("destructive-action");
            delete_button.halign = Gtk.Align.CENTER;
            delete_button.clicked.connect (() => {
                controller.delete_selection ();
            });
            group.add (delete_button);
            return group;
        }

        // ---- Row handlers ---------------------------------------------------

        private void on_length_changed ()
        {
            if (updating || controller.selected_wall == null) {
                return;
            }
            controller.set_wall_length (controller.selected_wall,
                controller.units.length_from_display (length_row.value));
        }

        private void on_angle_changed ()
        {
            if (updating || controller.selected_wall == null) {
                return;
            }
            controller.set_wall_angle (controller.selected_wall, angle_row.value);
        }

        private void on_thickness_changed ()
        {
            if (updating || controller.selected_wall == null) {
                return;
            }
            controller.set_wall_thickness (controller.selected_wall,
                controller.units.thickness_from_display (thickness_row.value));
        }

        private void on_height_changed ()
        {
            if (updating || controller.selected_wall == null) {
                return;
            }
            controller.set_wall_height (controller.selected_wall,
                controller.units.length_from_display (height_row.value));
        }

        private void on_node_position_changed ()
        {
            if (updating || controller.selected_node == null) {
                return;
            }
            var units = controller.units;
            controller.begin_edit ();
            controller.move_node (controller.selected_node,
                units.length_from_display (node_x_row.value),
                units.length_from_display (node_y_row.value));
            controller.finish_edit ();
        }

        // ---- Synchronisation ------------------------------------------------

        public void refresh ()
        {
            updating = true;
            var units = controller.units;
            var wall = controller.selected_wall;
            var node = controller.selected_node;

            wall_group.visible = wall != null;
            node_group.visible = node != null;
            delete_button.sensitive = wall != null || node != null;

            if (wall != null) {
                length_row.subtitle = units.length_suffix ();
                length_row.value = units.display_length (wall.length);

                angle_row.subtitle = "°";
                angle_row.value = wall.angle_degrees;

                thickness_row.subtitle = units.thickness_suffix ();
                thickness_row.value = units.display_thickness (wall.thickness);

                height_row.subtitle = units.length_suffix ();
                height_row.value = units.display_length (wall.height);
            }

            if (node != null) {
                node_x_row.subtitle = units.length_suffix ();
                node_x_row.value = units.display_length (node.x);
                node_y_row.subtitle = units.length_suffix ();
                node_y_row.value = units.display_length (node.y);
            }

            default_thickness_row.subtitle = units.thickness_suffix ();
            default_thickness_row.value = units.display_thickness (
                controller.plan.default_thickness);
            default_height_row.subtitle = units.length_suffix ();
            default_height_row.value = units.display_length (
                controller.plan.default_height);
            orientation_row.value = controller.plan.orientation_degrees;

            updating = false;
        }
    }
}
