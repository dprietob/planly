using Planly.Domain;

namespace PlanlyTests {

    private FloorPlan furniture_room_plan (
        out WallSegment bottom_wall)
    {
        var plan = new FloorPlan ();
        var first = plan.walls.add_node (0.0, 0.0);
        var second = plan.walls.add_node (4.0, 0.0);
        var third = plan.walls.add_node (4.0, 3.0);
        var fourth = plan.walls.add_node (0.0, 3.0);
        string? error = null;
        bottom_wall = plan.walls.add_wall (first, second, 0.12, 2.5,
            out error)[0];
        plan.walls.add_wall (second, third, 0.12, 2.5, out error);
        plan.walls.add_wall (third, fourth, 0.12, 2.5, out error);
        plan.walls.add_wall (fourth, first, 0.12, 2.5, out error);
        return plan;
    }

    public void add_furniture_tests ()
    {
        GLib.Test.add_func ("/domain/furniture_defaults_and_labels", () => {
            GLib.assert_true (Furniture.kind_requires_wall (FurnitureKind.PAINTING));
            GLib.assert_true (Furniture.kind_requires_wall (FurnitureKind.SHELF));
            GLib.assert_false (Furniture.kind_requires_wall (FurnitureKind.RECTANGLE));
            GLib.assert_false (Furniture.kind_requires_wall (FurnitureKind.POLYGON));

            var rectangle = new Furniture (FurnitureKind.RECTANGLE, 1.0, 2.0);
            GLib.assert_true (doubles_close (1.2, rectangle.width));
            GLib.assert_true (doubles_close (0.6, rectangle.depth));
            GLib.assert_false (rectangle.requires_wall);

            var polygon = new Furniture (FurnitureKind.POLYGON, 1.0, 2.0);
            GLib.assert_true (doubles_close (0.75, polygon.area));

            var painting = new Furniture (FurnitureKind.PAINTING, 1.0, 2.0);
            GLib.assert_true (painting.requires_wall);
            GLib.assert_true (doubles_close (0.8, painting.width));
            GLib.assert_true (doubles_close (0.04, painting.depth));

            var shelf = new Furniture (FurnitureKind.SHELF, 1.0, 2.0);
            GLib.assert_true (shelf.requires_wall);
            GLib.assert_true (Furniture.kind_label (FurnitureKind.RECTANGLE) == "Rectangle");
            GLib.assert_true (Furniture.kind_label (FurnitureKind.POLYGON) == "Polygon");
            GLib.assert_true (Furniture.kind_label (FurnitureKind.PAINTING) == "Painting");
            GLib.assert_true (Furniture.kind_label (FurnitureKind.SHELF) == "Shelf");
        });

        GLib.Test.add_func ("/domain/furniture_outline_rotation", () => {
            var item = new Furniture.with_dimensions (FurnitureKind.RECTANGLE,
                1.0, 1.0, 2.0, 1.0);
            GLib.assert_true (doubles_close (2.0, item.area));
            GLib.assert_true (item.contains (1.8, 1.2, 0.0));
            GLib.assert_false (item.contains (3.0, 1.0, 0.0));

            item.rotation_degrees = 90.0;
            double minimum_x;
            double minimum_y;
            double maximum_x;
            double maximum_y;
            item.bounds (out minimum_x, out minimum_y, out maximum_x, out maximum_y);
            GLib.assert_true (doubles_close (0.5, minimum_x));
            GLib.assert_true (doubles_close (1.5, maximum_x));
            GLib.assert_true (doubles_close (0.0, minimum_y));
            GLib.assert_true (doubles_close (2.0, maximum_y));
            GLib.assert_true (doubles_close (2.0, item.area));

            var back = item.back_center ();
            GLib.assert_true (doubles_close (1.5, back.x));
            GLib.assert_true (doubles_close (1.0, back.y));
        });

        GLib.Test.add_func ("/domain/floor_plan_furniture_crud", () => {
            var plan = new FloorPlan ();
            var item = plan.add_furniture (FurnitureKind.RECTANGLE, 1.0, 2.0);
            GLib.assert_cmpuint (1, GLib.CompareOperator.EQ, item.id);
            GLib.assert_cmpint (1, GLib.CompareOperator.EQ, plan.furniture_count);
            GLib.assert_true (plan.furniture_at (1.0, 2.0, 0.0) == item);

            GLib.assert_true (plan.move_furniture (item, 3.0, 4.0));
            GLib.assert_true (doubles_close (3.0, item.x));
            GLib.assert_true (doubles_close (4.0, item.y));
            GLib.assert_false (plan.move_furniture (item, 3.0, 4.0));

            GLib.assert_true (plan.resize_furniture (item, 50.0, 0.001));
            GLib.assert_true (doubles_close (Furniture.MAXIMUM_SIZE, item.width));
            GLib.assert_true (doubles_close (Furniture.MINIMUM_SIZE, item.depth));

            GLib.assert_true (plan.rotate_furniture (item, 390.0));
            GLib.assert_true (doubles_close (30.0, item.rotation_degrees));
            GLib.assert_true (plan.set_furniture_price (item, 99.5));
            GLib.assert_true (doubles_close (99.5, item.price));
            GLib.assert_true (plan.set_furniture_price (item, -5.0));
            GLib.assert_true (doubles_close (0.0, item.price));
            GLib.assert_false (plan.set_furniture_price (item, -1.0));

            GLib.assert_true (plan.remove_furniture (item));
            GLib.assert_false (plan.remove_furniture (item));
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, plan.furniture_count);
        });

        GLib.Test.add_func ("/domain/furniture_fit_to_wall_and_resize", () => {
            WallSegment bottom;
            var plan = furniture_room_plan (out bottom);
            var shelf = plan.add_furniture (FurnitureKind.SHELF, 2.0, 1.0);

            var fitted = plan.fit_furniture_to_wall (shelf, 2.0, 0.5);
            GLib.assert_true (fitted == bottom);
            GLib.assert_true (doubles_close (2.0, shelf.x));
            GLib.assert_true (doubles_close (0.12 / 2.0 + 0.25 / 2.0, shelf.y));
            GLib.assert_true (doubles_close (0.0, shelf.rotation_degrees));
            GLib.assert_true (plan.fitted_wall (shelf) == bottom);

            // Resizing the depth keeps the back face on the wall.
            double back_y = shelf.y - shelf.depth / 2.0;
            GLib.assert_true (plan.resize_furniture (shelf, shelf.width, 0.50));
            GLib.assert_true (plan.fitted_wall (shelf) == bottom);
            GLib.assert_true (doubles_close (back_y, shelf.y - shelf.depth / 2.0));
            GLib.assert_true (doubles_close (2.0, shelf.x));

            // Rotating it away detaches it from the wall.
            GLib.assert_true (plan.rotate_furniture (shelf, 45.0));
            GLib.assert_true (plan.fitted_wall (shelf) == null);
        });
        GLib.Test.add_func ("/domain/furniture_fit_opposite_side", () => {
            WallSegment bottom;
            var plan = furniture_room_plan (out bottom);
            var shelf = plan.add_furniture (FurnitureKind.SHELF, 2.0, -0.5);
            var fitted = plan.fit_furniture_to_wall (shelf, 2.0, -0.5);

            GLib.assert_true (fitted == bottom);
            GLib.assert_true (doubles_close (2.0, shelf.x, 1e-6));
            GLib.assert_true (doubles_close (-(0.12 / 2.0 + 0.25 / 2.0),
                shelf.y, 1e-6));
            GLib.assert_true (doubles_close (180.0, shelf.rotation_degrees));
            var back = shelf.back_center ();
            GLib.assert_true (doubles_close (2.0, back.x, 1e-6));
            GLib.assert_true (doubles_close (-0.06, back.y, 1e-6));
            GLib.assert_true (plan.fitted_wall (shelf) == bottom);

            // A piece wider than the wall is centred on it.
            var narrow_wall = new FloorPlan ();
            var first = narrow_wall.walls.add_node (0.0, 0.0);
            var second = narrow_wall.walls.add_node (0.5, 0.0);
            string? error = null;
            var short_wall = narrow_wall.walls.add_wall (first, second, 0.1, 2.5,
                out error)[0];
            var wide = narrow_wall.add_furniture (FurnitureKind.RECTANGLE,
                2.0, 1.0);
            GLib.assert_true (narrow_wall.fit_furniture_to_wall_on (wide,
                short_wall, 2.0, 1.0));
            GLib.assert_true (doubles_close (0.25, wide.x, 1e-6));
            GLib.assert_true (narrow_wall.fitted_wall (wide, 0.05, 10.0) == short_wall);
        });
    }
}
