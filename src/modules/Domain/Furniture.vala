namespace Planly.Domain {

    // Kind of 2D furniture primitive. Paintings and shelves are mounted on a
    // wall and therefore require one; rectangles and polygons are free
    // standing floor shapes.
    public enum FurnitureKind
    {
        RECTANGLE = 0,
        POLYGON = 1,
        PAINTING = 2,
        SHELF = 3
    }

    // A piece of furniture represented in plan by a polygon footprint. Its
    // local frame has the back edge along negative Y, so fitting it against
    // a wall is a rotation plus a translation. Dimensions and rotation are
    // editable; the outline is always derived from them.
    public class Furniture : Object
    {

        public const double MINIMUM_SIZE = 0.02;
        public const double MAXIMUM_SIZE = 20.0;

        // Identifier assigned by the floor plan. Zero while detached.
        public uint id { get; internal set; default = 0; }

        public FurnitureKind kind { get; construct; }

        public double x { get; internal set; default = 0.0; }
        public double y { get; internal set; default = 0.0; }
        public double width { get; internal set; default = 1.2; }
        public double depth { get; internal set; default = 0.6; }
        public double rotation_degrees { get; internal set; default = 0.0; }
        public double price { get; internal set; default = 0.0; }

        // Imported or bundled 3D model rendered in place of the generic
        // primitive. Empty means a plain 2D shape extruded to a simple solid.
        // The footprint is the model's normalized top-view convex hull, cached
        // from the model catalogue so 2D picking works without the asset.
        public string model_id { get; internal set; default = ""; }
        public PlanPoint[] model_footprint { get; internal set; default = {}; }

        public Furniture (FurnitureKind kind, double x, double y)
        {
            Object (kind: kind);
            this.x = x;
            this.y = y;
            this.width = default_width (kind);
            this.depth = default_depth (kind);
        }

        public Furniture.with_dimensions (FurnitureKind kind, double x, double y,
            double width, double depth)
        {
            Object (kind: kind);
            this.x = x;
            this.y = y;
            this.width = width;
            this.depth = depth;
        }

        public bool requires_wall {
            get {
                return kind_requires_wall (kind);
            }
        }

        public static bool kind_requires_wall (FurnitureKind kind)
        {
            return kind == FurnitureKind.PAINTING || kind == FurnitureKind.SHELF;
        }

        public static double default_width (FurnitureKind kind)
        {
            switch (kind) {
            case FurnitureKind.POLYGON:
                return 1.0;
            case FurnitureKind.PAINTING:
                return 0.8;
            case FurnitureKind.SHELF:
                return 0.9;
            default:
                return 1.2;
            }
        }

        public static double default_depth (FurnitureKind kind)
        {
            switch (kind) {
            case FurnitureKind.POLYGON:
                return 1.0;
            case FurnitureKind.PAINTING:
                return 0.04;
            case FurnitureKind.SHELF:
                return 0.25;
            default:
                return 0.6;
            }
        }

        public static string kind_label (FurnitureKind kind)
        {
            switch (kind) {
            case FurnitureKind.POLYGON:
                return _("Polygon");
            case FurnitureKind.PAINTING:
                return _("Painting");
            case FurnitureKind.SHELF:
                return _("Shelf");
            default:
                return _("Rectangle");
            }
        }

        // Outline in local coordinates (centered on the origin, unrotated).
        // Rectangles, paintings and shelves share a box outline; polygons use
        // an L-shaped footprint so the primitive is visibly different from a
        // rectangle while still being described by width and depth.
        public bool has_model {
            get {
                return model_id.length > 0 && model_footprint.length >= 3;
            }
        }

        // Replaces the cached model footprint. Does not touch dimensions or
        // price, so the caller decides how a model switch affects placement.
        public void apply_model_footprint (ModelDefinition model)
        {
            if (model == null) {
                return;
            }
            PlanPoint[] copy = new PlanPoint[model.footprint.length];
            for (int index = 0; index < model.footprint.length; index++) {
                copy[index] = model.footprint[index];
            }
            model_footprint = copy;
        }

        public PlanPoint[] local_outline ()
        {
            double half_width = width / 2.0;
            double half_depth = depth / 2.0;
            if (has_model) {
                PlanPoint[] scaled = new PlanPoint[model_footprint.length];
                for (int index = 0; index < model_footprint.length; index++) {
                    scaled[index] = {
                        model_footprint[index].x * width,
                        model_footprint[index].y * depth
                    };
                }
                return scaled;
            }
            if (kind == FurnitureKind.POLYGON) {
                PlanPoint[] polygon = new PlanPoint[6];
                polygon[0] = { -half_width, -half_depth };
                polygon[1] = { half_width, -half_depth };
                polygon[2] = { half_width, 0.0 };
                polygon[3] = { 0.0, 0.0 };
                polygon[4] = { 0.0, half_depth };
                polygon[5] = { -half_width, half_depth };
                return polygon;
            }
            PlanPoint[] box = new PlanPoint[4];
            box[0] = { -half_width, -half_depth };
            box[1] = { half_width, -half_depth };
            box[2] = { half_width, half_depth };
            box[3] = { -half_width, half_depth };
            return box;
        }

        // World-space footprint after applying rotation and translation.
        public PlanPoint[] outline ()
        {
            var local = local_outline ();
            PlanPoint[] world = new PlanPoint[local.length];
            double radians = rotation_degrees * Math.PI / 180.0;
            double cosine = Math.cos (radians);
            double sine = Math.sin (radians);
            for (int index = 0; index < local.length; index++) {
                var point = local[index];
                double world_x = x + point.x * cosine - point.y * sine;
                double world_y = y + point.x * sine + point.y * cosine;
                world[index] = { world_x, world_y };
            }
            return world;
        }

        // Centre of the back face in world coordinates. Fitting to a wall
        // places this point exactly on a wall face, which is what the
        // validator uses to decide whether a painting or shelf is mounted.
        public PlanPoint back_center ()
        {
            double radians = rotation_degrees * Math.PI / 180.0;
            PlanPoint point = {
                x + Math.sin (radians) * depth / 2.0,
                y - Math.cos (radians) * depth / 2.0
            };
            return point;
        }

        // Centre of the front face in world coordinates.
        public PlanPoint front_center ()
        {
            double radians = rotation_degrees * Math.PI / 180.0;
            PlanPoint point = {
                x - Math.sin (radians) * depth / 2.0,
                y + Math.cos (radians) * depth / 2.0
            };
            return point;
        }

        public double area {
            get {
                return PolygonMath.area (outline ());
            }
        }

        public bool contains (double point_x, double point_y, double tolerance)
        {
            var outline_points = outline ();
            if (PolygonMath.contains (outline_points, point_x, point_y)) {
                return true;
            }
            if (tolerance <= 0.0) {
                return false;
            }
            return PolygonMath.distance_to_boundary (outline_points, point_x,
                point_y) <= tolerance;
        }

        public void bounds (out double minimum_x, out double minimum_y,
            out double maximum_x, out double maximum_y)
        {
            var outline_points = outline ();
            if (outline_points.length == 0) {
                minimum_x = x;
                minimum_y = y;
                maximum_x = x;
                maximum_y = y;
                return;
            }
            minimum_x = PolygonMath.bounds_min_x (outline_points);
            minimum_y = PolygonMath.bounds_min_y (outline_points);
            maximum_x = PolygonMath.bounds_max_x (outline_points);
            maximum_y = PolygonMath.bounds_max_y (outline_points);
        }
    }
}
