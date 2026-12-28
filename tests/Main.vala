int main(string[] arguments)
{
    GLib.Test.init(ref arguments);

    PlanlyTests.add_units_tests();
    PlanlyTests.add_plan_camera_tests();
    PlanlyTests.add_color_theme_tests();
    PlanlyTests.add_editor_controller_tests();
    PlanlyTests.add_editor_feature_tests();
    PlanlyTests.add_geometry_tests();
    PlanlyTests.add_wall_geometry_tests();
    PlanlyTests.add_orbit_camera_tests();
    PlanlyTests.add_obj_model_tests();
    PlanlyTests.add_node_tests();
    PlanlyTests.add_wall_segment_tests();
    PlanlyTests.add_wall_graph_tests();
    PlanlyTests.add_room_tests();
    PlanlyTests.add_floor_plan_tests();
    PlanlyTests.add_plan_state_tests();
    PlanlyTests.add_opening_tests();
    PlanlyTests.add_column_tests();
    PlanlyTests.add_polygon_math_tests();
    PlanlyTests.add_furniture_tests();
    PlanlyTests.add_plan_validator_tests();
    PlanlyTests.add_cost_estimator_tests();
    PlanlyTests.add_editor_furniture_tests();
    PlanlyTests.add_editor_installation_tests();
    PlanlyTests.add_exporter_tests();
    PlanlyTests.add_zip_archive_tests();
    PlanlyTests.add_project_store_tests();
    PlanlyTests.add_scene_builder_tests();
    PlanlyTests.add_installation_tests();
    PlanlyTests.add_material_tests();
    PlanlyTests.add_solar_lighting_tests();
    PlanlyTests.add_model_definition_tests();
    PlanlyTests.add_finish_definition_tests();
    PlanlyTests.add_photo_export_tests();
    PlanlyTests.add_object_drag_tests();

    return GLib.Test.run();
}
