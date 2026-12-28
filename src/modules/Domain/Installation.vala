namespace Planly.Domain {

    // Kind of installation point. Electrical and network devices are placed
    // on walls or ceilings; plumbing fixtures and drains sit on walls, floors
    // or ceilings depending on the element.
    public enum InstallationPointKind
    {
        PANEL = 0,
        CEILING_LAMP = 1,
        SOCKET = 2,
        SWITCH = 3,
        JUNCTION_BOX = 4,
        NETWORK_OUTLET = 5,
        WATER_INLET = 6,
        VALVE = 7,
        FAUCET = 8,
        DRAIN = 9,
        PLUMBING_FIXTURE = 10
    }

    // System a route belongs to. Electrical and network conduits share the
    // same mounting rules but use different colors and radii; plumbing and
    // drainage are kept apart for the same reason.
    public enum InstallationSystem
    {
        ELECTRICAL = 0,
        NETWORK = 1,
        PLUMBING = 2,
        DRAINAGE = 3
    }

    // Surface a point is mounted on. Wall-mounted points are validated
    // against the existing walls; ceiling and floor points only need their
    // height.
    public enum InstallationMount
    {
        WALL = 0,
        CEILING = 1,
        FLOOR = 2
    }

    // One waypoint of a route: plan coordinates plus height above the floor
    // in meters. Keeping height in the same value type lets routes climb
    // walls or run along the ceiling without extra host references.
    public struct InstallationVertex
    {
        public double x;
        public double y;
        public double height;
    }

    // Value copy of an installation point.
    public struct InstallationPointState
    {
        public uint id;
        public int kind;
        public int mount;
        public double x;
        public double y;
        public double height;
        public double price;
        public string model_id;
    }

    // Value copy of an installation route. Vertices are copied by value, so
    // undo snapshots stay independent of the live route object.
    public struct InstallationRouteState
    {
        public uint id;
        public int system;
        public double radius;
        public double price_per_meter;
        public InstallationVertex[] vertices;
    }

    // A single electrical, network or plumbing point. It is a lightweight
    // marker with a price; geometry is derived by the 3D scene builder.
    public class InstallationPoint : Object
    {

        public const double MINIMUM_HEIGHT = 0.0;
        public const double MAXIMUM_HEIGHT = 20.0;
        public const double DEFAULT_HEIGHT = 0.3;
        public const double WALL_MOUNT_HEIGHT = 0.3;
        public const double SWITCH_HEIGHT = 1.1;
        public const double PANEL_HEIGHT = 1.4;
        public const double FAUCET_HEIGHT = 0.9;
        public const double VALVE_HEIGHT = 0.5;
        public const double FIXTURE_HEIGHT = 1.0;

        public uint id { get; internal set; default = 0; }
        public InstallationPointKind kind { get; construct; }
        public InstallationMount mount { get; internal set; default = InstallationMount.WALL; }
        public double x { get; internal set; default = 0.0; }
        public double y { get; internal set; default = 0.0; }
        public double height { get; internal set; default = DEFAULT_HEIGHT; }
        public double price { get; internal set; default = 0.0; }
        public string model_id { get; internal set; default = ""; }

        public InstallationPoint (InstallationPointKind kind,
            InstallationMount mount, double x, double y, double height)
        {
            Object (kind: kind);
            this.mount = mount;
            this.x = x;
            this.y = y;
            this.height = height.clamp (MINIMUM_HEIGHT, MAXIMUM_HEIGHT);
        }

        public InstallationSystem system {
            get {
                return kind_system (kind);
            }
        }

        public bool is_electrical {
            get {
                return system == InstallationSystem.ELECTRICAL
                    || system == InstallationSystem.NETWORK;
            }
        }

        public bool is_plumbing {
            get {
                return system == InstallationSystem.PLUMBING
                    || system == InstallationSystem.DRAINAGE;
            }
        }

        public static InstallationSystem kind_system (InstallationPointKind kind)
        {
            switch (kind) {
            case InstallationPointKind.NETWORK_OUTLET:
                return InstallationSystem.NETWORK;
            case InstallationPointKind.WATER_INLET:
            case InstallationPointKind.VALVE:
            case InstallationPointKind.FAUCET:
            case InstallationPointKind.DRAIN:
            case InstallationPointKind.PLUMBING_FIXTURE:
                return InstallationSystem.PLUMBING;
            default:
                return InstallationSystem.ELECTRICAL;
            }
        }

        public static InstallationMount default_mount (InstallationPointKind kind)
        {
            switch (kind) {
            case InstallationPointKind.CEILING_LAMP:
                return InstallationMount.CEILING;
            case InstallationPointKind.DRAIN:
                return InstallationMount.FLOOR;
            default:
                return InstallationMount.WALL;
            }
        }

        public static double default_height (InstallationPointKind kind)
        {
            switch (kind) {
            case InstallationPointKind.PANEL:
                return PANEL_HEIGHT;
            case InstallationPointKind.CEILING_LAMP:
                return 2.5;
            case InstallationPointKind.SOCKET:
                return WALL_MOUNT_HEIGHT;
            case InstallationPointKind.SWITCH:
                return SWITCH_HEIGHT;
            case InstallationPointKind.JUNCTION_BOX:
                return WALL_MOUNT_HEIGHT;
            case InstallationPointKind.NETWORK_OUTLET:
                return WALL_MOUNT_HEIGHT;
            case InstallationPointKind.WATER_INLET:
            case InstallationPointKind.VALVE:
                return VALVE_HEIGHT;
            case InstallationPointKind.FAUCET:
                return FAUCET_HEIGHT;
            case InstallationPointKind.DRAIN:
                return 0.0;
            case InstallationPointKind.PLUMBING_FIXTURE:
                return FIXTURE_HEIGHT;
            default:
                return DEFAULT_HEIGHT;
            }
        }

        public static string kind_label (InstallationPointKind kind)
        {
            switch (kind) {
            case InstallationPointKind.PANEL:
                return _("Electrical panel");
            case InstallationPointKind.CEILING_LAMP:
                return _("Ceiling lamp");
            case InstallationPointKind.SOCKET:
                return _("Socket");
            case InstallationPointKind.SWITCH:
                return _("Switch");
            case InstallationPointKind.JUNCTION_BOX:
                return _("Junction box");
            case InstallationPointKind.NETWORK_OUTLET:
                return _("Network outlet");
            case InstallationPointKind.WATER_INLET:
                return _("Water inlet");
            case InstallationPointKind.VALVE:
                return _("Shut-off valve");
            case InstallationPointKind.FAUCET:
                return _("Faucet");
            case InstallationPointKind.DRAIN:
                return _("Drain");
            case InstallationPointKind.PLUMBING_FIXTURE:
                return _("Plumbing fixture");
            default:
                return _("Point");
            }
        }
    }

    // A run of conduit, pipe or drain between ordered waypoints. Routes are
    // independent objects so they can be edited vertex by vertex and priced
    // per meter.
    public class InstallationRoute : Object
    {

        public const double MINIMUM_RADIUS = 0.003;
        public const double MAXIMUM_RADIUS = 0.25;
        public const int MINIMUM_VERTICES = 2;
        public const double ELECTRICAL_RADIUS = 0.010;
        public const double NETWORK_RADIUS = 0.012;
        public const double PLUMBING_RADIUS = 0.012;
        public const double DRAINAGE_RADIUS = 0.032;

        private InstallationVertex[] vertices_value;

        public uint id { get; internal set; default = 0; }
        public InstallationSystem system { get; construct; }
        public double radius { get; internal set; default = ELECTRICAL_RADIUS; }
        public double price_per_meter { get; internal set; default = 0.0; }

        public InstallationRoute (InstallationSystem system,
            InstallationVertex[] vertices, double radius, double price_per_meter = 0.0)
        {
            Object (system: system);
            this.vertices_value = copy_vertices (vertices);
            this.radius = radius <= 0.0
                ? default_radius (system)
                : radius.clamp (MINIMUM_RADIUS, MAXIMUM_RADIUS);
            this.price_per_meter = Math.fmax (0.0, price_per_meter);
        }

        private static InstallationVertex[] copy_vertices (
            InstallationVertex[] source)
        {
            InstallationVertex[] copy = new InstallationVertex[source.length];
            for (int index = 0; index < source.length; index++) {
                var vertex = source[index];
                copy[index] = {
                    vertex.x,
                    vertex.y,
                    vertex.height.clamp (InstallationPoint.MINIMUM_HEIGHT,
                        InstallationPoint.MAXIMUM_HEIGHT)
                };
            }
            return copy;
        }

        public int vertex_count {
            get {
                return vertices_value.length;
            }
        }

        public InstallationVertex vertex_at (int index)
        {
            if (index < 0 || index >= vertices_value.length) {
                return InstallationVertex () { x = 0.0, y = 0.0, height = 0.0 };
            }
            return vertices_value[index];
        }

        public InstallationVertex[] vertices ()
        {
            return copy_vertices (vertices_value);
        }

        public bool set_vertex (int index, double x, double y, double height)
        {
            if (index < 0 || index >= vertices_value.length
                || x != x || y != y || height != height) {
                return false;
            }
            double clamped = height.clamp (InstallationPoint.MINIMUM_HEIGHT,
                InstallationPoint.MAXIMUM_HEIGHT);
            var current = vertices_value[index];
            if (Math.fabs (current.x - x) <= 1e-9
                && Math.fabs (current.y - y) <= 1e-9
                && Math.fabs (current.height - clamped) <= 1e-9) {
                return false;
            }
            vertices_value[index] = InstallationVertex () {
                x = x, y = y, height = clamped
            };
            return true;
        }

        public bool add_vertex (double x, double y, double height)
        {
            if (x != x || y != y || height != height) {
                return false;
            }
            var vertex = InstallationVertex () {
                x = x,
                y = y,
                height = height.clamp (InstallationPoint.MINIMUM_HEIGHT,
                    InstallationPoint.MAXIMUM_HEIGHT)
            };
            vertices_value += vertex;
            return true;
        }

        public bool remove_vertex (int index)
        {
            if (index < 0 || index >= vertices_value.length
                || vertices_value.length <= MINIMUM_VERTICES) {
                return false;
            }
            InstallationVertex[] updated =
                new InstallationVertex[vertices_value.length - 1];
            int cursor = 0;
            for (int current = 0; current < vertices_value.length; current++) {
                if (current == index) {
                    continue;
                }
                updated[cursor++] = vertices_value[current];
            }
            vertices_value = updated;
            return true;
        }

        public bool update_radius (double value)
        {
            if (value != value) {
                return false;
            }
            double clamped = value.clamp (MINIMUM_RADIUS, MAXIMUM_RADIUS);
            if (Math.fabs (radius - clamped) <= 1e-9) {
                return false;
            }
            radius = clamped;
            return true;
        }

        public bool update_price_per_meter (double value)
        {
            if (value != value) {
                return false;
            }
            double clamped = Math.fmax (0.0, value);
            if (Math.fabs (price_per_meter - clamped) <= 1e-9) {
                return false;
            }
            price_per_meter = clamped;
            return true;
        }

        // Total length in meters, including vertical rises.
        public double length ()
        {
            double total = 0.0;
            for (int index = 1; index < vertices_value.length; index++) {
                var previous = vertices_value[index - 1];
                var current = vertices_value[index];
                double delta_x = current.x - previous.x;
                double delta_y = current.y - previous.y;
                double delta_height = current.height - previous.height;
                total += Math.sqrt (delta_x * delta_x + delta_y * delta_y
                    + delta_height * delta_height);
            }
            return total;
        }

        public double total_price {
            get {
                return length () * price_per_meter;
            }
        }

        public static double default_radius (InstallationSystem system)
        {
            switch (system) {
            case InstallationSystem.NETWORK:
                return NETWORK_RADIUS;
            case InstallationSystem.PLUMBING:
                return PLUMBING_RADIUS;
            case InstallationSystem.DRAINAGE:
                return DRAINAGE_RADIUS;
            default:
                return ELECTRICAL_RADIUS;
            }
        }

        public static string system_label (InstallationSystem system)
        {
            switch (system) {
            case InstallationSystem.NETWORK:
                return _("Network");
            case InstallationSystem.PLUMBING:
                return _("Plumbing");
            case InstallationSystem.DRAINAGE:
                return _("Drainage");
            default:
                return _("Electrical");
            }
        }
    }
}
