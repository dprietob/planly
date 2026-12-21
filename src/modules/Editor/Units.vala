using Planly.Domain;

namespace Planly.Editor {

    // Measurement system used by every label and input of the editor. It is
    // an application-wide preference; project files always store meters.
    public enum UnitSystem
    {
        METRIC = 0,
        IMPERIAL = 1
    }

    // Formats plan measurements in the user's unit system. Pure value
    // formatting: no widgets, no settings, so it is easy to test.
    public class Units : Object
    {

        public const double METERS_PER_INCH = 0.0254;
        public const double METERS_PER_FOOT = 0.3048;
        public const double SQUARE_METERS_PER_SQUARE_FOOT = 0.09290304;

        public UnitSystem system { get; private set; default = UnitSystem.METRIC; }

        public Units (UnitSystem system = UnitSystem.METRIC)
        {
            this.system = system;
        }

        public void use_system (UnitSystem system)
        {
            this.system = system;
        }

        // "3 m", "2.35 m", "10' 8.3\"".
        public string format_length (double meters)
        {
            if (system == UnitSystem.IMPERIAL) {
                return format_feet_and_inches (meters);
            }
            return "%s m".printf (format_metric (meters, 2));
        }

        // "12.5 m²" or "134.5 ft²".
        public string format_area (double square_meters)
        {
            if (system == UnitSystem.IMPERIAL) {
                double square_feet = square_meters / SQUARE_METERS_PER_SQUARE_FOOT;
                return "%s ft²".printf (format_metric (square_feet, 1));
            }
            return "%s m²".printf (format_metric (square_meters, 2));
        }

        // "90°", "45.5°".
        public string format_angle (double degrees)
        {
            return "%s°".printf (format_metric (degrees, 1));
        }

        // Bare coordinates, without a unit: "3.25" or "10' 8\"".
        public string format_coordinate (double meters)
        {
            if (system == UnitSystem.IMPERIAL) {
                return format_feet_and_inches (meters);
            }
            return format_metric (meters, 2);
        }

        // How far a piece sticks out of a room: always in centimetres for
        // metric and inches for imperial, as requested by the warnings.
        public string format_excess (double meters)
        {
            double value = system == UnitSystem.IMPERIAL
                ? meters / METERS_PER_INCH : meters * 100.0;
            string unit = system == UnitSystem.IMPERIAL ? "in" : "cm";
            return "%s %s".printf (format_metric (Math.fabs (value), 1), unit);
        }

        // Area unit without a number: "m²" or "ft²".
        public string area_suffix ()
        {
            return system == UnitSystem.IMPERIAL ? "ft²" : "m²";
        }

        // Monetary amounts always use two decimals; the currency is a
        // presentation detail that can become a preference later.
        public string format_price (double amount)
        {
            return "%.2f €".printf (amount);
        }

        // Prices are stored per square meter; imperial users see and edit
        // the equivalent per square foot.
        public double display_price_per_area (double price_per_square_meter)
        {
            return system == UnitSystem.IMPERIAL
                ? price_per_square_meter * SQUARE_METERS_PER_SQUARE_FOOT
                : price_per_square_meter;
        }

        public double price_per_area_from_display (double displayed_price)
        {
            return system == UnitSystem.IMPERIAL
                ? displayed_price / SQUARE_METERS_PER_SQUARE_FOOT
                : displayed_price;
        }

        // Prices per running meter, shown per foot in imperial mode while the
        // model keeps euros per meter.
        public double display_price_per_length (double price_per_meter)
        {
            return system == UnitSystem.IMPERIAL
                ? price_per_meter * METERS_PER_FOOT : price_per_meter;
        }

        public double price_per_length_from_display (double displayed_price)
        {
            return system == UnitSystem.IMPERIAL
                ? displayed_price / METERS_PER_FOOT : displayed_price;
        }

        public string length_rate_suffix ()
        {
            return system == UnitSystem.IMPERIAL ? "€/ft" : "€/m";
        }

        // "20 €/m²" or "1.86 €/ft²" from a per-square-meter model value.
        public string format_price_per_area (double price_per_square_meter)
        {
            return "%s/%s".printf (
                format_price (display_price_per_area (price_per_square_meter)),
                area_suffix ());
        }

        // "20 €/m" or "6.10 €/ft" from a per-meter model value.
        public string format_price_per_length (double price_per_meter)
        {
            return "%s/%s".printf (
                format_price (display_price_per_length (price_per_meter)),
                length_suffix ());
        }

        // Currency unit shown next to an editable price field.
        public string price_suffix ()
        {
            return "€";
        }

        // Length unit shown next to an editable field.
        public string length_suffix ()
        {
            return system == UnitSystem.IMPERIAL ? "ft" : "m";
        }

        // Thickness unit shown next to an editable field.
        public string thickness_suffix ()
        {
            return system == UnitSystem.IMPERIAL ? "in" : "cm";
        }

        // Numeric value to show in a length field. The model stays in
        // meters; only the presentation changes.
        public double display_length (double meters)
        {
            return system == UnitSystem.IMPERIAL ? meters / METERS_PER_FOOT : meters;
        }

        public double length_from_display (double value)
        {
            return system == UnitSystem.IMPERIAL ? value * METERS_PER_FOOT : value;
        }

        public double display_thickness (double meters)
        {
            return system == UnitSystem.IMPERIAL
                ? meters / METERS_PER_INCH : meters * 100.0;
        }

        public double thickness_from_display (double value)
        {
            return system == UnitSystem.IMPERIAL
                ? value * METERS_PER_INCH : value / 100.0;
        }

        // Parses a length typed by the user. Accepts a plain number in the
        // active unit, or an explicit unit suffix: "2.5m", "250cm", "10ft",
        // "120in", "8' 6\"".
        public double parse_length (string text, out bool succeeded)
        {
            string value = text.strip ().down ();
            succeeded = false;
            if (value.length == 0) {
                return 0.0;
            }

            // Feet and inches: 8' 6" or 8'6".
            int apostrophe = value.index_of ("'");
            if (apostrophe >= 0) {
                string feet_text = value.substring (0, apostrophe).strip ();
                string inches_text = value.substring (apostrophe + 1).strip ();
                double feet = 0.0;
                if (feet_text.length > 0 && !double.try_parse (feet_text, out feet)) {
                    return 0.0;
                }

                double inches = 0.0;
                if (inches_text.has_suffix ("\"")) {
                    inches_text = inches_text.substring (0, inches_text.length - 1).strip ();
                }
                if (inches_text.length > 0 && !double.try_parse (inches_text, out inches)) {
                    return 0.0;
                }
                succeeded = true;
                return feet * METERS_PER_FOOT + inches * METERS_PER_INCH;
            }

            double scale = 1.0;
            if (value.has_suffix ("mm")) {
                scale = 0.001;
                value = value.substring (0, value.length - 2);
            } else if (value.has_suffix ("cm")) {
                scale = 0.01;
                value = value.substring (0, value.length - 2);
            } else if (value.has_suffix ("km")) {
                scale = 1000.0;
                value = value.substring (0, value.length - 2);
            } else if (value.has_suffix ("in") || value.has_suffix ("\"")) {
                scale = METERS_PER_INCH;
                value = value.substring (0, value.length - 2);
            } else if (value.has_suffix ("ft")) {
                scale = METERS_PER_FOOT;
                value = value.substring (0, value.length - 2);
            } else if (value.has_suffix ("m")) {
                scale = 1.0;
                value = value.substring (0, value.length - 1);
            } else if (value.has_suffix ("'")) {
                scale = METERS_PER_FOOT;
                value = value.substring (0, value.length - 1);
            } else {
                scale = system == UnitSystem.IMPERIAL ? METERS_PER_FOOT : 1.0;
            }

            double number = 0.0;
            if (!double.try_parse (value.strip (), out number)) {
                return 0.0;
            }
            succeeded = true;
            return number * scale;
        }

        // Rounds to the given decimals and removes trailing zeros, so labels
        // read "3 m" instead of "3.00 m".
        private static string format_metric (double value, int decimals)
        {
            string text = ("%." + decimals.to_string () + "f").printf (value);
            return trim_zeros (text);
        }

        private static string trim_zeros (string text)
        {
            if (text.index_of (".") < 0) {
                return text;
            }
            int end = text.length;
            while (end > 0 && text[end - 1] == '0') {
                end--;
            }
            if (end > 0 && text[end - 1] == '.') {
                end--;
            }
            return text.substring (0, end);
        }

        private static string format_feet_and_inches (double meters)
        {
            double total_inches = Math.fabs (meters) / METERS_PER_INCH;
            int feet = (int) Math.floor (total_inches / 12.0);
            double inches = total_inches - feet * 12.0;
            string sign = meters < 0.0 ? "-" : "";

            if (Math.fabs (inches) < 0.05) {
                return "%s%d'".printf (sign, feet);
            }
            if (feet == 0) {
                return "%s%s\"".printf (sign, format_metric (inches, 1));
            }
            return "%s%d' %s\"".printf (sign, feet, format_metric (inches, 1));
        }
    }
}
