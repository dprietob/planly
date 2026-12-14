namespace Planly.Canvas {

    // A wall: polyline/polygon with cubic Bézier curves.
    //
    // Bézier handle model
    // ───────────────────
    // Each vertex i has two independent flags:
    //   bezier_outgoing_active[i] → outgoing handle: controls segment i → i+1
    //   bezier_incoming_active[i] → incoming handle: controls segment i-1 → i
    //
    // When deleting vertex k only these handles are cleared:
    //   bezier_outgoing_active[prev]  (it pointed to segment prev→k, gone)
    //   bezier_incoming_active[next]  (it pointed to segment k→next, gone)
    // ...without touching bezier_incoming_active[prev] or
    // bezier_outgoing_active[next].
    //
    // This is a pure model: geometry, metrics and hit testing only.
    // Painting lives in WallRenderer (ui layer).
    public class Wall : Shape
    {
        public const double SNAP_RADIUS = 15.0;
        public const double HANDLE_RADIUS = 5.0;
        public const double BEZ_HANDLE_R = 4.5;
        public const double WALL_LINE_W = 3.0;
        public const double MIN_SEGMENT_LENGTH = 4.0;

        // Pixels per meter of the canvas scale (200 px = 1 m).
        public const double PIXELS_PER_METER = 200.0;

        // Bézier: sampling counts for the different calculations
        private const int BEZ_OUTLINE_SAMPLES = 6;   // collision detection
        private const int ARC_LENGTH_SAMPLES = 20;   // arc length

        // Bézier: initial handle length when toggled on
        private const double BEZ_HANDLE_FRAC = 3.0; // divisor: mean length / 3
        private const double BEZ_HANDLE_DEFAULT_LEN = 40.0; // fallback without neighbours

        private Vertex[] vertices = {};

        public bool is_drawing { get; private set; default = true; }
        public bool is_closed { get; private set; default = false; }

        public int selected_vertex { get; set; default = -1; }

        // True when the current preview is blocked (collision).
        public bool preview_blocked { get; set; default = false; }

        // Cursor position of the drawing preview, in logical pixels.
        public double cursor_x { get; private set; default = 0.0; }
        public double cursor_y { get; private set; default = 0.0; }

        // Metrics, recomputed after every geometry change.
        public double total_length_pixels { get; private set; default = 0.0; }
        public double total_length_meters { get; private set; default = 0.0; }
        public double area_square_meters { get; private set; default = 0.0; }

        public int vertex_count {
            get {
                return vertices.length;
            }
        }

        // Returns a copy of the vertex array (same Vertex objects).
        public Vertex[] get_vertices()
        {
            return vertices[0 : vertices.length];
        }

        // Returns the vertex at index, or null when out of range.
        public Vertex? get_vertex(int index)
        {
            if (index < 0 || index >= vertices.length) {
                return null;
            }
            return vertices[index];
        }

        public Wall ()
        {
            Object();
        }

        public void start_draw(double x, double y)
        {
            vertices = { new Vertex(x, y) };
            cursor_x = x;
            cursor_y = y;
            has_started_flag = true;
            is_drawing = true;
        }

        public void update_preview(double x, double y)
        {
            if (draw_mode == DrawMode.FLATTEN && vertices.length > 0) {
                int i = vertices.length - 1;
                double flattened_x;
                double flattened_y;
                flatten_point(x, y, vertices[i].x, vertices[i].y,
                    out flattened_x, out flattened_y);
                cursor_x = flattened_x;
                cursor_y = flattened_y;
            } else {
                cursor_x = x;
                cursor_y = y;
            }
        }

        public void add_vertex(double x, double y)
        {
            update_preview(x, y);
            int last = vertices.length - 1;
            double dx = cursor_x - vertices[last].x;
            double dy = cursor_y - vertices[last].y;
            if (Math.sqrt(dx * dx + dy * dy) < MIN_SEGMENT_LENGTH) {
                return;
            }
            vertices += new Vertex(cursor_x, cursor_y);
            update_metrics();
        }

        public void remove_last_vertex()
        {
            int n = vertices.length;
            if (n <= 1) {
                return;
            }
            vertices = vertices[0 : n - 1];
            update_metrics();
        }

        public void close()
        {
            is_closed  = true;  is_drawing = false; update_metrics();
        }

        public void finish()
        {
            is_drawing = false; update_metrics();
        }

        public bool near_first_vertex(double x, double y)
        {
            if (vertices.length < 3) return false;
            double dx = x - vertices[0].x, dy = y - vertices[0].y;
            return (dx*dx + dy*dy) <= (SNAP_RADIUS * SNAP_RADIUS);
        }

        public override void translate(double dx, double dy)
        {
            for (int i = 0; i < vertices.length; i++) {
                vertices[i].x += dx; vertices[i].y += dy;
                vertices[i].control_outgoing_x += dx; vertices[i].control_outgoing_y += dy;
                vertices[i].control_incoming_x += dx; vertices[i].control_incoming_y += dy;
            }
            cursor_x += dx; cursor_y += dy;
            update_metrics();
        }

        public void scale_vertices(double sx, double sy, double ox, double oy)
        {
            for (int i = 0; i < vertices.length; i++) {
                vertices[i].x = ox + (vertices[i].x-ox)*sx;
                vertices[i].y = oy + (vertices[i].y-oy)*sy;
                vertices[i].control_outgoing_x = ox + (vertices[i].control_outgoing_x-ox)*sx;
                vertices[i].control_outgoing_y = oy + (vertices[i].control_outgoing_y-oy)*sy;
                vertices[i].control_incoming_x = ox + (vertices[i].control_incoming_x-ox)*sx;
                vertices[i].control_incoming_y = oy + (vertices[i].control_incoming_y-oy)*sy;
            }
            update_metrics();
        }

        public void rotate_vertices(double angle, double center_x, double center_y)
        {
            double cos_angle = Math.cos(angle), sin_angle = Math.sin(angle);
            for (int i = 0; i < vertices.length; i++) {
                double dx = vertices[i].x-center_x, dy = vertices[i].y-center_y;
                vertices[i].x = center_x + dx*cos_angle - dy*sin_angle;
                vertices[i].y = center_y + dx*sin_angle + dy*cos_angle;
                double ox = vertices[i].control_outgoing_x-center_x, oy = vertices[i].control_outgoing_y-center_y;
                vertices[i].control_outgoing_x = center_x + ox*cos_angle - oy*sin_angle;
                vertices[i].control_outgoing_y = center_y + ox*sin_angle + oy*cos_angle;
                double ix = vertices[i].control_incoming_x-center_x, iy = vertices[i].control_incoming_y-center_y;
                vertices[i].control_incoming_x = center_x + ix*cos_angle - iy*sin_angle;
                vertices[i].control_incoming_y = center_y + ix*sin_angle + iy*cos_angle;
            }
            update_metrics();
        }

        // Returns an independent copy (cloned vertices) of the whole shape.
        public Vertex[] get_snapshot()
        {
            Vertex[] snapshot = {};
            foreach (var vertex in vertices) {
                snapshot += vertex.clone();
            }
            return snapshot;
        }

        // Restores a snapshot taken with get_snapshot().
        public void restore_snapshot(Vertex[] snapshot)
        {
            Vertex[] restored = {};
            foreach (var vertex in snapshot) {
                restored += vertex.clone();
            }
            vertices = restored;
            update_metrics();
        }

        // Deletes vertex idx, keeping the shape open/closed and preserving adjacent handles.
        // Deletes vertex idx. Only the handles that pointed to the segments
        // adjacent to the deleted vertex are cleared; the rest are kept.
        public bool delete_vertex(int idx)
        {
            int n = vertices.length;
            int min_vertices = is_closed ? 3 : 2;
            if (n <= min_vertices || idx < 0 || idx >= n) {
                return false;
            }

            int prev_index = is_closed ? (idx - 1 + n) % n : (idx > 0 ? idx - 1 : -1);
            int next_index = is_closed ? (idx + 1) % n : (idx < n - 1 ? idx + 1 : -1);

            Vertex[] remaining = {};
            for (int i = 0; i < n; i++) {
                if (i != idx) {
                    remaining += vertices[i];
                }
            }
            vertices = remaining;

            // Clear exactly the handles that pointed to the deleted vertex:
            //   bezier_outgoing_active[prev] (prev -> idx) and
            //   bezier_incoming_active[next] (idx -> next). The others stay.
            int new_prev = (prev_index >= 0) ? (prev_index > idx ? prev_index - 1 : prev_index) : -1;
            int new_next = (next_index >= 0) ? (next_index > idx ? next_index - 1 : next_index) : -1;
            if (new_prev >= 0 && new_prev < vertices.length) {
                vertices[new_prev].bezier_outgoing_active = false;
            }
            if (new_next >= 0 && new_next < vertices.length) {
                vertices[new_next].bezier_incoming_active = false;
            }

            update_metrics();
            return true;
        }

        public int find_segment_at(double x, double y, double tol,
            out double proj_x, out double proj_y)
        {
            proj_x = x; proj_y = y;
            int n = vertices.length, segment_count = is_closed ? n : n - 1;
            for (int i = 0; i < segment_count; i++) {
                double x1, y1, x2, y2;
                if (i < n-1) {
                    x1=vertices[i].x; y1=vertices[i].y;
                    x2=vertices[i+1].x; y2=vertices[i+1].y;
                }else {
                    x1=vertices[n-1].x; y1=vertices[n-1].y;
                    x2=vertices[0].x; y2=vertices[0].y;
                }
                double dx=x2-x1, dy=y2-y1, len2=dx*dx+dy*dy;
                if (len2 < 1.0) continue;
                double t = ((x-x1)*dx+(y-y1)*dy)/len2;
                t = t.clamp(0.0, 1.0);
                double ex=x1+t*dx, ey=y1+t*dy;
                if (Math.sqrt((x-ex)*(x-ex)+(y-ey)*(y-ey)) <= tol) {
                    proj_x=ex; proj_y=ey; return i;
                }
            }
            return -1;
        }

        public int insert_vertex(int seg_idx, double x, double y)
        {
            int insert_at = seg_idx + 1;
            Vertex[] new_vertices = {};
            for (int i = 0; i < vertices.length; i++) {
                if (i == insert_at) {
                    new_vertices += new Vertex(x, y);
                }
                new_vertices += vertices[i];
            }
            if (insert_at >= vertices.length) {
                new_vertices += new Vertex(x, y);
            }
            vertices = new_vertices;
            update_metrics();
            return insert_at;
        }

        public int find_vertex(double x, double y)
        {
            double tol2 = HANDLE_RADIUS * HANDLE_RADIUS * 4.0;
            for (int i = 0; i < vertices.length; i++) {
                double dx=x-vertices[i].x, dy=y-vertices[i].y;
                if (dx*dx+dy*dy <= tol2) return i;
            }
            return -1;
        }

        public double get_vertex_x(int idx)
        {
            return (idx>=0 && idx<vertices.length) ? vertices[idx].x : 0.0;
        }

        public double get_vertex_y(int idx)
        {
            return (idx>=0 && idx<vertices.length) ? vertices[idx].y : 0.0;
        }

        public void move_vertex(int idx, double x, double y)
        {
            if (idx < 0 || idx >= vertices.length) return;
            double dx=x-vertices[idx].x, dy=y-vertices[idx].y;
            vertices[idx].x=x; vertices[idx].y=y;
            vertices[idx].control_outgoing_x+=dx; vertices[idx].control_outgoing_y+=dy;
            vertices[idx].control_incoming_x+=dx; vertices[idx].control_incoming_y+=dy;
            update_metrics();
        }

        public void toggle_bezier(int idx)
        {
            if (idx < 0 || idx >= vertices.length) return;
            bool was = vertices[idx].bezier_incoming_active || vertices[idx].bezier_outgoing_active;
            if (was) {
                vertices[idx].bezier_incoming_active = false; vertices[idx].bezier_outgoing_active = false;
            } else {
                vertices[idx].bezier_incoming_active = true; vertices[idx].bezier_outgoing_active = true;
                int n    = vertices.length;
                int prev = is_closed ? (idx-1+n)%n : (idx>0     ? idx-1 : idx);
                int next = is_closed ? (idx+1)%n    : (idx<n-1   ? idx+1 : idx);
                double tx=0.0, ty=0.0;
                if (prev != idx) {
                    double pd=Math.sqrt((vertices[idx].x-vertices[prev].x)*(vertices[idx].x-vertices[prev].x) +
                            (vertices[idx].y-vertices[prev].y)*(vertices[idx].y-vertices[prev].y));
                    if (pd>0) {
                        tx+=(vertices[idx].x-vertices[prev].x)/pd;
                        ty+=(vertices[idx].y-vertices[prev].y)/pd;
                    }
                }
                if (next != idx) {
                    double nd=Math.sqrt((vertices[next].x-vertices[idx].x)*(vertices[next].x-vertices[idx].x) +
                            (vertices[next].y-vertices[idx].y)*(vertices[next].y-vertices[idx].y));
                    if (nd>0) {
                        tx+=(vertices[next].x-vertices[idx].x)/nd;
                        ty+=(vertices[next].y-vertices[idx].y)/nd;
                    }
                }
                double tl=Math.sqrt(tx*tx+ty*ty);
                if (tl>0) {
                    tx/=tl; ty/=tl;
                } else {
                    tx=1.0; ty=0.0;
                }
                double total=0.0; int cnt=0;
                if (prev!=idx) {
                    double d=Math.sqrt((vertices[idx].x-vertices[prev].x)*(vertices[idx].x-vertices[prev].x)+
                            (vertices[idx].y-vertices[prev].y)*(vertices[idx].y-vertices[prev].y));
                    total+=d; cnt++;
                }
                if (next!=idx) {
                    double d=Math.sqrt((vertices[next].x-vertices[idx].x)*(vertices[next].x-vertices[idx].x)+
                            (vertices[next].y-vertices[idx].y)*(vertices[next].y-vertices[idx].y));
                    total+=d; cnt++;
                }
                double len = (cnt > 0) ? (total / cnt) / BEZ_HANDLE_FRAC : BEZ_HANDLE_DEFAULT_LEN;
                vertices[idx].control_outgoing_x=vertices[idx].x+tx*len;
                vertices[idx].control_outgoing_y=vertices[idx].y+ty*len;
                vertices[idx].control_incoming_x=vertices[idx].x-tx*len;
                vertices[idx].control_incoming_y=vertices[idx].y-ty*len;
            }
            update_metrics();
        }

        public int find_bezier_handle(double x, double y, out bool is_out)
        {
            is_out = false;
            double tol2 = BEZ_HANDLE_R * BEZ_HANDLE_R * 4.0;
            for (int i = 0; i < vertices.length; i++) {
                if (vertices[i].bezier_outgoing_active) {
                    double dox=x-vertices[i].control_outgoing_x, doy=y-vertices[i].control_outgoing_y;
                    if (dox*dox+doy*doy<=tol2) {
                        is_out=true;  return i;
                    }
                }
                if (vertices[i].bezier_incoming_active) {
                    double dix=x-vertices[i].control_incoming_x, diy=y-vertices[i].control_incoming_y;
                    if (dix*dix+diy*diy<=tol2) {
                        is_out=false; return i;
                    }
                }
            }
            return -1;
        }

        public void move_bezier_cp(int idx, bool is_out, double x, double y)
        {
            if (idx < 0 || idx >= vertices.length) return;
            double vertex_x=vertices[idx].x, vertex_y=vertices[idx].y;
            if (is_out) {
                vertices[idx].control_outgoing_x=x; vertices[idx].control_outgoing_y=y;
                vertices[idx].control_incoming_x=2*vertex_x-x;
                vertices[idx].control_incoming_y=2*vertex_y-y;
            } else {
                vertices[idx].control_incoming_x=x; vertices[idx].control_incoming_y=y;
                vertices[idx].control_outgoing_x=2*vertex_x-x;
                vertices[idx].control_outgoing_y=2*vertex_y-y;
            }
            update_metrics();
        }

        // True when segment (x1,y1)->(x2,y2) crosses an already confirmed segment of this wall.
        public bool new_segment_crosses_self(double x1, double y1,
            double x2, double y2,
            int from_idx,
            bool closing = false)
        {
            int n = vertices.length;
            for (int i = 0; i < n - 1; i++) {
                if (from_idx > 0 && i == from_idx - 1) continue; // adjacent to the start
                if (closing && i == 0)                  continue; // adjacent to the closing segment (V0)
                if (segs_cross(x1, y1, x2, y2,
                    vertices[i].x, vertices[i].y, vertices[i+1].x, vertices[i+1].y)) {
                    return true;
                }
            }
            return false;
        }

        // True when any pair of non-adjacent segments crosses in the current state.
        public bool has_self_intersection()
        {
            int n    = vertices.length;
            int segment_count = is_closed ? n : n - 1;
            if (segment_count < 3) return false;

            for (int i = 0; i < segment_count; i++) {
                int ni = (i + 1) % n;
                double segment_a_x = vertices[i].x, segment_a_y = vertices[i].y;
                double segment_b_x = vertices[ni].x, segment_b_y = vertices[ni].y;

                for (int j = i + 2; j < segment_count; j++) {
                    // Closed polygon: (Sc, S0) are adjacent, skip them
                    if (is_closed && i == 0 && j == segment_count - 1) continue;
                    int nj = (j + 1) % n;
                    if (segs_cross(segment_a_x, segment_a_y, segment_b_x, segment_b_y,
                        vertices[j].x, vertices[j].y, vertices[nj].x, vertices[nj].y)) {
                        return true;
                    }
                }
            }
            return false;
        }

        // True when any of the given points falls inside this polygon (evaluated as a closed outline).
        public bool encloses_any_of(double[] vertices_x, double[] vertices_y)
        {
            for (int i = 0; i < vertices_x.length; i++) {
                if (point_in_polygon(vertices_x[i], vertices_y[i]))  return true;
            }
            return false;
        }

        // True when segment (x1,y1)->(x2,y2) crosses or enters this wall. A point segment only tests containment.
        public bool blocks_new_segment(double x1, double y1, double x2, double y2)
        {
            double[] ox, oy;
            get_outline_pts(out ox, out oy);

            for (int i = 0; i < ox.length - 1; i++) {
                if (segs_cross(x1, y1, x2, y2, ox[i], oy[i], ox[i+1], oy[i+1]))  return true;
            }

            if (is_closed && point_in_polygon(x2, y2))  return true;

            return false;
        }

        // True when this wall geometrically overlaps another: outline crossing, or one closed wall inside the other.
        public bool collides_with(Wall other)
        {
            double[] outline_a_x, outline_a_y, outline_b_x, outline_b_y;
            get_outline_pts(out outline_a_x, out outline_a_y);
            other.get_outline_pts(out outline_b_x, out outline_b_y);

            int outline_a_length = outline_a_x.length, outline_b_length = outline_b_x.length;

            for (int i = 0; i < outline_a_length - 1; i++) {
                for (int j = 0; j < outline_b_length - 1; j++) {
                    if (segs_cross(outline_a_x[i], outline_a_y[i],
                        outline_a_x[i+1], outline_a_y[i+1],
                        outline_b_x[j], outline_b_y[j],
                        outline_b_x[j+1], outline_b_y[j+1])) {
                        return true;
                    }
                }
            }

            if (is_closed && outline_b_length > 0 &&
                point_in_polygon(outline_b_x[0], outline_b_y[0]))  return true;
            if (other.is_closed && outline_a_length > 0 &&
                other.point_in_polygon(outline_a_x[0], outline_a_y[0]))  return true;

            return false;
        }

        /**
         * Devuelve los puntos de la polilínea de contorno.
         * Los segmentos Bézier se aproximan con 6 puntos intermedios.
         */
        private void get_outline_pts(out double[] ox, out double[] oy)
        {
            double[] px = {}, py = {};
            int n = vertices.length;
            if (n == 0) {
                ox = px; oy = py; return;
            }

            px += vertices[0].x; py += vertices[0].y;
            int segment_count = is_closed ? n : n - 1;

            for (int i = 0; i < segment_count; i++) {
                int to = (i < n - 1) ? i + 1 : 0;
                if (vertices[i].bezier_outgoing_active || vertices[to].bezier_incoming_active) {
                    double point0_x = vertices[i].x, point0_y = vertices[i].y;
                    double point3_x = vertices[to].x, point3_y = vertices[to].y;
                    double point1_x = vertices[i].bezier_outgoing_active
                        ? vertices[i].control_outgoing_x : point0_x;
                    double point1_y = vertices[i].bezier_outgoing_active
                        ? vertices[i].control_outgoing_y : point0_y;
                    double point2_x = vertices[to].bezier_incoming_active
                        ? vertices[to].control_incoming_x : point3_x;
                    double point2_y = vertices[to].bezier_incoming_active
                        ? vertices[to].control_incoming_y : point3_y;
                    const int N = BEZ_OUTLINE_SAMPLES;
                    for (int k = 1; k <= N; k++) {
                        double t = (double)k / N, mt = 1.0 - t;
                        px += mt*mt*mt*point0_x + 3*mt*mt*t*point1_x
                            + 3*mt*t*t*point2_x + t*t*t*point3_x;
                        py += mt*mt*mt*point0_y + 3*mt*mt*t*point1_y
                            + 3*mt*t*t*point2_y + t*t*t*point3_y;
                    }
                } else {
                    px += vertices[to].x; py += vertices[to].y;
                }
            }
            ox = px; oy = py;
        }

        /** True si los segmentos (x1,y1)-(x2,y2) y (x3,y3)-(x4,y4) se cruzan propiamente. */
        private bool segs_cross(double x1, double y1, double x2, double y2,
            double x3, double y3, double x4, double y4)
        {
            double d1 = cross2d(x3, y3, x4, y4, x1, y1);
            double d2 = cross2d(x3, y3, x4, y4, x2, y2);
            double d3 = cross2d(x1, y1, x2, y2, x3, y3);
            double d4 = cross2d(x1, y1, x2, y2, x4, y4);
            return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
                   ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
        }

        private double cross2d(double ox, double oy, double ex, double ey,
            double px, double py)
        {
            return (ex - ox) * (py - oy) - (ey - oy) * (px - ox);
        }

        public override bool has_handle_at(double x, double y)
        {
            if (find_vertex(x, y) >= 0)  return true;
            bool dummy;
            return find_bezier_handle(x, y, out dummy) >= 0;
        }

        public override double[] get_snap_xs()
        {
            double[] xs = {};
            foreach (var vertex in vertices) {
                xs += vertex.x;
            }
            return xs;
        }

        public override double[] get_snap_ys()
        {
            double[] ys = {};
            foreach (var vertex in vertices) {
                ys += vertex.y;
            }
            return ys;
        }

        public override BBoxRect get_bbox()
        {
            int n = vertices.length;
            if (n == 0) return { 0.0, 0.0, 0.0, 0.0 };
            double min_x=vertices[0].x, max_x=vertices[0].x;
            double min_y=vertices[0].y, max_y=vertices[0].y;
            for (int i = 1; i < n; i++) {
                if (vertices[i].x<min_x) min_x=vertices[i].x;
                if (vertices[i].x>max_x) max_x=vertices[i].x;
                if (vertices[i].y<min_y) min_y=vertices[i].y;
                if (vertices[i].y>max_y) max_y=vertices[i].y;
            }
            return { min_x, min_y, max_x-min_x, max_y-min_y };
        }

        private void flatten_point(double mx, double my, double ox, double oy,
            out double rx, out double ry)
        {
            double dx = mx - ox, dy = my - oy;
            double len = Math.sqrt(dx*dx + dy*dy);
            if (len < 1.0) {
                rx = ox; ry = oy; return;
            }
            double rad = DrawingMath.snap_angle_to_cardinal(
                Math.atan2(dy, dx) * 180.0 / Math.PI) * Math.PI / 180.0;
            rx = ox + len * Math.cos(rad);
            ry = oy + len * Math.sin(rad);
        }

        private void update_metrics()
        {
            int n = vertices.length;
            total_length_pixels = 0.0;
            for (int i = 0; i < n-1; i++) total_length_pixels += segment_arc_length(i, i+1);
            if (is_closed && n >= 2) total_length_pixels += segment_arc_length(n-1, 0);
            total_length_meters = DrawingMath.convert_pixels_to_meters(total_length_pixels);
            if (is_closed && n >= 3) {
                double area = 0.0;
                for (int i = 0; i < n; i++) area += seg_area_term(i, (i+1)%n);
                double scale = (double) PIXELS_PER_METER;
                area_square_meters = Math.fabs(area) / (2.0 * scale * scale);
            } else {
                area_square_meters = 0.0;
            }
        }

        public double segment_arc_length(int from, int to)
        {
            if (!vertices[from].bezier_outgoing_active && !vertices[to].bezier_incoming_active) {
                double dx=vertices[to].x-vertices[from].x,
                    dy=vertices[to].y-vertices[from].y;
                return Math.sqrt(dx*dx+dy*dy);
            }
            return bez_arc_length(
                vertices[from].x, vertices[from].y,
                vertices[from].bezier_outgoing_active
                    ? vertices[from].control_outgoing_x : vertices[from].x,
                vertices[from].bezier_outgoing_active
                    ? vertices[from].control_outgoing_y : vertices[from].y,
                vertices[to].bezier_incoming_active
                    ? vertices[to].control_incoming_x : vertices[to].x,
                vertices[to].bezier_incoming_active
                    ? vertices[to].control_incoming_y : vertices[to].y,
                vertices[to].x, vertices[to].y);
        }

        private double bez_arc_length(double point0_x, double point0_y,
            double point1_x, double point1_y,
            double point2_x, double point2_y,
            double point3_x, double point3_y)
        {
            const int N = ARC_LENGTH_SAMPLES;
            double arc_length=0.0, px=point0_x, py=point0_y;
            for (int i = 1; i <= N; i++) {
                double t=(double)i/N, mt=1.0-t;
                double bx=mt*mt*mt*point0_x+3*mt*mt*t*point1_x
                    +3*mt*t*t*point2_x+t*t*t*point3_x;
                double by=mt*mt*mt*point0_y+3*mt*mt*t*point1_y
                    +3*mt*t*t*point2_y+t*t*t*point3_y;
                double dx=bx-px, dy=by-py;
                arc_length+=Math.sqrt(dx*dx+dy*dy);
                px=bx; py=by;
            }
            return arc_length;
        }

        private double seg_area_term(int from, int to)
        {
            if (!vertices[from].bezier_outgoing_active && !vertices[to].bezier_incoming_active) {
                return vertices[from].x*vertices[to].y - vertices[to].x*vertices[from].y;
            }
            double point0_x=vertices[from].x, point0_y=vertices[from].y;
            double point3_x=vertices[to].x, point3_y=vertices[to].y;
            double point1_x=vertices[from].bezier_outgoing_active ? vertices[from].control_outgoing_x : point0_x;
            double point1_y=vertices[from].bezier_outgoing_active ? vertices[from].control_outgoing_y : point0_y;
            double point2_x=vertices[to].bezier_incoming_active   ? vertices[to].control_incoming_x   : point3_x;
            double point2_y=vertices[to].bezier_incoming_active   ? vertices[to].control_incoming_y   : point3_y;
            const int N=20;
            double term=0.0, px=point0_x, py=point0_y;
            for (int i = 1; i <= N; i++) {
                double t=(double)i/N, mt=1.0-t;
                double bx=mt*mt*mt*point0_x+3*mt*mt*t*point1_x+3*mt*t*t*point2_x+t*t*t*point3_x;
                double by=mt*mt*mt*point0_y+3*mt*mt*t*point1_y+3*mt*t*t*point2_y+t*t*t*point3_y;
                term+=px*by-bx*py; px=bx; py=by;
            }
            return term;
        }

        public override bool contains_point(double x, double y)
        {
            double tol=8.0; int n=vertices.length;
            for (int i=0; i<n-1; i++)
                if (near_segment(x, y, vertices[i].x, vertices[i].y,
                    vertices[i+1].x, vertices[i+1].y, tol)) return true;
            if (is_closed && n>=2) {
                if (near_segment(x, y, vertices[n-1].x, vertices[n-1].y,
                    vertices[0].x, vertices[0].y, tol)) return true;
                if (point_in_polygon(x, y)) return true;
            }
            return false;
        }

        private bool point_in_polygon(double x, double y)
        {
            int n=vertices.length; bool inside=false; int j=n-1;
            for (int i=0; i<n; i++) {
                double xi=vertices[i].x, yi=vertices[i].y;
                double xj=vertices[j].x, yj=vertices[j].y;
                if (((yi>y)!=(yj>y)) && (x<(xj-xi)*(y-yi)/(yj-yi)+xi)) inside=!inside;
                j=i;
            }
            return inside;
        }

        private bool near_segment(double px, double py,
            double x1, double y1,
            double x2, double y2, double tol)
        {
            double dx=x2-x1, dy=y2-y1, len2=dx*dx+dy*dy;
            if (len2<1.0) return Math.sqrt((px-x1)*(px-x1)+(py-y1)*(py-y1))<=tol;
            double t=((px-x1)*dx+(py-y1)*dy)/len2;
            t=t.clamp(0.0, 1.0);
            double ex=x1+t*dx, ey=y1+t*dy;
            return Math.sqrt((px-ex)*(px-ex)+(py-ey)*(py-ey))<=tol;
        }

        public override bool is_valid()
        {
            return vertices.length >= 2;
        }

        public override MetricLine[] get_metrics()
        {
            MetricLine[] m = { metric_px_m(_("Total length"), total_length_pixels) };
            if (is_closed && area_square_meters > 0) {
                MetricLine a = { _("Area"), "", "%.3f m²".printf(area_square_meters) };
                m += a;
            }
            return m;
        }

        public override string get_size_px()
        {
            return "%.1f px".printf(total_length_pixels);
        }

        public override string get_size_m()
        {
            return "%.3f m".printf(total_length_meters);
        }

        public override string get_area_m2()
        {
            if (is_closed && area_square_meters>0) return "%.3f m²".printf(area_square_meters);
            return "";
        }
    }
}
