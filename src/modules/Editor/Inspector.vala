using Planly.Domain;

namespace Planly.Editor {

    // Right-hand properties panel. It edits the selected wall, vertex,
    // opening, column or furniture piece plus the project-level defaults,
    // and never owns state: it reads the controller and writes through its
    // operations, which record undo. It also shows the validation warnings
    // and the live cost estimate.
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

        private Adw.PreferencesGroup opening_group;
        private Adw.ComboRow opening_model_row;
        private Gtk.Button opening_import_model_button;
        private Adw.SpinRow opening_offset_row;
        private Adw.SpinRow opening_width_row;
        private Adw.SpinRow opening_height_row;
        private Adw.SpinRow opening_sill_row;

        private Adw.PreferencesGroup column_group;
        private Adw.SpinRow column_x_row;
        private Adw.SpinRow column_y_row;
        private Adw.SpinRow column_width_row;
        private Adw.SpinRow column_depth_row;
        private Adw.SpinRow column_height_row;

        private Adw.PreferencesGroup furniture_tool_group;
        private Adw.ComboRow furniture_kind_row;
        private Adw.ComboRow furniture_model_tool_row;
        private Adw.SwitchRow auto_fit_row;

        private Adw.PreferencesGroup installation_point_tool_group;
        private Adw.ComboRow installation_point_kind_row;
        private Adw.PreferencesGroup installation_route_tool_group;
        private Adw.ComboRow installation_route_system_row;

        private Adw.PreferencesGroup installation_point_group;
        private Adw.ActionRow installation_point_kind_row_info;
        private Adw.ComboRow installation_point_model_row;
        private Gtk.Button installation_point_import_model_button;
        private Adw.ComboRow installation_point_mount_row;
        private Adw.SpinRow installation_point_x_row;
        private Adw.SpinRow installation_point_y_row;
        private Adw.SpinRow installation_point_height_row;
        private Adw.SpinRow installation_point_price_row;

        private Adw.PreferencesGroup installation_route_group;
        private Adw.ActionRow installation_route_system_row_info;
        private Adw.ActionRow installation_route_length_row;
        private Adw.SpinRow installation_route_radius_row;
        private Adw.SpinRow installation_route_price_row;
        private Adw.ActionRow installation_route_total_row;
        private Gtk.Label installation_route_total_value;

        private Adw.PreferencesGroup furniture_group;
        private Adw.ActionRow furniture_type_row;
        private Adw.ComboRow furniture_model_row;
        private Adw.SpinRow furniture_x_row;
        private Adw.SpinRow furniture_y_row;
        private Adw.SpinRow furniture_width_row;
        private Adw.SpinRow furniture_depth_row;
        private Adw.SpinRow furniture_rotation_row;
        private Adw.SpinRow furniture_price_row;
        private Gtk.Button fit_wall_button;

        private Adw.PreferencesGroup warnings_group;
        private GLib.GenericArray<Gtk.Widget> warning_rows =
            new GLib.GenericArray<Gtk.Widget> ();
        private Adw.PreferencesGroup installation_warnings_group;
        private GLib.GenericArray<Gtk.Widget> installation_warning_rows =
            new GLib.GenericArray<Gtk.Widget> ();

        private Adw.PreferencesGroup project_group;
        private Adw.EntryRow title_row;
        private Adw.SpinRow default_thickness_row;
        private Adw.SpinRow default_height_row;
        private Adw.SpinRow orientation_row;
        private Adw.ComboRow orientation_choice_row;
        private Adw.SpinRow sun_hour_row;
        private Adw.SpinRow floor_price_row;
        private Adw.SpinRow wall_price_row;
        private Adw.ComboRow floor_material_row;
        private Adw.ComboRow wall_material_row;
        private Adw.SwitchRow skirting_enabled_row;
        private Adw.ComboRow skirting_material_row;
        private Adw.SpinRow skirting_height_row;
        private Adw.SpinRow skirting_price_row;
        private Adw.SwitchRow crown_enabled_row;
        private Adw.ComboRow crown_material_row;
        private Adw.SpinRow crown_height_row;
        private Adw.SpinRow crown_price_row;

        private string furniture_tool_model_signature = "";
        private string furniture_model_signature = "";
        private string opening_model_signature = "";
        private string installation_point_model_signature = "";
        private string floor_finish_signature = "";
        private string wall_finish_signature = "";
        private string skirting_finish_signature = "";
        private string crown_finish_signature = "";

        public signal void import_model_requested (ModelCategory category);
        public signal void import_finish_requested (FinishCategory category);

        private Adw.PreferencesGroup cost_group;
        private Adw.ActionRow cost_furniture_row;
        private Gtk.Label cost_furniture_value;
        private Adw.ActionRow cost_floor_row;
        private Gtk.Label cost_floor_value;
        private Adw.ActionRow cost_wall_row;
        private Gtk.Label cost_wall_value;
        private Adw.ActionRow cost_skirting_row;
        private Gtk.Label cost_skirting_value;
        private Adw.ActionRow cost_crown_row;
        private Gtk.Label cost_crown_value;
        private Adw.ActionRow cost_installation_row;
        private Gtk.Label cost_installation_value;
        private Adw.ActionRow cost_total_row;
        private Gtk.Label cost_total_value;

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
            opening_group = build_opening_group ();
            column_group = build_column_group ();
            furniture_group = build_furniture_group ();
            furniture_tool_group = build_furniture_tool_group ();
            installation_point_tool_group = build_installation_point_tool_group ();
            installation_route_tool_group = build_installation_route_tool_group ();
            installation_point_group = build_installation_point_group ();
            installation_route_group = build_installation_route_group ();
            warnings_group = new Adw.PreferencesGroup ();
            warnings_group.title = _("Warnings");
            installation_warnings_group = new Adw.PreferencesGroup ();
            installation_warnings_group.title = _("Installation warnings");
            project_group = build_project_group ();
            cost_group = build_cost_group ();

            content.append (furniture_tool_group);
            content.append (installation_point_tool_group);
            content.append (installation_route_tool_group);
            content.append (wall_group);
            content.append (node_group);
            content.append (opening_group);
            content.append (column_group);
            content.append (furniture_group);
            content.append (installation_point_group);
            content.append (installation_route_group);
            content.append (warnings_group);
            content.append (installation_warnings_group);
            content.append (project_group);
            content.append (cost_group);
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

        private Adw.PreferencesGroup build_opening_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Opening");

            opening_model_row = new Adw.ComboRow ();
            opening_model_row.title = _("Model");
            opening_model_row.notify["selected"].connect (() => {
                if (updating || controller.selected_opening == null) {
                    return;
                }
                var opening = controller.selected_opening;
                var models = controller.plan.models_for_category (
                    ModelDefinition.category_for_opening (opening.kind));
                uint selected = opening_model_row.selected;
                if (selected >= 1 && selected <= models.length) {
                    controller.set_opening_model (opening,
                        models[selected - 1].hash);
                } else {
                    controller.set_opening_model (opening, "");
                }
            });
            group.add (opening_model_row);

            opening_import_model_button = new Gtk.Button.with_label (
                _("Import model…"));
            opening_import_model_button.halign = Gtk.Align.CENTER;
            opening_import_model_button.clicked.connect (() => {
                var opening = controller.selected_opening;
                import_model_requested (
                    opening != null
                        ? ModelDefinition.category_for_opening (opening.kind)
                        : ModelCategory.WINDOW);
            });
            group.add (opening_import_model_button);

            opening_offset_row = new Adw.SpinRow.with_range (0.0, 100.0, 0.05);
            opening_offset_row.title = _("Offset");
            opening_offset_row.subtitle = _("From wall start");
            opening_offset_row.digits = 2;
            opening_offset_row.notify["value"].connect (() => {
                if (updating || controller.selected_opening == null) {
                    return;
                }
                controller.set_opening_offset (controller.selected_opening,
                    controller.units.length_from_display (opening_offset_row.value));
            });
            group.add (opening_offset_row);

            opening_width_row = new Adw.SpinRow.with_range (0.1, 20.0, 0.05);
            opening_width_row.title = _("Width");
            opening_width_row.digits = 2;
            opening_width_row.notify["value"].connect (() => {
                if (updating || controller.selected_opening == null) {
                    return;
                }
                controller.set_opening_width (controller.selected_opening,
                    controller.units.length_from_display (opening_width_row.value));
            });
            group.add (opening_width_row);

            opening_height_row = new Adw.SpinRow.with_range (0.1, 20.0, 0.05);
            opening_height_row.title = _("Height");
            opening_height_row.digits = 2;
            opening_height_row.notify["value"].connect (() => {
                if (updating || controller.selected_opening == null) {
                    return;
                }
                controller.set_opening_height (controller.selected_opening,
                    controller.units.length_from_display (opening_height_row.value));
            });
            group.add (opening_height_row);

            opening_sill_row = new Adw.SpinRow.with_range (0.0, 20.0, 0.05);
            opening_sill_row.title = _("Sill");
            opening_sill_row.digits = 2;
            opening_sill_row.notify["value"].connect (() => {
                if (updating || controller.selected_opening == null) {
                    return;
                }
                controller.set_opening_sill (controller.selected_opening,
                    controller.units.length_from_display (opening_sill_row.value));
            });
            group.add (opening_sill_row);

            return group;
        }

        private Adw.PreferencesGroup build_column_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Column");

            column_x_row = new Adw.SpinRow.with_range (-1000.0, 1000.0, 0.01);
            column_x_row.title = _("X");
            column_x_row.digits = 2;
            column_x_row.notify["value"].connect (() => {
                if (updating || controller.selected_column == null) {
                    return;
                }
                controller.set_column_x (controller.selected_column,
                    controller.units.length_from_display (column_x_row.value));
            });
            group.add (column_x_row);

            column_y_row = new Adw.SpinRow.with_range (-1000.0, 1000.0, 0.01);
            column_y_row.title = _("Y");
            column_y_row.digits = 2;
            column_y_row.notify["value"].connect (() => {
                if (updating || controller.selected_column == null) {
                    return;
                }
                controller.set_column_y (controller.selected_column,
                    controller.units.length_from_display (column_y_row.value));
            });
            group.add (column_y_row);

            column_width_row = new Adw.SpinRow.with_range (0.05, 10.0, 0.05);
            column_width_row.title = _("Width");
            column_width_row.digits = 2;
            column_width_row.notify["value"].connect (() => {
                if (updating || controller.selected_column == null) {
                    return;
                }
                controller.set_column_width (controller.selected_column,
                    controller.units.length_from_display (column_width_row.value));
            });
            group.add (column_width_row);

            column_depth_row = new Adw.SpinRow.with_range (0.05, 10.0, 0.05);
            column_depth_row.title = _("Depth");
            column_depth_row.digits = 2;
            column_depth_row.notify["value"].connect (() => {
                if (updating || controller.selected_column == null) {
                    return;
                }
                controller.set_column_depth (controller.selected_column,
                    controller.units.length_from_display (column_depth_row.value));
            });
            group.add (column_depth_row);

            column_height_row = new Adw.SpinRow.with_range (0.1, 20.0, 0.05);
            column_height_row.title = _("Height");
            column_height_row.digits = 2;
            column_height_row.notify["value"].connect (() => {
                if (updating || controller.selected_column == null) {
                    return;
                }
                controller.set_column_height (controller.selected_column,
                    controller.units.length_from_display (column_height_row.value));
            });
            group.add (column_height_row);

            return group;
        }

        private Adw.PreferencesGroup build_furniture_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Furniture");

            furniture_type_row = new Adw.ActionRow ();
            furniture_type_row.title = _("Type");
            group.add (furniture_type_row);

            furniture_model_row = new Adw.ComboRow ();
            furniture_model_row.title = _("Model");
            furniture_model_row.notify["selected"].connect (() => {
                if (updating || controller.selected_furniture == null) {
                    return;
                }
                var models = controller.plan.models_for_category (
                    ModelCategory.FURNITURE);
                uint selected = furniture_model_row.selected;
                if (selected >= 1 && selected <= models.length) {
                    controller.set_furniture_model (
                        controller.selected_furniture, models[selected - 1].hash);
                } else {
                    controller.set_furniture_model (
                        controller.selected_furniture, "");
                }
            });
            group.add (furniture_model_row);

            furniture_x_row = new Adw.SpinRow.with_range (-1000.0, 1000.0, 0.01);
            furniture_x_row.title = _("X");
            furniture_x_row.digits = 2;
            furniture_x_row.notify["value"].connect (() => {
                if (updating || controller.selected_furniture == null) {
                    return;
                }
                controller.set_furniture_x (controller.selected_furniture,
                    controller.units.length_from_display (furniture_x_row.value));
            });
            group.add (furniture_x_row);

            furniture_y_row = new Adw.SpinRow.with_range (-1000.0, 1000.0, 0.01);
            furniture_y_row.title = _("Y");
            furniture_y_row.digits = 2;
            furniture_y_row.notify["value"].connect (() => {
                if (updating || controller.selected_furniture == null) {
                    return;
                }
                controller.set_furniture_y (controller.selected_furniture,
                    controller.units.length_from_display (furniture_y_row.value));
            });
            group.add (furniture_y_row);

            furniture_width_row = new Adw.SpinRow.with_range (0.02, 20.0, 0.05);
            furniture_width_row.title = _("Width");
            furniture_width_row.digits = 2;
            furniture_width_row.notify["value"].connect (() => {
                if (updating || controller.selected_furniture == null) {
                    return;
                }
                controller.set_furniture_width (controller.selected_furniture,
                    controller.units.length_from_display (furniture_width_row.value));
            });
            group.add (furniture_width_row);

            furniture_depth_row = new Adw.SpinRow.with_range (0.02, 20.0, 0.05);
            furniture_depth_row.title = _("Depth");
            furniture_depth_row.digits = 2;
            furniture_depth_row.notify["value"].connect (() => {
                if (updating || controller.selected_furniture == null) {
                    return;
                }
                controller.set_furniture_depth (controller.selected_furniture,
                    controller.units.length_from_display (furniture_depth_row.value));
            });
            group.add (furniture_depth_row);

            furniture_rotation_row = new Adw.SpinRow.with_range (0.0, 360.0, 15.0);
            furniture_rotation_row.title = _("Rotation");
            furniture_rotation_row.digits = 1;
            furniture_rotation_row.wrap = true;
            furniture_rotation_row.notify["value"].connect (() => {
                if (updating || controller.selected_furniture == null) {
                    return;
                }
                controller.set_furniture_rotation (controller.selected_furniture,
                    furniture_rotation_row.value);
            });
            group.add (furniture_rotation_row);

            furniture_price_row = new Adw.SpinRow.with_range (0.0, 1000000.0, 10.0);
            furniture_price_row.title = _("Price");
            furniture_price_row.digits = 2;
            furniture_price_row.notify["value"].connect (() => {
                if (updating || controller.selected_furniture == null) {
                    return;
                }
                controller.set_furniture_price (controller.selected_furniture,
                    furniture_price_row.value);
            });
            group.add (furniture_price_row);

            fit_wall_button = new Gtk.Button.with_label (_("Fit to nearest wall"));
            fit_wall_button.halign = Gtk.Align.CENTER;
            fit_wall_button.clicked.connect (() => {
                if (controller.selected_furniture != null) {
                    controller.fit_furniture_to_nearest_wall (
                        controller.selected_furniture);
                }
            });
            group.add (fit_wall_button);

            return group;
        }

        private Adw.PreferencesGroup build_furniture_tool_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("New furniture");

            furniture_kind_row = new Adw.ComboRow ();
            furniture_kind_row.title = _("Type");
            var kinds = new Gtk.StringList (null);
            kinds.append (Furniture.kind_label (FurnitureKind.RECTANGLE));
            kinds.append (Furniture.kind_label (FurnitureKind.POLYGON));
            kinds.append (Furniture.kind_label (FurnitureKind.PAINTING));
            kinds.append (Furniture.kind_label (FurnitureKind.SHELF));
            furniture_kind_row.model = kinds;
            furniture_kind_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                switch (furniture_kind_row.selected) {
                case (uint) FurnitureKind.POLYGON:
                    controller.furniture_kind = FurnitureKind.POLYGON;
                    break;
                case (uint) FurnitureKind.PAINTING:
                    controller.furniture_kind = FurnitureKind.PAINTING;
                    break;
                case (uint) FurnitureKind.SHELF:
                    controller.furniture_kind = FurnitureKind.SHELF;
                    break;
                default:
                    controller.furniture_kind = FurnitureKind.RECTANGLE;
                    break;
                }
            });
            group.add (furniture_kind_row);

            furniture_model_tool_row = new Adw.ComboRow ();
            furniture_model_tool_row.title = _("Model");
            furniture_model_tool_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                var models = controller.plan.models_for_category (
                    ModelCategory.FURNITURE);
                uint selected = furniture_model_tool_row.selected;
                if (selected >= 1 && selected <= models.length) {
                    controller.furniture_model_id = models[selected - 1].hash;
                } else {
                    controller.furniture_model_id = "";
                }
            });
            group.add (furniture_model_tool_row);

            var furniture_import_button = new Gtk.Button.with_label (
                _("Import 3D model…"));
            furniture_import_button.halign = Gtk.Align.CENTER;
            furniture_import_button.clicked.connect (() => {
                import_model_requested (ModelCategory.FURNITURE);
            });
            group.add (furniture_import_button);

            auto_fit_row = new Adw.SwitchRow ();
            auto_fit_row.title = _("Snap to walls");
            auto_fit_row.subtitle = _("Place free-standing items against the nearest wall");
            auto_fit_row.notify["active"].connect (() => {
                if (updating) {
                    return;
                }
                controller.auto_fit_furniture = auto_fit_row.active;
            });
            group.add (auto_fit_row);

            return group;
        }

        private Adw.PreferencesGroup build_installation_point_tool_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Installation points");

            installation_point_kind_row = new Adw.ComboRow ();
            installation_point_kind_row.title = _("Type");
            var kinds = new Gtk.StringList (null);
            for (int index = 0; index <= (int) InstallationPointKind.PLUMBING_FIXTURE;
                index++) {
                kinds.append (InstallationPoint.kind_label (
                    (InstallationPointKind) index));
            }
            installation_point_kind_row.model = kinds;
            installation_point_kind_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                uint selected = installation_point_kind_row.selected;
                if (selected <= (uint) InstallationPointKind.PLUMBING_FIXTURE) {
                    controller.installation_point_kind =
                        (InstallationPointKind) selected;
                }
            });
            group.add (installation_point_kind_row);

            return group;
        }

        private Adw.PreferencesGroup build_installation_route_tool_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Installation routes");
            group.description = _("Click to add waypoints, double-click or press Enter to finish.");

            installation_route_system_row = new Adw.ComboRow ();
            installation_route_system_row.title = _("System");
            var systems = new Gtk.StringList (null);
            for (int index = 0; index <= (int) InstallationSystem.DRAINAGE;
                index++) {
                systems.append (InstallationRoute.system_label (
                    (InstallationSystem) index));
            }
            installation_route_system_row.model = systems;
            installation_route_system_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                uint selected = installation_route_system_row.selected;
                if (selected <= (uint) InstallationSystem.DRAINAGE) {
                    controller.installation_route_system =
                        (InstallationSystem) selected;
                }
            });
            group.add (installation_route_system_row);

            return group;
        }

        private Adw.PreferencesGroup build_installation_point_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Installation point");

            installation_point_kind_row_info = new Adw.ActionRow ();
            installation_point_kind_row_info.title = _("Type");
            group.add (installation_point_kind_row_info);

            installation_point_model_row = new Adw.ComboRow ();
            installation_point_model_row.title = _("Model");
            installation_point_model_row.notify["selected"].connect (() => {
                if (updating || controller.selected_installation_point == null) {
                    return;
                }
                var point = controller.selected_installation_point;
                var models = controller.plan.models_for_category (
                    ModelDefinition.category_for_point (point.kind));
                uint selected = installation_point_model_row.selected;
                if (selected >= 1 && selected <= models.length) {
                    controller.set_installation_point_model (point,
                        models[selected - 1].hash);
                } else {
                    controller.set_installation_point_model (point, "");
                }
            });
            group.add (installation_point_model_row);

            installation_point_import_model_button = new Gtk.Button.with_label (
                _("Import model…"));
            installation_point_import_model_button.halign = Gtk.Align.CENTER;
            installation_point_import_model_button.clicked.connect (() => {
                var point = controller.selected_installation_point;
                import_model_requested (point != null
                    ? ModelDefinition.category_for_point (point.kind)
                    : ModelCategory.SOCKET);
            });
            group.add (installation_point_import_model_button);

            installation_point_mount_row = new Adw.ComboRow ();
            installation_point_mount_row.title = _("Mount");
            var mounts = new Gtk.StringList (null);
            mounts.append (_("Wall"));
            mounts.append (_("Ceiling"));
            mounts.append (_("Floor"));
            installation_point_mount_row.model = mounts;
            installation_point_mount_row.notify["selected"].connect (() => {
                if (updating || controller.selected_installation_point == null) {
                    return;
                }
                uint selected = installation_point_mount_row.selected;
                if (selected <= (uint) InstallationMount.FLOOR) {
                    controller.set_installation_point_mount (
                        controller.selected_installation_point,
                        (InstallationMount) selected);
                }
            });
            group.add (installation_point_mount_row);

            installation_point_x_row = new Adw.SpinRow.with_range (-1000.0, 1000.0, 0.01);
            installation_point_x_row.title = _("X");
            installation_point_x_row.digits = 2;
            installation_point_x_row.notify["value"].connect (() => {
                if (updating || controller.selected_installation_point == null) {
                    return;
                }
                var point = controller.selected_installation_point;
                controller.set_installation_point_position (point,
                    controller.units.length_from_display (
                        installation_point_x_row.value), point.y, point.height);
            });
            group.add (installation_point_x_row);

            installation_point_y_row = new Adw.SpinRow.with_range (-1000.0, 1000.0, 0.01);
            installation_point_y_row.title = _("Y");
            installation_point_y_row.digits = 2;
            installation_point_y_row.notify["value"].connect (() => {
                if (updating || controller.selected_installation_point == null) {
                    return;
                }
                var point = controller.selected_installation_point;
                controller.set_installation_point_position (point, point.x,
                    controller.units.length_from_display (
                        installation_point_y_row.value), point.height);
            });
            group.add (installation_point_y_row);

            installation_point_height_row = new Adw.SpinRow.with_range (0.0, 20.0, 0.05);
            installation_point_height_row.title = _("Height");
            installation_point_height_row.digits = 2;
            installation_point_height_row.notify["value"].connect (() => {
                if (updating || controller.selected_installation_point == null) {
                    return;
                }
                controller.set_installation_point_height (
                    controller.selected_installation_point,
                    controller.units.length_from_display (
                        installation_point_height_row.value));
            });
            group.add (installation_point_height_row);

            installation_point_price_row = new Adw.SpinRow.with_range (0.0, 1000000.0, 1.0);
            installation_point_price_row.title = _("Price");
            installation_point_price_row.digits = 2;
            installation_point_price_row.notify["value"].connect (() => {
                if (updating || controller.selected_installation_point == null) {
                    return;
                }
                controller.set_installation_point_price (
                    controller.selected_installation_point,
                    installation_point_price_row.value);
            });
            group.add (installation_point_price_row);

            return group;
        }

        private Adw.PreferencesGroup build_installation_route_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Installation route");

            installation_route_system_row_info = new Adw.ActionRow ();
            installation_route_system_row_info.title = _("System");
            group.add (installation_route_system_row_info);

            installation_route_length_row = new Adw.ActionRow ();
            installation_route_length_row.title = _("Length");
            group.add (installation_route_length_row);

            installation_route_radius_row = new Adw.SpinRow.with_range (0.3, 25.0, 0.1);
            installation_route_radius_row.title = _("Radius");
            installation_route_radius_row.digits = 2;
            installation_route_radius_row.notify["value"].connect (() => {
                if (updating || controller.selected_installation_route == null) {
                    return;
                }
                controller.set_installation_route_radius (
                    controller.selected_installation_route,
                    controller.units.thickness_from_display (
                        installation_route_radius_row.value));
            });
            group.add (installation_route_radius_row);

            installation_route_price_row = new Adw.SpinRow.with_range (0.0, 100000.0, 0.5);
            installation_route_price_row.title = _("Price");
            installation_route_price_row.digits = 2;
            installation_route_price_row.notify["value"].connect (() => {
                if (updating || controller.selected_installation_route == null) {
                    return;
                }
                controller.set_installation_route_price_per_meter (
                    controller.selected_installation_route,
                    controller.units.price_per_length_from_display (
                        installation_route_price_row.value));
            });
            group.add (installation_route_price_row);

            installation_route_total_row = new Adw.ActionRow ();
            installation_route_total_row.title = _("Route cost");
            installation_route_total_value = new Gtk.Label ("");
            installation_route_total_row.add_suffix (installation_route_total_value);
            group.add (installation_route_total_row);

            return group;
        }

        private Adw.PreferencesGroup build_project_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Project");

            title_row = new Adw.EntryRow ();
            title_row.title = _("Project title");
            title_row.show_apply_button = false;
            title_row.notify["text"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_title (title_row.text);
            });
            group.add (title_row);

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

            orientation_choice_row = new Adw.ComboRow ();
            orientation_choice_row.title = _("Plan north");
            var directions = new Gtk.StringList (null);
            directions.append (_("North (top of plan)"));
            directions.append (_("East (right of plan)"));
            directions.append (_("South (bottom of plan)"));
            directions.append (_("West (left of plan)"));
            orientation_choice_row.model = directions;
            orientation_choice_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_orientation (
                    (double) orientation_choice_row.selected * 90.0);
            });
            group.add (orientation_choice_row);

            sun_hour_row = new Adw.SpinRow.with_range (0.0, 1440.0, 15.0);
            sun_hour_row.title = _("Time of day");
            sun_hour_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_sun_hour (sun_hour_row.value / 60.0);
            });
            group.add (sun_hour_row);

            floor_price_row = new Adw.SpinRow.with_range (0.0, 100000.0, 1.0);
            floor_price_row.title = _("Floor finish price");
            floor_price_row.digits = 2;
            floor_price_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_floor_price_per_square_meter (
                    controller.units.price_per_area_from_display (
                        floor_price_row.value));
            });
            group.add (floor_price_row);

            wall_price_row = new Adw.SpinRow.with_range (0.0, 100000.0, 1.0);
            wall_price_row.title = _("Wall finish price");
            wall_price_row.digits = 2;
            wall_price_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_wall_price_per_square_meter (
                    controller.units.price_per_area_from_display (
                        wall_price_row.value));
            });
            group.add (wall_price_row);

            floor_material_row = build_material_row (FinishCategory.FLOOR,
                _("Floor material"));
            floor_material_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                var material = material_at (FinishCategory.FLOOR,
                    floor_material_row.selected);
                if (material != null) {
                    controller.set_floor_material (material.id);
                }
            });
            group.add (floor_material_row);

            wall_material_row = build_material_row (FinishCategory.WALL,
                _("Wall finish"));
            wall_material_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                var material = material_at (FinishCategory.WALL,
                    wall_material_row.selected);
                if (material != null) {
                    controller.set_wall_material (material.id);
                }
            });
            group.add (wall_material_row);

            skirting_enabled_row = new Adw.SwitchRow ();
            skirting_enabled_row.title = _("Skirting board");
            skirting_enabled_row.notify["active"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_skirting_enabled (skirting_enabled_row.active);
            });
            group.add (skirting_enabled_row);

            skirting_material_row = build_material_row (
                FinishCategory.SKIRTING, _("Skirting finish"));
            skirting_material_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                var material = material_at (FinishCategory.SKIRTING,
                    skirting_material_row.selected);
                if (material != null) {
                    controller.set_skirting_material (material.id);
                }
            });
            group.add (skirting_material_row);

            skirting_height_row = new Adw.SpinRow.with_range (0.02, 0.5, 0.01);
            skirting_height_row.title = _("Skirting height");
            skirting_height_row.digits = 2;
            skirting_height_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_skirting_height (
                    controller.units.length_from_display (
                        skirting_height_row.value));
            });
            group.add (skirting_height_row);

            skirting_price_row = new Adw.SpinRow.with_range (0.0, 100000.0, 0.5);
            skirting_price_row.title = _("Skirting price");
            skirting_price_row.digits = 2;
            skirting_price_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_skirting_price_per_meter (
                    controller.units.price_per_length_from_display (
                        skirting_price_row.value));
            });
            group.add (skirting_price_row);

            crown_enabled_row = new Adw.SwitchRow ();
            crown_enabled_row.title = _("Crown moulding");
            crown_enabled_row.notify["active"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_crown_enabled (crown_enabled_row.active);
            });
            group.add (crown_enabled_row);

            crown_material_row = build_material_row (FinishCategory.CROWN,
                _("Crown finish"));
            crown_material_row.notify["selected"].connect (() => {
                if (updating) {
                    return;
                }
                var material = material_at (FinishCategory.CROWN,
                    crown_material_row.selected);
                if (material != null) {
                    controller.set_crown_material (material.id);
                }
            });
            group.add (crown_material_row);

            crown_height_row = new Adw.SpinRow.with_range (0.02, 0.5, 0.01);
            crown_height_row.title = _("Crown height");
            crown_height_row.digits = 2;
            crown_height_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_crown_height (
                    controller.units.length_from_display (
                        crown_height_row.value));
            });
            group.add (crown_height_row);

            crown_price_row = new Adw.SpinRow.with_range (0.0, 100000.0, 0.5);
            crown_price_row.title = _("Crown price");
            crown_price_row.digits = 2;
            crown_price_row.notify["value"].connect (() => {
                if (updating) {
                    return;
                }
                controller.set_crown_price_per_meter (
                    controller.units.price_per_length_from_display (
                        crown_price_row.value));
            });
            group.add (crown_price_row);

            var import_finish_button = new Gtk.Button.with_label (
                _("Import custom finish…"));
            import_finish_button.halign = Gtk.Align.CENTER;
            import_finish_button.clicked.connect (() => {
                import_finish_requested (FinishCategory.FLOOR);
            });
            group.add (import_finish_button);

            return group;
        }

        private static uint nearest_direction (double degrees)
        {
            double normalized = WallSegment.normalize_degrees (degrees);
            return (uint) (Math.round (normalized / 90.0) % 4);
        }

        private static string format_hour (double hour)
        {
            double clamped = hour.clamp (0.0, 24.0);
            int minutes = (int) Math.round (clamped * 60.0);
            if (minutes >= 1440) {
                return "24:00";
            }
            return "%02d:%02d".printf (minutes / 60, minutes % 60);
        }

        private Adw.ComboRow build_material_row (FinishCategory category,
            string title)
        {
            var row = new Adw.ComboRow ();
            row.title = title;
            return row;
        }

        private FinishMaterial? material_at (FinishCategory category,
            uint index)
        {
            var materials = controller.plan.finishes_for_category (category);
            if (index >= materials.length) {
                return null;
            }
            return materials[index];
        }

        private uint material_index (FinishCategory category, string id)
        {
            var materials = controller.plan.finishes_for_category (category);
            for (uint index = 0; index < materials.length; index++) {
                if (materials[index].id == id) {
                    return index;
                }
            }
            return 0;
        }

        // Rebuilds a finish combo when the project gained custom finishes
        // or the unit system changed how prices are shown.
        private void sync_finish_row (Adw.ComboRow row, FinishCategory category,
            ref string signature)
        {
            var materials = controller.plan.finishes_for_category (category);
            string current = "%d;".printf ((int) controller.units.system);
            foreach (var material in materials) {
                current += material.id + "|" + material.label + ";";
            }
            if (current == signature) {
                return;
            }
            var names = new Gtk.StringList (null);
            foreach (var material in materials) {
                string label = material.label;
                if (material.price_per_unit > 0.0) {
                    if (category == FinishCategory.FLOOR
                        || category == FinishCategory.WALL) {
                        label += " · " + controller.units.format_price_per_area (
                            material.price_per_unit);
                    } else {
                        label += " · " + controller.units.format_price_per_length (
                            material.price_per_unit);
                    }
                }
                names.append (label);
            }
            row.model = names;
            signature = current;
        }

        // Rebuilds a model combo when the available models changed and
        // selects the model currently used by the edited element.
        private void sync_model_row (Adw.ComboRow row,
            ModelDefinition[] models, string selected_id, ref string signature)
        {
            string current = "";
            foreach (var model in models) {
                current += model.hash + "|" + model.name + ";";
            }
            if (current != signature) {
                var names = new Gtk.StringList (null);
                names.append (_("Default"));
                foreach (var model in models) {
                    string label = model.name;
                    if (model.price > 0.0) {
                        label += " · " + controller.units.format_price (
                            model.price);
                    }
                    names.append (label);
                }
                row.model = names;
                signature = current;
            }
            uint selected = 0;
            for (uint index = 0; index < models.length; index++) {
                if (models[index].hash == selected_id) {
                    selected = index + 1;
                    break;
                }
            }
            row.selected = selected;
        }

        private Adw.PreferencesGroup build_cost_group ()
        {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Cost estimate");

            cost_furniture_row = new Adw.ActionRow ();
            cost_furniture_row.title = _("Furniture");
            cost_furniture_value = new Gtk.Label ("");
            cost_furniture_row.add_suffix (cost_furniture_value);
            group.add (cost_furniture_row);

            cost_floor_row = new Adw.ActionRow ();
            cost_floor_row.title = _("Floor finishes");
            cost_floor_value = new Gtk.Label ("");
            cost_floor_row.add_suffix (cost_floor_value);
            group.add (cost_floor_row);

            cost_wall_row = new Adw.ActionRow ();
            cost_wall_row.title = _("Wall finishes");
            cost_wall_value = new Gtk.Label ("");
            cost_wall_row.add_suffix (cost_wall_value);
            group.add (cost_wall_row);

            cost_skirting_row = new Adw.ActionRow ();
            cost_skirting_row.title = _("Skirting");
            cost_skirting_value = new Gtk.Label ("");
            cost_skirting_row.add_suffix (cost_skirting_value);
            group.add (cost_skirting_row);

            cost_crown_row = new Adw.ActionRow ();
            cost_crown_row.title = _("Crown moulding");
            cost_crown_value = new Gtk.Label ("");
            cost_crown_row.add_suffix (cost_crown_value);
            group.add (cost_crown_row);

            cost_installation_row = new Adw.ActionRow ();
            cost_installation_row.title = _("Installations");
            cost_installation_value = new Gtk.Label ("");
            cost_installation_row.add_suffix (cost_installation_value);
            group.add (cost_installation_row);

            cost_total_row = new Adw.ActionRow ();
            cost_total_row.title = _("Estimated total");
            cost_total_row.add_css_class ("heading");
            cost_total_value = new Gtk.Label ("");
            cost_total_row.add_suffix (cost_total_value);
            group.add (cost_total_row);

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
            var opening = controller.selected_opening;
            var column = controller.selected_column;
            var furniture = controller.selected_furniture;
            var installation_point = controller.selected_installation_point;
            var installation_route = controller.selected_installation_route;

            sync_finish_row (floor_material_row, FinishCategory.FLOOR,
                ref floor_finish_signature);
            sync_finish_row (wall_material_row, FinishCategory.WALL,
                ref wall_finish_signature);
            sync_finish_row (skirting_material_row, FinishCategory.SKIRTING,
                ref skirting_finish_signature);
            sync_finish_row (crown_material_row, FinishCategory.CROWN,
                ref crown_finish_signature);

            var furniture_models = controller.plan.models_for_category (
                ModelCategory.FURNITURE);
            sync_model_row (furniture_model_tool_row, furniture_models,
                controller.furniture_model_id, ref furniture_tool_model_signature);
            if (furniture != null) {
                sync_model_row (furniture_model_row, furniture_models,
                    furniture.model_id, ref furniture_model_signature);
            }
            if (opening != null) {
                var opening_models = controller.plan.models_for_category (
                    ModelDefinition.category_for_opening (opening.kind));
                sync_model_row (opening_model_row, opening_models,
                    opening.model_id, ref opening_model_signature);
            }
            bool point_has_models = false;
            if (installation_point != null) {
                var kind = installation_point.kind;
                point_has_models = kind == InstallationPointKind.SOCKET
                    || kind == InstallationPointKind.SWITCH
                    || kind == InstallationPointKind.FAUCET;
                if (point_has_models) {
                    var point_models = controller.plan.models_for_category (
                        ModelDefinition.category_for_point (kind));
                    sync_model_row (installation_point_model_row, point_models,
                        installation_point.model_id,
                        ref installation_point_model_signature);
                }
            }
            installation_point_model_row.visible = point_has_models;
            installation_point_import_model_button.visible = point_has_models;

            wall_group.visible = wall != null;
            node_group.visible = node != null;
            opening_group.visible = opening != null;
            column_group.visible = column != null;
            furniture_group.visible = furniture != null;
            furniture_tool_group.visible = controller.tool == EditorTool.FURNITURE;
            installation_point_tool_group.visible = controller.tool
                == EditorTool.INSTALLATION_POINT;
            installation_route_tool_group.visible = controller.tool
                == EditorTool.INSTALLATION_ROUTE;
            installation_point_group.visible = installation_point != null;
            installation_route_group.visible = installation_route != null;
            delete_button.sensitive = wall != null || node != null || opening != null
                || column != null || furniture != null
                || installation_point != null || installation_route != null;
            installation_point_kind_row.selected =
                (uint) controller.installation_point_kind;
            installation_route_system_row.selected =
                (uint) controller.installation_route_system;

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

            if (opening != null) {
                opening_group.title = opening.is_door ? _("Door") : _("Window");
                opening_offset_row.subtitle = units.length_suffix ();
                opening_offset_row.value = units.display_length (opening.offset);
                opening_width_row.subtitle = units.length_suffix ();
                opening_width_row.value = units.display_length (opening.width);
                opening_height_row.subtitle = units.length_suffix ();
                opening_height_row.value = units.display_length (opening.height);
                opening_sill_row.subtitle = units.length_suffix ();
                opening_sill_row.value = units.display_length (opening.sill);
                opening_sill_row.sensitive = !opening.is_door;
            }

            if (column != null) {
                column_x_row.subtitle = units.length_suffix ();
                column_x_row.value = units.display_length (column.x);
                column_y_row.subtitle = units.length_suffix ();
                column_y_row.value = units.display_length (column.y);
                column_width_row.subtitle = units.length_suffix ();
                column_width_row.value = units.display_length (column.width);
                column_depth_row.subtitle = units.length_suffix ();
                column_depth_row.value = units.display_length (column.depth);
                column_height_row.subtitle = units.length_suffix ();
                column_height_row.value = units.display_length (column.height);
            }

            if (furniture != null) {
                furniture_type_row.subtitle = Furniture.kind_label (furniture.kind);
                furniture_x_row.subtitle = units.length_suffix ();
                furniture_x_row.value = units.display_length (furniture.x);
                furniture_y_row.subtitle = units.length_suffix ();
                furniture_y_row.value = units.display_length (furniture.y);
                furniture_width_row.subtitle = units.length_suffix ();
                furniture_width_row.value = units.display_length (furniture.width);
                furniture_depth_row.subtitle = units.length_suffix ();
                furniture_depth_row.value = units.display_length (furniture.depth);
                furniture_rotation_row.subtitle = "°";
                furniture_rotation_row.value = furniture.rotation_degrees;
                furniture_price_row.subtitle = units.price_suffix ();
                furniture_price_row.value = furniture.price;
            }

            if (installation_point != null) {
                installation_point_group.title = _("Installation point");
                installation_point_kind_row_info.subtitle =
                    InstallationPoint.kind_label (installation_point.kind);
                installation_point_mount_row.selected =
                    (uint) installation_point.mount;
                installation_point_x_row.subtitle = units.length_suffix ();
                installation_point_x_row.value = units.display_length (
                    installation_point.x);
                installation_point_y_row.subtitle = units.length_suffix ();
                installation_point_y_row.value = units.display_length (
                    installation_point.y);
                installation_point_height_row.subtitle = units.length_suffix ();
                installation_point_height_row.value = units.display_length (
                    installation_point.height);
                installation_point_price_row.subtitle = units.price_suffix ();
                installation_point_price_row.value = installation_point.price;
            }

            if (installation_route != null) {
                installation_route_system_row_info.subtitle =
                    InstallationRoute.system_label (installation_route.system);
                installation_route_length_row.subtitle =
                    units.format_length (installation_route.length ());
                installation_route_radius_row.subtitle =
                    units.thickness_suffix ();
                installation_route_radius_row.value = units.display_thickness (
                    installation_route.radius);
                installation_route_price_row.subtitle =
                    units.length_rate_suffix ();
                installation_route_price_row.value =
                    units.display_price_per_length (
                        installation_route.price_per_meter);
                installation_route_total_value.label =
                    units.format_price (installation_route.total_price);
            }

            furniture_kind_row.selected = (uint) controller.furniture_kind;
            auto_fit_row.active = controller.auto_fit_furniture;

            title_row.text = controller.plan.title;

            default_thickness_row.subtitle = units.thickness_suffix ();
            default_thickness_row.value = units.display_thickness (
                controller.plan.default_thickness);
            default_height_row.subtitle = units.length_suffix ();
            default_height_row.value = units.display_length (
                controller.plan.default_height);
            orientation_row.value = controller.plan.orientation_degrees;
            orientation_choice_row.selected = nearest_direction (
                controller.plan.orientation_degrees);
            sun_hour_row.value = Math.round (
                controller.plan.sun_hour * 60.0);
            sun_hour_row.subtitle = format_hour (controller.plan.sun_hour);

            string area_rate_suffix = "€/" + units.area_suffix ();
            floor_price_row.subtitle = area_rate_suffix;
            floor_price_row.value = units.display_price_per_area (
                controller.plan.floor_price_per_square_meter);
            wall_price_row.subtitle = area_rate_suffix;
            wall_price_row.value = units.display_price_per_area (
                controller.plan.wall_price_per_square_meter);

            floor_material_row.selected = material_index (FinishCategory.FLOOR,
                controller.plan.floor_material_id);
            wall_material_row.selected = material_index (FinishCategory.WALL,
                controller.plan.wall_material_id);

            var plan = controller.plan;
            skirting_enabled_row.active = plan.skirting_enabled;
            skirting_material_row.selected = material_index (
                FinishCategory.SKIRTING, plan.skirting_material_id);
            skirting_material_row.visible = plan.skirting_enabled;
            skirting_height_row.visible = plan.skirting_enabled;
            skirting_height_row.subtitle = units.length_suffix ();
            skirting_height_row.value = units.display_length (
                plan.skirting_height);
            skirting_price_row.visible = plan.skirting_enabled;
            skirting_price_row.subtitle = units.length_rate_suffix ();
            skirting_price_row.value = units.display_price_per_length (
                plan.skirting_price_per_meter);

            crown_enabled_row.active = plan.crown_enabled;
            crown_material_row.selected = material_index (FinishCategory.CROWN,
                plan.crown_material_id);
            crown_material_row.visible = plan.crown_enabled;
            crown_height_row.visible = plan.crown_enabled;
            crown_height_row.subtitle = units.length_suffix ();
            crown_height_row.value = units.display_length (plan.crown_height);
            crown_price_row.visible = plan.crown_enabled;
            crown_price_row.subtitle = units.length_rate_suffix ();
            crown_price_row.value = units.display_price_per_length (
                plan.crown_price_per_meter);

            update_warnings ();
            update_installation_warnings ();

            var estimate = controller.cost_estimate ();
            cost_furniture_row.subtitle = ngettext ("%d item", "%d items",
                estimate.furniture_count).printf (estimate.furniture_count);
            cost_furniture_value.label = units.format_price (estimate.furniture_total);
            cost_floor_row.subtitle = _("%s × %s").printf (
                units.format_area (estimate.floor_area),
                units.format_price_per_area (estimate.floor_unit_price));
            cost_floor_value.label = units.format_price (estimate.floor_total);
            cost_wall_row.subtitle = _("%s × %s").printf (
                units.format_area (estimate.wall_area),
                units.format_price_per_area (estimate.wall_unit_price));
            cost_wall_value.label = units.format_price (estimate.wall_total);
            cost_skirting_row.visible = controller.plan.skirting_enabled;
            cost_skirting_row.subtitle = _("%s × %s").printf (
                units.format_length (estimate.skirting_length),
                units.format_price_per_length (estimate.skirting_unit_price));
            cost_skirting_value.label = units.format_price (
                estimate.skirting_total);
            cost_crown_row.visible = controller.plan.crown_enabled;
            cost_crown_row.subtitle = _("%s × %s").printf (
                units.format_length (estimate.crown_length),
                units.format_price_per_length (estimate.crown_unit_price));
            cost_crown_value.label = units.format_price (estimate.crown_total);
            cost_installation_row.subtitle = _("%d points · %d routes").printf (
                estimate.installation_point_count,
                estimate.installation_route_count);
            cost_installation_value.label = units.format_price (
                estimate.installation_total);
            cost_total_value.label = units.format_price (estimate.total);

            updating = false;
        }

        private void update_warnings ()
        {
            while (warning_rows.length > 0) {
                warnings_group.remove (warning_rows[0]);
                warning_rows.remove_index (0);
            }

            var warnings = controller.warnings ();
            warnings_group.visible = warnings.length > 0;
            foreach (var warning in warnings) {
                var row = new Adw.ActionRow ();
                row.title = controller.warning_text (warning);
                row.title_lines = 2;
                row.add_prefix (new Gtk.Image.from_icon_name ("dialog-warning-symbolic"));
                row.activatable = true;
                uint furniture_id = warning.furniture_id;
                row.activated.connect (() => {
                    var item = controller.furniture_by_id (furniture_id);
                    if (item != null) {
                        controller.select_furniture (item);
                    }
                });
                warnings_group.add (row);
                warning_rows.add (row);
            }
        }

        private void update_installation_warnings ()
        {
            while (installation_warning_rows.length > 0) {
                installation_warnings_group.remove (
                    installation_warning_rows[0]);
                installation_warning_rows.remove_index (0);
            }

            var warnings = controller.installation_warnings ();
            installation_warnings_group.visible = warnings.length > 0;
            foreach (var warning in warnings) {
                var row = new Adw.ActionRow ();
                row.title = controller.installation_warning_text (warning);
                row.title_lines = 2;
                row.add_prefix (new Gtk.Image.from_icon_name (
                    "dialog-warning-symbolic"));
                row.activatable = true;
                uint point_id = warning.point_id;
                uint route_id = warning.route_id;
                row.activated.connect (() => {
                    if (point_id != 0) {
                        var point = controller.installation_point_by_id (point_id);
                        if (point != null) {
                            controller.select_installation_point (point);
                        }
                    } else if (route_id != 0) {
                        var route = controller.installation_route_by_id (route_id);
                        if (route != null) {
                            controller.select_installation_route (route);
                        }
                    }
                });
                installation_warnings_group.add (row);
                installation_warning_rows.add (row);
            }
        }
    }
}
