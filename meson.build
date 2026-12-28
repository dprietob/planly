project(
  'planly',
  ['vala', 'c'],
  version: '1.0.0',
  meson_version: '>= 0.62.0',
  default_options: ['warning_level=2'],
)

gnome = import('gnome')
i18n = import('i18n')

config_data = configuration_data()
config_data.set_quoted('CONFIG_APP_ID', 'io.github.dprietob.planly')
config_data.set_quoted('CONFIG_GETTEXT_PACKAGE', meson.project_name())
config_data.set_quoted('CONFIG_LOCALEDIR', get_option('prefix') / get_option('localedir'))
config_data.set_quoted('CONFIG_VERSION', meson.project_version())
configure_file(output: 'config.h', configuration: config_data)

add_project_arguments(
  '-DGETTEXT_PACKAGE="@0@"'.format(meson.project_name()),
  '-I' + meson.current_build_dir(),
  language: 'c',
)

subdir('data')
subdir('po')

planly_sources = files(
  'src/Main.vala',
  'src/Window.vala',
  'src/modules/Editor/Units.vala',
  'src/modules/Editor/PlanCamera.vala',
  'src/modules/Editor/ColorTheme.vala',
  'src/modules/Editor/EditorController.vala',
  'src/modules/Editor/PlanPainter.vala',
  'src/modules/Editor/PlanExporter.vala',
  'src/modules/Editor/ObjectDrag.vala',
  'src/modules/Editor/PlanView.vala',
  'src/modules/Editor/Inspector.vala',
  'src/modules/Editor/ToolBar.vala',
  'src/modules/Geometry/Vec3.vala',
  'src/modules/Geometry/Vec2.vala',
  'src/modules/Geometry/Mat4.vala',
  'src/modules/Geometry/Ray.vala',
  'src/modules/Geometry/MeshData.vala',
  'src/modules/Geometry/BoxBuilder.vala',
  'src/modules/Geometry/PolygonMesh.vala',
  'src/modules/Geometry/WallGeometry.vala',
  'src/modules/Rendering3D/OrbitCamera.vala',
  'src/modules/Rendering3D/SceneBuilder.vala',
  'src/modules/Rendering3D/SolarLighting.vala',
  'src/modules/Rendering3D/PhotoExport.vala',
  'src/modules/Rendering3D/ShaderProgram.vala',
  'src/modules/Rendering3D/Shaders.vala',
  'src/modules/Rendering3D/GpuMesh.vala',
  'src/modules/Rendering3D/SceneRenderer.vala',
  'src/modules/Rendering3D/Viewport3D.vala',
  'src/modules/Rendering3D/SurfacePicker.vala',
  'src/modules/Rendering3D/ScenePicker.vala',
  'src/modules/AssetImport/ObjModel.vala',
  'src/modules/Domain/Node.vala',
  'src/modules/Domain/WallSegment.vala',
  'src/modules/Domain/Room.vala',
  'src/modules/Domain/Opening.vala',
  'src/modules/Domain/Column.vala',
  'src/modules/Domain/WallGraph.vala',
  'src/modules/Domain/PolygonMath.vala',
  'src/modules/Domain/Furniture.vala',
  'src/modules/Domain/Material.vala',
  'src/modules/Domain/ModelDefinition.vala',
  'src/modules/Domain/FinishDefinition.vala',
  'src/modules/Domain/Installation.vala',
  'src/modules/Domain/FloorPlan.vala',
  'src/modules/Domain/PlanState.vala',
  'src/modules/Domain/PlanValidator.vala',
  'src/modules/Domain/InstallationValidator.vala',
  'src/modules/Domain/CostEstimator.vala',
  'src/modules/Project/ZipArchive.vala',
  'src/modules/Project/ProjectAsset.vala',
  'src/modules/Project/ProjectSerializer.vala',
  'src/modules/Project/ProjectStore.vala',
)

planly_dependencies = [
  dependency('gtk4', version: '>= 4.21.1'),
  dependency('libadwaita-1', version: '>= 1.9'),
  dependency('epoxy'),
  dependency('zlib'),
  dependency('json-glib-1.0'),
  meson.get_compiler('c').find_library('m'),
]

planly_resources = gnome.compile_resources(
  'planly-resources',
  'data/resources.gresource.xml',
  source_dir: '.',
)

executable(
  'planly',
  planly_sources + planly_resources,
  files('src/Config.vapi'),
  dependencies: planly_dependencies,
  vala_args: [
    '--target-glib=2.76',
    '--pkg=posix',
    '--vapidir=' + meson.current_source_dir() / 'src/lib',
  ],
  install: true,
)

# Tests: unit tests over models, services, validators, actions and the
# controller (no widgets), plus data/i18n coherence checks.
planly_test_sources = files(
  'src/modules/Editor/Units.vala',
  'src/modules/Editor/PlanCamera.vala',
  'src/modules/Editor/ColorTheme.vala',
  'src/modules/Editor/EditorController.vala',
  'src/modules/Editor/PlanPainter.vala',
  'src/modules/Editor/PlanExporter.vala',
  'src/modules/Editor/ObjectDrag.vala',
  'src/modules/Geometry/Vec3.vala',
  'src/modules/Geometry/Vec2.vala',
  'src/modules/Geometry/Mat4.vala',
  'src/modules/Geometry/Ray.vala',
  'src/modules/Geometry/MeshData.vala',
  'src/modules/Geometry/BoxBuilder.vala',
  'src/modules/Geometry/PolygonMesh.vala',
  'src/modules/Geometry/WallGeometry.vala',
  'src/modules/Rendering3D/OrbitCamera.vala',
  'src/modules/Rendering3D/SceneBuilder.vala',
  'src/modules/Rendering3D/SolarLighting.vala',
  'src/modules/Rendering3D/PhotoExport.vala',
  'src/modules/Rendering3D/Shaders.vala',
  'src/modules/Rendering3D/SurfacePicker.vala',
  'src/modules/Rendering3D/ScenePicker.vala',
  'src/modules/AssetImport/ObjModel.vala',
  'src/modules/Domain/Node.vala',
  'src/modules/Domain/WallSegment.vala',
  'src/modules/Domain/Room.vala',
  'src/modules/Domain/Opening.vala',
  'src/modules/Domain/Column.vala',
  'src/modules/Domain/WallGraph.vala',
  'src/modules/Domain/PolygonMath.vala',
  'src/modules/Domain/Furniture.vala',
  'src/modules/Domain/Material.vala',
  'src/modules/Domain/ModelDefinition.vala',
  'src/modules/Domain/FinishDefinition.vala',
  'src/modules/Domain/Installation.vala',
  'src/modules/Domain/FloorPlan.vala',
  'src/modules/Domain/PlanState.vala',
  'src/modules/Domain/PlanValidator.vala',
  'src/modules/Domain/InstallationValidator.vala',
  'src/modules/Domain/CostEstimator.vala',
  'src/modules/Project/ZipArchive.vala',
  'src/modules/Project/ProjectAsset.vala',
  'src/modules/Project/ProjectSerializer.vala',
  'src/modules/Project/ProjectStore.vala',
  'tests/Main.vala',
  'tests/UnitsTest.vala',
  'tests/PlanCameraTest.vala',
  'tests/ColorThemeTest.vala',
  'tests/EditorControllerTest.vala',
  'tests/PlanStateTest.vala',
  'tests/GeometryTest.vala',
  'tests/OrbitCameraTest.vala',
  'tests/ObjModelTest.vala',
  'tests/NodeTest.vala',
  'tests/WallSegmentTest.vala',
  'tests/WallGraphTest.vala',
  'tests/RoomTest.vala',
  'tests/FloorPlanTest.vala',
  'tests/OpeningTest.vala',
  'tests/ColumnTest.vala',
  'tests/WallGeometryTest.vala',
  'tests/EditorFeaturesTest.vala',
  'tests/PolygonMathTest.vala',
  'tests/FurnitureTest.vala',
  'tests/PlanValidatorTest.vala',
  'tests/CostEstimatorTest.vala',
  'tests/EditorFurnitureTest.vala',
  'tests/EditorInstallationTest.vala',
  'tests/PlanExporterTest.vala',
  'tests/ZipArchiveTest.vala',
  'tests/ProjectStoreTest.vala',
  'tests/SceneBuilderTest.vala',
  'tests/InstallationTest.vala',
  'tests/MaterialTest.vala',
  'tests/SolarLightingTest.vala',
  'tests/ModelDefinitionTest.vala',
  'tests/FinishDefinitionTest.vala',
  'tests/PhotoExportTest.vala',
  'tests/ObjectDragTest.vala',
)

planly_test_executable = executable(
  'planly-tests',
  planly_test_sources + planly_resources + files('src/Config.vapi'),
  dependencies: planly_dependencies,
  vala_args: [
    '--target-glib=2.76',
    '--pkg=posix',
    '--vapidir=' + meson.current_source_dir() / 'src/lib',
  ],
  install: false,
)

test('unit-tests', planly_test_executable)

python3 = find_program('python3')

test('validate-potfiles', python3,
  args: [
    files('tests/check_potfiles.py'),
    meson.current_source_dir(),
    meson.current_build_dir(),
  ],
  suite: 'i18n',
)

test('validate-translations', python3,
  args: [files('tests/check_translations.py'), meson.current_source_dir()],
  suite: 'i18n',
)

test('validate-metainfo-release', python3,
  args: [
    files('tests/check_metainfo.py'),
    meson.current_source_dir(),
    meson.project_version(),
  ],
  suite: 'data',
)

test('validate-gschema-keys', python3,
  args: [files('tests/check_gschema_keys.py'), meson.current_source_dir()],
  suite: 'data',
)
