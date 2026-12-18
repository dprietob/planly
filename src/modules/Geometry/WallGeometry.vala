using Planly.Domain;

namespace Planly.Geometry {

    // An oriented rectangular solid in world space. The local X axis runs
    // along the owning wall, Y is world up and Z is the lateral axis
    // (axis_x x up), so a box can be placed on a rotated wall without
    // rebuilding its mesh for every angle.
    public class SolidBox : Object
    {

        public Vec3 center { get; private set; }
        public Vec3 axis_x { get; private set; }
        public Vec3 axis_z { get; private set; }
        public Vec3 half_extents { get; private set; }

        public SolidBox (Vec3 center, Vec3 axis_x, Vec3 axis_z, Vec3 half_extents)
        {
            this.center = center;
            this.axis_x = axis_x.normalized ();
            this.axis_z = axis_z.normalized ();
            this.half_extents = half_extents;
        }

        // World-space length along each local axis.
        public float size_x {
            get {
                return half_extents.x * 2.0f;
            }
        }

        public float size_y {
            get {
                return half_extents.y * 2.0f;
            }
        }

        public float size_z {
            get {
                return half_extents.z * 2.0f;
            }
        }

        public bool contains_point (Vec3 point, float tolerance = 0.0001f)
        {
            Vec3 relative = point.subtract (center);
            float local_x = relative.dot (axis_x);
            float local_y = relative.y;
            float local_z = relative.dot (axis_z);
            return Math.fabsf (local_x) <= half_extents.x + tolerance
                && Math.fabsf (local_y) <= half_extents.y + tolerance
                && Math.fabsf (local_z) <= half_extents.z + tolerance;
        }
    }

    // Converts the 2D wall graph into solids and triangle meshes.
    //
    // A wall with rectangular openings is decomposed into axis-aligned (in
    // wall-local space) boxes rather than subtracted with CSG: full-height
    // piers between openings, plus a sill below and a lintel above every
    // window. Doors reach the floor so they produce only the lintel. The
    // decomposition is exact for rectangular openings and keeps every face
    // flat-shaded, which is what the 3D renderer consumes.
    public class WallGeometry : Object
    {

        private const double POSITION_EPSILON = 1e-7;

        private struct LocalBox
        {
            public double along_min;
            public double along_max;
            public double height_min;
            public double height_max;
            public double lateral_min;
            public double lateral_max;

            public LocalBox (double along_min, double along_max,
                double height_min, double height_max,
                double lateral_min, double lateral_max)
            {
                this.along_min = along_min;
                this.along_max = along_max;
                this.height_min = height_min;
                this.height_max = height_max;
                this.lateral_min = lateral_min;
                this.lateral_max = lateral_max;
            }
        }

        // Boxes making up one wall with its openings cut out, in world space.
        public static SolidBox[] wall_boxes (WallSegment wall, Opening[] openings)
        {
            SolidBox[] boxes = {};
            if (wall == null) {
                return boxes;
            }
            double length = wall.length;
            double height = wall.height;
            double thickness = wall.thickness;
            if (length <= POSITION_EPSILON || height <= POSITION_EPSILON
                || thickness <= POSITION_EPSILON) {
                return boxes;
            }

            // Sort a local copy of the openings by their start offset so
            // overlapping input order cannot corrupt the sweep.
            Opening[] sorted = new Opening[openings.length];
            for (int index = 0; index < openings.length; index++) {
                sorted[index] = openings[index];
            }
            for (int index = 1; index < sorted.length; index++) {
                var opening = sorted[index];
                int position = index - 1;
                while (position >= 0
                    && sorted[position].start_offset > opening.start_offset) {
                    sorted[position + 1] = sorted[position];
                    position--;
                }
                sorted[position + 1] = opening;
            }

            double half_thickness = thickness / 2.0;
            LocalBox[] local_boxes = {};
            double cursor = 0.0;

            foreach (var opening in sorted) {
                double opening_start = opening.start_offset.clamp (0.0, length);
                double opening_end = opening.end_offset.clamp (0.0, length);
                if (opening_end <= opening_start + POSITION_EPSILON) {
                    continue;
                }
                opening_start = Math.fmax (opening_start, cursor);
                if (opening_start >= opening_end - POSITION_EPSILON) {
                    continue;
                }

                if (opening_start > cursor + POSITION_EPSILON) {
                    local_boxes += solid_box (cursor, opening_start, 0.0, height,
                        -half_thickness, half_thickness);
                }

                double sill = opening.sill.clamp (0.0, height);
                double top = opening.top.clamp (0.0, height);
                if (sill > POSITION_EPSILON) {
                    local_boxes += solid_box (opening_start, opening_end, 0.0, sill,
                        -half_thickness, half_thickness);
                }
                if (top < height - POSITION_EPSILON) {
                    local_boxes += solid_box (opening_start, opening_end, top, height,
                        -half_thickness, half_thickness);
                }
                cursor = Math.fmax (cursor, opening_end);
            }

            if (cursor < length - POSITION_EPSILON) {
                local_boxes += solid_box (cursor, length, 0.0, height,
                    -half_thickness, half_thickness);
            }

            double delta_x = wall.end.x - wall.start.x;
            double delta_y = wall.end.y - wall.start.y;
            double unit_x = delta_x / length;
            double unit_y = delta_y / length;
            // Left normal of the start-to-end direction in plan coordinates.
            double left_x = -unit_y;
            double left_y = unit_x;

            foreach (var box in local_boxes) {
                double along = (box.along_min + box.along_max) / 2.0;
                double lateral = (box.lateral_min + box.lateral_max) / 2.0;
                double center_plan_x = wall.start.x + unit_x * along + left_x * lateral;
                double center_plan_y = wall.start.y + unit_y * along + left_y * lateral;
                double center_height = (box.height_min + box.height_max) / 2.0;
                boxes += new SolidBox (
                    Vec3 ((float) center_plan_x, (float) center_height,
                        (float) center_plan_y),
                    Vec3 ((float) unit_x, 0.0f, (float) unit_y),
                    Vec3 ((float) left_x, 0.0f, (float) left_y),
                    Vec3 ((float) ((box.along_max - box.along_min) / 2.0),
                        (float) ((box.height_max - box.height_min) / 2.0),
                        (float) ((box.lateral_max - box.lateral_min) / 2.0)));
            }
            return boxes;
        }

        private static LocalBox solid_box (double along_min, double along_max,
            double height_min, double height_max, double lateral_min, double lateral_max)
        {
            return LocalBox (along_min, along_max, height_min, height_max,
                lateral_min, lateral_max);
        }

        // Box representing one free-standing column, from the floor to its
        // height, centred on the column position.
        public static SolidBox[] column_boxes (Column column)
        {
            SolidBox[] boxes = {};
            if (column == null || column.width <= POSITION_EPSILON
                || column.depth <= POSITION_EPSILON
                || column.height <= POSITION_EPSILON) {
                return boxes;
            }
            boxes += new SolidBox (
                Vec3 ((float) column.x, (float) (column.height / 2.0),
                    (float) column.y),
                Vec3 (1.0f, 0.0f, 0.0f),
                Vec3 (0.0f, 0.0f, 1.0f),
                Vec3 ((float) (column.width / 2.0),
                    (float) (column.height / 2.0),
                    (float) (column.depth / 2.0)));
            return boxes;
        }

        // Mesh of one oriented box. Every face has its own vertices and a
        // flat unit normal; face winding is counter-clockwise seen from
        // outside because (axis_x, up, axis_z) is right-handed.
        public static MeshData box_mesh (SolidBox box)
        {
            var mesh = new MeshData ();
            Vec3 center = box.center;
            Vec3 x_axis = box.axis_x.scale (box.half_extents.x);
            Vec3 y_axis = Vec3.up ().scale (box.half_extents.y);
            Vec3 z_axis = box.axis_z.scale (box.half_extents.z);

            Vec3 x0 = center.subtract (x_axis);
            Vec3 x1 = center.add (x_axis);
            Vec3 y0 = y_axis.scale (-1.0f);
            Vec3 y1 = y_axis;
            Vec3 z0 = z_axis.scale (-1.0f);
            Vec3 z1 = z_axis;

            Vec3 ux = x_axis.scale (2.0f);
            Vec3 uy = y_axis.scale (2.0f);
            Vec3 uz = z_axis.scale (2.0f);

            // Same face layout as BoxBuilder, expressed in the local frame.
            // Top (+Y)
            BoxBuilder.add_face (mesh, x0.add (y1).add (z0), uz, ux, Vec3.up ());
            // Bottom (-Y)
            BoxBuilder.add_face (mesh, x0.add (y0).add (z0), ux, uz,
                Vec3.up ().scale (-1.0f));
            // +X
            BoxBuilder.add_face (mesh, x1.add (y0).add (z0), uy, uz,
                box.axis_x);
            // -X
            BoxBuilder.add_face (mesh, x0.add (y0).add (z0), uz, uy,
                box.axis_x.scale (-1.0f));
            // +Z
            BoxBuilder.add_face (mesh, x0.add (y0).add (z1), ux, uy, box.axis_z);
            // -Z
            BoxBuilder.add_face (mesh, x0.add (y0).add (z0), uy, ux,
                box.axis_z.scale (-1.0f));

            return mesh;
        }

        // Single mesh composing every box of a wall and its openings.
        public static MeshData wall_mesh (WallSegment wall, Opening[] openings)
        {
            var mesh = new MeshData ();
            foreach (var box in wall_boxes (wall, openings)) {
                mesh.append (box_mesh (box));
            }
            return mesh;
        }

        // Single mesh for a column.
        public static MeshData column_mesh (Column column)
        {
            var mesh = new MeshData ();
            foreach (var box in column_boxes (column)) {
                mesh.append (box_mesh (box));
            }
            return mesh;
        }
    }
}
