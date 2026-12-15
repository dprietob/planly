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
  'src/modules/Canvas/models/Drawable.vala',
  'src/modules/Canvas/models/DrawMode.vala',
  'src/modules/Canvas/models/Shape.vala',
  'src/modules/Canvas/models/ToolType.vala',
  'src/modules/Canvas/models/Vertex.vala',
  'src/modules/Canvas/models/Wall.vala',
  'src/modules/Canvas/validators/WallStoreValidator.vala',
  'src/modules/Canvas/actions/AddVertexAction.vala',
  'src/modules/Canvas/actions/CloseWallAction.vala',
  'src/modules/Canvas/actions/CreateWallAction.vala',
  'src/modules/Canvas/actions/DeleteShapeAction.vala',
  'src/modules/Canvas/actions/DeleteVertexAction.vala',
  'src/modules/Canvas/actions/FinishWallAction.vala',
  'src/modules/Canvas/actions/InsertVertexAction.vala',
  'src/modules/Canvas/actions/ListShapesAction.vala',
  'src/modules/Canvas/actions/MoveBezierHandleAction.vala',
  'src/modules/Canvas/actions/MoveShapeAction.vala',
  'src/modules/Canvas/actions/MoveVertexAction.vala',
  'src/modules/Canvas/actions/RemoveLastVertexAction.vala',
  'src/modules/Canvas/actions/ResizeShapeAction.vala',
  'src/modules/Canvas/actions/RotateShapeAction.vala',
  'src/modules/Canvas/actions/ToggleBezierAction.vala',
  'src/modules/Canvas/controllers/CanvasController.vala',
  'src/modules/Canvas/services/ColorTheme.vala',
  'src/modules/Canvas/services/DrawingMath.vala',
  'src/modules/Canvas/ui/Scene.vala',
  'src/modules/Canvas/ui/ToolBar.vala',
  'src/modules/Canvas/ui/WallRenderer.vala',
  'src/modules/Geometry/Vec3.vala',
  'src/modules/Geometry/Vec2.vala',
  'src/modules/Geometry/Mat4.vala',
  'src/modules/Geometry/Ray.vala',
  'src/modules/Geometry/MeshData.vala',
  'src/modules/Geometry/BoxBuilder.vala',
  'src/modules/Rendering3D/OrbitCamera.vala',
  'src/modules/Rendering3D/ShaderProgram.vala',
  'src/modules/Rendering3D/Shaders.vala',
  'src/modules/Rendering3D/GpuMesh.vala',
  'src/modules/Rendering3D/SceneRenderer.vala',
  'src/modules/Rendering3D/Viewport3D.vala',
  'src/modules/AssetImport/ObjModel.vala',
  'src/modules/Domain/Node.vala',
  'src/modules/Domain/WallSegment.vala',
  'src/modules/Domain/Room.vala',
  'src/modules/Domain/WallGraph.vala',
  'src/modules/Domain/FloorPlan.vala',
)

planly_dependencies = [
  dependency('gtk4', version: '>= 4.21.1'),
  dependency('libadwaita-1', version: '>= 1.9'),
  dependency('epoxy'),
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
    '--vapidir=' + meson.current_source_dir() / 'src/lib',
  ],
  install: true,
)

# Tests: unit tests over models, services, validators, actions and the
# controller (no widgets), plus data/i18n coherence checks.
planly_test_sources = files(
  'src/modules/Canvas/models/Drawable.vala',
  'src/modules/Canvas/models/DrawMode.vala',
  'src/modules/Canvas/models/Shape.vala',
  'src/modules/Canvas/models/ToolType.vala',
  'src/modules/Canvas/models/Vertex.vala',
  'src/modules/Canvas/models/Wall.vala',
  'src/modules/Canvas/validators/WallStoreValidator.vala',
  'src/modules/Canvas/actions/AddVertexAction.vala',
  'src/modules/Canvas/actions/CloseWallAction.vala',
  'src/modules/Canvas/actions/CreateWallAction.vala',
  'src/modules/Canvas/actions/DeleteShapeAction.vala',
  'src/modules/Canvas/actions/DeleteVertexAction.vala',
  'src/modules/Canvas/actions/FinishWallAction.vala',
  'src/modules/Canvas/actions/InsertVertexAction.vala',
  'src/modules/Canvas/actions/ListShapesAction.vala',
  'src/modules/Canvas/actions/MoveBezierHandleAction.vala',
  'src/modules/Canvas/actions/MoveShapeAction.vala',
  'src/modules/Canvas/actions/MoveVertexAction.vala',
  'src/modules/Canvas/actions/RemoveLastVertexAction.vala',
  'src/modules/Canvas/actions/ResizeShapeAction.vala',
  'src/modules/Canvas/actions/RotateShapeAction.vala',
  'src/modules/Canvas/actions/ToggleBezierAction.vala',
  'src/modules/Canvas/controllers/CanvasController.vala',
  'src/modules/Canvas/services/ColorTheme.vala',
  'src/modules/Canvas/services/DrawingMath.vala',
  'src/modules/Geometry/Vec3.vala',
  'src/modules/Geometry/Vec2.vala',
  'src/modules/Geometry/Mat4.vala',
  'src/modules/Geometry/Ray.vala',
  'src/modules/Geometry/MeshData.vala',
  'src/modules/Geometry/BoxBuilder.vala',
  'src/modules/Rendering3D/OrbitCamera.vala',
  'src/modules/AssetImport/ObjModel.vala',
  'src/modules/Domain/Node.vala',
  'src/modules/Domain/WallSegment.vala',
  'src/modules/Domain/Room.vala',
  'src/modules/Domain/WallGraph.vala',
  'src/modules/Domain/FloorPlan.vala',
  'tests/Main.vala',
  'tests/DrawingMathTest.vala',
  'tests/WallTest.vala',
  'tests/CanvasControllerTest.vala',
  'tests/ColorThemeTest.vala',
  'tests/GeometryTest.vala',
  'tests/OrbitCameraTest.vala',
  'tests/ObjModelTest.vala',
  'tests/NodeTest.vala',
  'tests/WallSegmentTest.vala',
  'tests/WallGraphTest.vala',
  'tests/RoomTest.vala',
  'tests/FloorPlanTest.vala',
)

planly_test_executable = executable(
  'planly-tests',
  planly_test_sources,
  dependencies: planly_dependencies,
  vala_args: [
    '--target-glib=2.76',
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
