namespace Planly.Domain {

    // Result of the cost estimate: furniture prices plus the area-based
    // finishes (floor and wall surfaces) and linear trims (skirting and
    // crown mouldings), priced with the project rates.
    public class CostEstimate : Object
    {

        public int furniture_count { get; private set; default = 0; }
        public double furniture_total { get; private set; default = 0.0; }
        public double floor_area { get; private set; default = 0.0; }
        public double floor_unit_price { get; private set; default = 0.0; }
        public double floor_total { get; private set; default = 0.0; }
        public double wall_area { get; private set; default = 0.0; }
        public double wall_unit_price { get; private set; default = 0.0; }
        public double wall_total { get; private set; default = 0.0; }
        public double skirting_length { get; private set; default = 0.0; }
        public double skirting_unit_price { get; private set; default = 0.0; }
        public double skirting_total { get; private set; default = 0.0; }
        public double crown_length { get; private set; default = 0.0; }
        public double crown_unit_price { get; private set; default = 0.0; }
        public double crown_total { get; private set; default = 0.0; }
        public int installation_point_count { get; private set; default = 0; }
        public double installation_points_total { get; private set; default = 0.0; }
        public int installation_route_count { get; private set; default = 0; }
        public double installation_routes_total { get; private set; default = 0.0; }
        public double installation_total { get; private set; default = 0.0; }
        public double total { get; private set; default = 0.0; }

        public CostEstimate (int furniture_count, double furniture_total,
            double floor_area, double floor_unit_price, double floor_total,
            double wall_area, double wall_unit_price, double wall_total,
            double skirting_length, double skirting_unit_price,
            double skirting_total, double crown_length,
            double crown_unit_price, double crown_total,
            int installation_point_count, double installation_points_total,
            int installation_route_count, double installation_routes_total,
            double total)
        {
            this.furniture_count = furniture_count;
            this.furniture_total = furniture_total;
            this.floor_area = floor_area;
            this.floor_unit_price = floor_unit_price;
            this.floor_total = floor_total;
            this.wall_area = wall_area;
            this.wall_unit_price = wall_unit_price;
            this.wall_total = wall_total;
            this.skirting_length = skirting_length;
            this.skirting_unit_price = skirting_unit_price;
            this.skirting_total = skirting_total;
            this.crown_length = crown_length;
            this.crown_unit_price = crown_unit_price;
            this.crown_total = crown_total;
            this.installation_point_count = installation_point_count;
            this.installation_points_total = installation_points_total;
            this.installation_route_count = installation_route_count;
            this.installation_routes_total = installation_routes_total;
            this.installation_total = installation_points_total
                + installation_routes_total;
            this.total = total;
        }
    }

    // Adds up the renovation estimate from the plan contents. The service is
    // pure: given a plan it returns a new estimate and never mutates anything.
    public class CostEstimator : Object
    {

        public static CostEstimate estimate (FloorPlan plan)
        {
            if (plan == null) {
                return new CostEstimate (0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0, 0.0, 0, 0.0, 0.0);
            }

            int furniture_count = 0;
            double furniture_total = 0.0;
            foreach (var item in plan.furniture ()) {
                furniture_count++;
                furniture_total += item.price;
            }

            int point_count = 0;
            double points_total = 0.0;
            foreach (var point in plan.installation_points ()) {
                point_count++;
                points_total += point.price;
            }
            int route_count = 0;
            double routes_total = 0.0;
            foreach (var route in plan.installation_routes ()) {
                route_count++;
                routes_total += route.total_price;
            }

            double floor_area = plan.total_room_area ();
            double floor_unit_price = plan.floor_price_per_square_meter;
            double floor_total = floor_area * floor_unit_price;

            double wall_area = wall_area (plan);
            double wall_unit_price = plan.wall_price_per_square_meter;
            double wall_total = wall_area * wall_unit_price;

            double skirting_length = skirting_length (plan);
            double skirting_unit_price = plan.skirting_enabled
                ? plan.skirting_price_per_meter : 0.0;
            double skirting_total = plan.skirting_enabled
                ? skirting_length * skirting_unit_price : 0.0;

            double crown_length = crown_length (plan);
            double crown_unit_price = plan.crown_enabled
                ? plan.crown_price_per_meter : 0.0;
            double crown_total = plan.crown_enabled
                ? crown_length * crown_unit_price : 0.0;

            double total = furniture_total + floor_total + wall_total
                + skirting_total + crown_total + points_total + routes_total;
            return new CostEstimate (furniture_count, furniture_total, floor_area,
                floor_unit_price, floor_total, wall_area, wall_unit_price,
                wall_total, skirting_length, skirting_unit_price,
                skirting_total, crown_length, crown_unit_price, crown_total,
                point_count, points_total, route_count, routes_total, total);
        }

        public static double floor_area (FloorPlan plan)
        {
            return plan != null ? plan.total_room_area () : 0.0;
        }

        // Finishable wall surface: both faces of every wall, minus the two
        // faces removed by each opening. Clamped at zero per wall so a wall
        // with oversized openings never produces a negative contribution.
        public static double wall_area (FloorPlan plan)
        {
            if (plan == null) {
                return 0.0;
            }
            double total = 0.0;
            foreach (var wall in plan.walls.walls ()) {
                double gross = 2.0 * wall.length * wall.height;
                double cut = 0.0;
                foreach (var opening in plan.walls.openings_on (wall)) {
                    cut += 2.0 * opening.width * opening.height;
                }
                total += Math.fmax (0.0, gross - cut);
            }
            return total;
        }

        // Skirting runs along both faces of every wall and is interrupted
        // by door openings; windows sit above it and do not cut it.
        public static double skirting_length (FloorPlan plan)
        {
            if (plan == null) {
                return 0.0;
            }
            double total = 0.0;
            foreach (var wall in plan.walls.walls ()) {
                double run = 2.0 * wall.length;
                foreach (var opening in plan.walls.openings_on (wall)) {
                    if (opening.kind == OpeningKind.DOOR) {
                        run -= 2.0 * opening.width;
                    }
                }
                total += Math.fmax (0.0, run);
            }
            return total;
        }

        // Crown moulding follows the full top edge of both wall faces.
        public static double crown_length (FloorPlan plan)
        {
            if (plan == null) {
                return 0.0;
            }
            double total = 0.0;
            foreach (var wall in plan.walls.walls ()) {
                total += 2.0 * wall.length;
            }
            return total;
        }
    }
}
