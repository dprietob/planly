namespace Planly.Canvas {

    // Paints a Wall on a Cairo context: stroke, fill, Bézier handles,
    // architectural dimensions, vertex angles and the area label.
    // The renderer receives the active palette by injection (ColorTheme)
    // instead of reaching for a global singleton from inside the model.
    public class WallRenderer : Object
    {

        private ColorTheme color_theme;
        private ThemeColorSet palette;

        // Wall being painted by the current paint() call.
        private Wall wall;

        public WallRenderer(ColorTheme color_theme)
        {
            this.color_theme = color_theme;
        }

        // A vertex handle: a stroked circle of radius 5.
        private void paint_handle(Cairo.Context cr, double x, double y)
        {
            cr.arc(x, y, 5.0, 0, 2.0 * Math.PI);
            cr.stroke();
        }

        // Formats meters with adaptive precision:
        //   2.000 -> "2m"    2.500 -> "2.5m"    2.253 -> "2.25m"
        private string format_m(double meters)
        {
            double rounded = Math.round(meters * 100.0) / 100.0;
            if (Math.fabs(rounded - Math.round(rounded)) < 0.005) {
                return "%.0fm".printf(rounded);
            }
            double one_decimal = Math.round(rounded * 10.0) / 10.0;
            if (Math.fabs(rounded - one_decimal) < 0.005) {
                return "%.1fm".printf(rounded);
            }
            return "%.2fm".printf(rounded);
        }

        // Paints text centered at (center_x, center_y), rotated by angle
        // radians. The angle is normalized so the text is never upside down.
        private void paint_label(Cairo.Context cr, string text,
            double center_x, double center_y, double angle = 0.0)
        {
            double font_size = 11.0;
            double padding = 2.5;

            double normalized_angle = angle;
            while (normalized_angle > Math.PI / 2.0) {
                normalized_angle -= Math.PI;
            }
            while (normalized_angle < -Math.PI / 2.0) {
                normalized_angle += Math.PI;
            }

            cr.save();
            cr.select_font_face("Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.NORMAL);
            cr.set_font_size(font_size);

            Cairo.TextExtents text_extents;
            cr.text_extents(text, out text_extents);

            cr.translate(center_x, center_y);
            cr.rotate(normalized_angle);

            double text_x = -text_extents.x_bearing - text_extents.width / 2.0;
            double text_y = -text_extents.y_bearing - text_extents.height / 2.0;

            palette.label_background.apply(cr);
            cr.rectangle(text_x + text_extents.x_bearing - padding,
                text_y + text_extents.y_bearing - padding,
                text_extents.width + padding * 2.0,
                text_extents.height + padding * 2.0);
            cr.fill();

            palette.label_text.apply(cr);
            cr.move_to(text_x, text_y);
            cr.show_text(text);

            cr.restore();
        }

        public void paint(Cairo.Context cr, Wall wall_to_paint)
        {
            wall = wall_to_paint;
            int n = wall.vertex_count;
            if (n == 0) return;
            cr.save();
            palette = color_theme.active;

            cr.set_line_cap(Cairo.LineCap.ROUND);
            cr.set_line_join(Cairo.LineJoin.ROUND);

            if (wall.is_closed && n >= 3) {
                cr.move_to(wall.get_vertex_x(0), wall.get_vertex_y(0));
                for (int i=0; i<n-1; i++) paint_seg(cr, i, i+1);
                paint_seg(cr, n-1, 0);
                palette.wall_fill.apply(cr);
                cr.fill();
            }

            cr.set_line_width(Wall.WALL_LINE_W);
            if (wall.is_selected) {
                palette.wall_selected.apply(cr);
            } else {
                palette.wall_stroke.apply(cr);
            }
            if (n >= 2) {
                cr.move_to(wall.get_vertex_x(0), wall.get_vertex_y(0));
                for (int i=0; i<n-1; i++) paint_seg(cr, i, i+1);
                if (wall.is_closed) paint_seg(cr, n-1, 0);
                cr.stroke();
            }

            // Preview segment — red when blocked by a collision
            if (wall.is_drawing) {
                cr.save();
                double[] dash = { 6.0, 4.0 };
                cr.set_dash(dash, 0.0);
                if (wall.preview_blocked) {
                    palette.wall_preview_blocked.apply(cr);
                } else {
                    palette.wall_stroke.with_alpha(palette.wall_stroke.alpha * 0.6).apply(cr);
                }
                cr.move_to(wall.get_vertex_x(n-1), wall.get_vertex_y(n-1));
                cr.line_to(wall.cursor_x, wall.cursor_y);
                cr.stroke();
                cr.restore();
            }

            if (wall.is_drawing || (wall.is_selected && wall.vertex_handles_visible)) {
                cr.set_line_width(1.5);
                if (wall.is_selected) {
                    palette.handle_vertex_active.apply(cr);
                } else {
                    palette.handle_vertex.apply(cr);
                }
                for (int i=0; i<n; i++) {
                    if (i == wall.selected_vertex) {
                        palette.handle_vertex_active.apply(cr);
                        cr.arc(wall.get_vertex_x(i), wall.get_vertex_y(i), Wall.HANDLE_RADIUS+1.5, 0, 2.0*Math.PI);
                        cr.fill();
                    } else {
                        paint_handle(cr, wall.get_vertex_x(i), wall.get_vertex_y(i));
                    }
                }

                if (wall.is_drawing && n>=3 && wall.near_first_vertex(wall.cursor_x, wall.cursor_y)) {
                    if (wall.preview_blocked) {
                        palette.wall_preview_blocked.apply(cr);
                    } else {
                        palette.handle_vertex_snap.apply(cr);
                    }
                    cr.arc(wall.get_vertex_x(0), wall.get_vertex_y(0), Wall.HANDLE_RADIUS*2.0, 0, 2.0*Math.PI);
                    cr.fill();
                }
                if (!wall.is_drawing) paint_bezier_handles(cr);
            }

            paint_segment_labels(cr);
            paint_vertex_angles(cr);
            if (wall.is_closed && wall.area_square_meters>0.0) {
                double base_center_x=0.0, base_center_y=0.0;
                for (int i=0; i<n; i++) {
                    base_center_x+=wall.get_vertex_x(i); base_center_y+=wall.get_vertex_y(i);
                }
                paint_label(cr, "%.2f m²".printf(wall.area_square_meters),
                    base_center_x/n, base_center_y/n);
            }
            cr.restore();
        }

        private void paint_seg(Cairo.Context cr, int from, int to)
        {
            if (wall.get_vertex(from).bezier_outgoing_active || wall.get_vertex(to).bezier_incoming_active) {
                double cp1x=wall.get_vertex(from).bezier_outgoing_active
                    ?wall.get_vertex(from).control_outgoing_x:wall.get_vertex_x(from);
                double cp1y=wall.get_vertex(from).bezier_outgoing_active
                    ?wall.get_vertex(from).control_outgoing_y:wall.get_vertex_y(from);
                double cp2x=wall.get_vertex(to).bezier_incoming_active
                    ?wall.get_vertex(to).control_incoming_x:wall.get_vertex_x(to);
                double cp2y=wall.get_vertex(to).bezier_incoming_active
                    ?wall.get_vertex(to).control_incoming_y:wall.get_vertex_y(to);
                cr.curve_to(cp1x, cp1y, cp2x, cp2y, wall.get_vertex_x(to), wall.get_vertex_y(to));
            } else {
                cr.line_to(wall.get_vertex_x(to), wall.get_vertex_y(to));
            }
        }

        private void paint_bezier_handles(Cairo.Context cr)
        {
            for (int i=0; i<wall.vertex_count; i++) {
                if (!wall.get_vertex(i).bezier_incoming_active && !wall.get_vertex(i).bezier_outgoing_active) continue;
                cr.save();
                cr.set_line_width(0.8);
                palette.bezier_tangent_line.apply(cr);
                if (wall.get_vertex(i).bezier_outgoing_active) {
                    cr.move_to(wall.get_vertex_x(i), wall.get_vertex_y(i));
                    cr.line_to(wall.get_vertex(i).control_outgoing_x, wall.get_vertex(i).control_outgoing_y);
                }
                if (wall.get_vertex(i).bezier_incoming_active) {
                    cr.move_to(wall.get_vertex_x(i), wall.get_vertex_y(i));
                    cr.line_to(wall.get_vertex(i).control_incoming_x, wall.get_vertex(i).control_incoming_y);
                }
                cr.stroke();
                if (wall.get_vertex(i).bezier_outgoing_active)
                    paint_bez_dot(cr, wall.get_vertex(i).control_outgoing_x, wall.get_vertex(i).control_outgoing_y);
                if (wall.get_vertex(i).bezier_incoming_active)
                    paint_bez_dot(cr, wall.get_vertex(i).control_incoming_x, wall.get_vertex(i).control_incoming_y);
                cr.restore();
            }
        }

        private void paint_bez_dot(Cairo.Context cr, double x, double y)
        {
            palette = color_theme.active;
            cr.set_line_width(1.2);
            palette.bbox_handle_fill.apply(cr);
            cr.arc(x, y, Wall.BEZ_HANDLE_R, 0, 2.0*Math.PI); cr.fill();
            palette.bezier_handle_dot.apply(cr);
            cr.arc(x, y, Wall.BEZ_HANDLE_R, 0, 2.0*Math.PI); cr.stroke();
        }

        // Draws the interior angle (in degrees) at every vertex with two adjacent segments.
        private void paint_vertex_angles(Cairo.Context cr)
        {
            int n = wall.vertex_count;
            if (n < 2) return;

            double area_sign = 0.0;
            if (wall.is_closed && n >= 3) {
                double a = 0.0;
                for (int k = 0; k < n; k++) {
                    int kn = (k + 1) % n;
                    a += wall.get_vertex_x(k) * wall.get_vertex_y(kn) - wall.get_vertex_x(kn) * wall.get_vertex_y(k);
                }
                area_sign = (a >= 0) ? 1.0 : -1.0; // +1 = CCW, -1 = CW
            }

            for (int i = 0; i < n; i++) {
                int prev = (i > 0) ? i - 1 : (wall.is_closed ? n - 1 : -1);
                int next = (i < n - 1) ? i + 1 : (wall.is_closed ? 0 : -1);
                if (prev < 0 || next < 0) continue;

                double segment_a_x = wall.get_vertex_x(prev) - wall.get_vertex_x(i);
                double segment_a_y = wall.get_vertex_y(prev) - wall.get_vertex_y(i);
                double segment_b_x = wall.get_vertex_x(next) - wall.get_vertex_x(i);
                double segment_b_y = wall.get_vertex_y(next) - wall.get_vertex_y(i);
                double magnitude_a = Math.sqrt(segment_a_x*segment_a_x + segment_a_y*segment_a_y);
                double magnitude_b = Math.sqrt(segment_b_x*segment_b_x + segment_b_y*segment_b_y);
                if (magnitude_a < 1.0 || magnitude_b < 1.0) continue;

                double cos_a = (segment_a_x*segment_b_x + segment_a_y*segment_b_y)
                    / (magnitude_a * magnitude_b);
                double angle_deg = Math.acos(cos_a.clamp(-1.0, 1.0)) * 180.0 / Math.PI;
                if (angle_deg < 1.0) continue;

                // Bisectriz = suma de los vectores unitarios
                double unit_x = segment_a_x/magnitude_a + segment_b_x/magnitude_b;
                double unit_y = segment_a_y/magnitude_a + segment_b_y/magnitude_b;
                double ulen = Math.sqrt(unit_x*unit_x + unit_y*unit_y);

                if (ulen < 0.01) {

                    unit_x = -segment_a_y / magnitude_a;
                    unit_y =  segment_a_x / magnitude_a;
                    ulen = 1.0;
                } else {
                    unit_x /= ulen;  unit_y /= ulen;
                }

                if (wall.is_closed && area_sign != 0.0) {

                    double px = wall.get_vertex_x(i) - wall.get_vertex_x(prev);
                    double py = wall.get_vertex_y(i) - wall.get_vertex_y(prev);
                    double qx = wall.get_vertex_x(next) - wall.get_vertex_x(i);
                    double qy = wall.get_vertex_y(next) - wall.get_vertex_y(i);
                    double cross = px * qy - py * qx;
                    bool convex = (area_sign * cross) > 0;
                    if (!convex) {
                        unit_x = -unit_x; unit_y = -unit_y;
                    }
                }

                double arc_radius = 10.0;
                double angle_a    = Math.atan2(segment_a_y, segment_a_x);
                double angle_b    = Math.atan2(segment_b_y, segment_b_x);
                double angle_bisector = Math.atan2(unit_y, unit_x);       // bisectriz (interior)

                // Normalizar angle_b y angle_bisector en [angle_a, angle_a + 2π)
                // para decidir si barrer CCW o CW
                double normalized_a = angle_a;
                double normalized_b = angle_b;
                while (normalized_b < normalized_a) normalized_b += 2.0 * Math.PI;
                double normalized_m = angle_bisector;
                while (normalized_m < normalized_a) normalized_m += 2.0 * Math.PI;

                cr.save();
                cr.set_line_width(1.0);
                palette.angle_arc.apply(cr);

                cr.new_sub_path();  // evitar que Cairo conecte el punto actual con el arco
                if (normalized_m <= normalized_b) {
                    cr.arc(wall.get_vertex_x(i), wall.get_vertex_y(i), arc_radius, angle_a, angle_b);
                } else {
                    cr.arc_negative(wall.get_vertex_x(i), wall.get_vertex_y(i), arc_radius, angle_a, angle_b);
                }
                cr.stroke();
                cr.restore();

                // ── Etiqueta con el valor ──────────────────────────────────
                paint_label(cr, "%.1f°".printf(angle_deg),
                    wall.get_vertex_x(i) + unit_x * 20.0,
                    wall.get_vertex_y(i) + unit_y * 20.0,
                    0.0);
            }
        }

        // Architectural dimensions on the OUTSIDE of each segment: extension lines, a dimension line parallel to the segment, filled arrow heads and the measurement label.
        private void paint_segment_labels(Cairo.Context cr)
        {
            int n    = wall.vertex_count;
            int segment_count = wall.is_closed ? n : n - 1;

            double area_sign = 1.0;
            if (wall.is_closed && n >= 3) {
                double a = 0.0;
                for (int k = 0; k < n; k++) {
                    int kn = (k + 1) % n;
                    a += wall.get_vertex_x(k) * wall.get_vertex_y(kn) - wall.get_vertex_x(kn) * wall.get_vertex_y(k);
                }
                area_sign = (a >= 0) ? 1.0 : -1.0;
            }

            // Constantes de la cota
            const double OFF1    = 10.0;
            const double OFF2    =  12.0;
            const double EXT     =  3.0;
            const double ARR_LEN =  5.0; // longitud de la cabeza de flecha
            const double ARR_W   =  2.5; // semiancho de la cabeza de flecha

            for (int i = 0; i < segment_count; i++) {
                int to    = (i < n - 1) ? i + 1 : 0;
                double x1    = wall.get_vertex_x(i), y1 = wall.get_vertex_y(i);
                double x2    = wall.get_vertex_x(to), y2 = wall.get_vertex_y(to);
                double dx    = x2 - x1, dy = y2 - y1;
                double chord = Math.sqrt(dx*dx + dy*dy);
                if (chord < 30.0) continue;

                // Vector unitario a lo largo del segmento y perpendicular exterior
                double unit_x = dx / chord, unit_y = dy / chord;
                double normal_x = area_sign * unit_y, normal_y = -area_sign * unit_x;

                double dim_line_start_x = x1 + normal_x*OFF1, dim_line_start_y = y1 + normal_y*OFF1;
                double dim_line_end_x   = x2 + normal_x*OFF1, dim_line_end_y   = y2 + normal_y*OFF1;

                double label_x = (dim_line_start_x+dim_line_end_x)/2.0 + normal_x*OFF2;
                double label_y = (dim_line_start_y+dim_line_end_y)/2.0 + normal_y*OFF2;

                cr.save();
                cr.set_line_width(0.7);
                palette.dimension_line.apply(cr);

                cr.new_sub_path();
                cr.move_to(x1, y1);
                cr.line_to(x1 + normal_x*(OFF1+EXT), y1 + normal_y*(OFF1+EXT));
                cr.move_to(x2, y2);
                cr.line_to(x2 + normal_x*(OFF1+EXT), y2 + normal_y*(OFF1+EXT));
                cr.stroke();

                cr.move_to(dim_line_start_x, dim_line_start_y);
                cr.line_to(dim_line_end_x, dim_line_end_y);
                cr.stroke();

                // ── Flecha en dim_line_start, apunta hacia dim_line_end (+unit) ──
                cr.move_to(dim_line_start_x, dim_line_start_y);
                cr.line_to(dim_line_start_x - ARR_LEN*unit_x - ARR_W*unit_y,
                    dim_line_start_y - ARR_LEN*unit_y + ARR_W*unit_x);
                cr.line_to(dim_line_start_x - ARR_LEN*unit_x + ARR_W*unit_y,
                    dim_line_start_y - ARR_LEN*unit_y - ARR_W*unit_x);
                cr.close_path(); cr.fill();

                // ── Flecha en dim_line_end, apunta hacia dim_line_start (-unit) ──
                cr.move_to(dim_line_end_x, dim_line_end_y);
                cr.line_to(dim_line_end_x + ARR_LEN*unit_x - ARR_W*unit_y,
                    dim_line_end_y + ARR_LEN*unit_y + ARR_W*unit_x);
                cr.line_to(dim_line_end_x + ARR_LEN*unit_x + ARR_W*unit_y,
                    dim_line_end_y + ARR_LEN*unit_y - ARR_W*unit_x);
                cr.close_path(); cr.fill();

                cr.restore();

                // ── Etiqueta ──────────────────────────────────────────────
                paint_label(cr,
                    format_m(DrawingMath.convert_pixels_to_meters(wall.segment_arc_length(i, to))),
                    label_x, label_y, Math.atan2(dy, dx));
            }

            if (wall.is_drawing && n >= 1) {
                double pdx   = wall.cursor_x - wall.get_vertex_x(n-1);
                double pdy   = wall.cursor_y - wall.get_vertex_y(n-1);
                double plen  = Math.sqrt(pdx*pdx + pdy*pdy);
                if (plen >= 30.0) {
                    double pangle = Math.atan2(pdy, pdx);
                    double perpendicular_angle  = pangle - Math.PI / 2.0;
                    paint_label(cr, format_m(DrawingMath.convert_pixels_to_meters(plen)),
                        (wall.get_vertex_x(n-1)+wall.cursor_x)/2.0 + Math.cos(perpendicular_angle)*14.0,
                        (wall.get_vertex_y(n-1)+wall.cursor_y)/2.0 + Math.sin(perpendicular_angle)*14.0,
                        pangle);
                }
            }
        }
    }
}
