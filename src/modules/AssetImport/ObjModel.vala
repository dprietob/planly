namespace Planly.AssetImport {

    // One drawable piece of an imported model: a triangle mesh and the
    // diffuse color of the material it uses. The renderer draws one part per
    // material, which keeps texture and color switches low.
    public class ObjPart : Object
    {
        public string name { get; private set; }
        public Geometry.MeshData mesh { get; private set; }
        public Geometry.Vec3 diffuse_color { get; set; default = Geometry.Vec3 (0.8f, 0.8f, 0.8f); }

        public ObjPart (string name, Geometry.MeshData mesh)
        {
            this.name = name;
            this.mesh = mesh;
        }
    }

    // A furniture model read from Wavefront OBJ. Planly ships its own models
    // and lets people import theirs, and OBJ is what IKEA and most free
    // libraries publish, so the parser is small and dependency-free: no
    // Assimp, no Flatpak module, no network.
    //
    // Supported: v, vt, vn, f (with positive or negative indices, polygons
    // fan-triangulated), usemtl, mtllib, and the Kd diffuse color of MTL.
    // Normals are smoothed across welded vertices when the file does not
    // provide its own.
    public class ObjModel : Object
    {

        public GLib.GenericArray<ObjPart> parts { get; private set; }

        public ObjModel ()
        {
            parts = new GLib.GenericArray<ObjPart> ();
        }

        public bool is_empty {
            get {
                return parts.length == 0;
            }
        }

        public int triangle_count {
            get {
                int total = 0;
                for (uint i = 0; i < parts.length; i++) {
                    total += parts[i].mesh.triangle_count;
                }
                return total;
            }
        }

        // Axis-aligned bounds of every part, in the model's own coordinates.
        public void bounds (out Geometry.Vec3 minimum, out Geometry.Vec3 maximum)
        {
            minimum = Geometry.Vec3.zero ();
            maximum = Geometry.Vec3.zero ();
            bool first = true;
            for (uint i = 0; i < parts.length; i++) {
                Geometry.Vec3 part_minimum;
                Geometry.Vec3 part_maximum;
                parts[i].mesh.bounds (out part_minimum, out part_maximum);
                if (first) {
                    minimum = part_minimum;
                    maximum = part_maximum;
                    first = false;
                } else {
                    minimum = Geometry.Vec3 (
                        Math.fminf (minimum.x, part_minimum.x),
                        Math.fminf (minimum.y, part_minimum.y),
                        Math.fminf (minimum.z, part_minimum.z));
                    maximum = Geometry.Vec3 (
                        Math.fmaxf (maximum.x, part_maximum.x),
                        Math.fmaxf (maximum.y, part_maximum.y),
                        Math.fmaxf (maximum.z, part_maximum.z));
                }
            }
        }

        // Reads and parses a file from disk. Material libraries are resolved
        // relative to the model's directory.
        public static ObjModel? load_file (string path, out string? error)
        {
            error = null;
            string contents;
            try {
                FileUtils.get_contents (path, out contents);
            } catch (FileError file_error) {
                error = file_error.message;
                return null;
            }
            return parse (contents, Path.get_dirname (path), out error);
        }

        // Parses OBJ text whose material libraries travel with the model
        // (for example, decoded from a self-contained project asset).
        // Material names in mtllib are matched against the supplied table
        // keyed by the file name written in the OBJ.
        public static ObjModel? parse_with_materials (string contents,
            GLib.HashTable<string, string>? embedded_materials,
            out string? error)
        {
            return parse_internal (contents, null, embedded_materials,
                out error);
        }

        // Parses OBJ text. material_directory may be null or empty when the
        // text has no mtllib; external materials are then ignored.
        public static ObjModel? parse (string contents, string? material_directory, out string? error)
        {
            return parse_internal (contents, material_directory, null,
                out error);
        }

        private static ObjModel? parse_internal (string contents,
            string? material_directory,
            GLib.HashTable<string, string>? embedded_materials,
            out string? error)
        {
            error = null;

            var positions = new Geometry.Vec3[0];
            var texture_coordinates = new Geometry.Vec2[0];
            var normals = new Geometry.Vec3[0];
            var material_files = new string[0];
            var part_builders = new ObjPartBuilder[0];
            ObjPartBuilder? current = null;

            var lines = contents.split ("\n");
            foreach (var raw_line in lines) {
                var line = raw_line.replace ("\t", " ").strip ();
                if (line.length == 0 || line.has_prefix ("#")) {
                    continue;
                }

                var tokens = split_tokens (line);
                if (tokens.length == 0) {
                    continue;
                }

                switch (tokens[0]) {
                case "v":
                    if (tokens.length >= 4) {
                        positions += Geometry.Vec3 (parse_float (tokens[1]),
                            parse_float (tokens[2]), parse_float (tokens[3]));
                    }
                    break;
                case "vt":
                    if (tokens.length >= 3) {
                        texture_coordinates += Geometry.Vec2 (parse_float (tokens[1]),
                            parse_float (tokens[2]));
                    }
                    break;
                case "vn":
                    if (tokens.length >= 4) {
                        normals += Geometry.Vec3 (parse_float (tokens[1]),
                            parse_float (tokens[2]), parse_float (tokens[3]));
                    }
                    break;
                case "usemtl":
                    current = new ObjPartBuilder (tokens.length >= 2 ? tokens[1] : "default");
                    part_builders += current;
                    break;
                case "mtllib":
                    if (tokens.length >= 2) {
                        material_files += tokens[1];
                    }
                    break;
                case "f":
                    if (tokens.length < 4) {
                        break;
                    }
                    if (current == null) {
                        current = new ObjPartBuilder ("default");
                        part_builders += current;
                    }
                    var face = new uint[0];
                    for (int token_index = 1; token_index < tokens.length; token_index++) {
                        uint? vertex = current.resolve (tokens[token_index],
                            positions, texture_coordinates, normals);
                        if (vertex != null) {
                            face += vertex;
                        }
                    }
                    if (face.length >= 3) {
                        for (int fan = 1; fan + 1 < face.length; fan++) {
                            current.mesh.add_triangle (face[0], face[fan], face[fan + 1]);
                        }
                    }
                    break;
                default:
                    break;
                }
            }

            if (part_builders.length == 0) {
                error = "The file does not contain any face.";
                return null;
            }

            var materials = load_materials (material_files,
                material_directory, embedded_materials);
            var model = new ObjModel ();
            foreach (var builder in part_builders) {
                builder.finish_normals ();
                var part = new ObjPart (builder.name, builder.mesh);
                Geometry.Vec3? color = materials.lookup (builder.name);
                if (color != null) {
                    part.diffuse_color = color;
                }
                model.parts.add (part);
            }
            return model;
        }

        private static string[] split_tokens (string line)
        {
            var words = line.split (" ");
            var tokens = new string[0];
            foreach (var word in words) {
                if (word.length > 0) {
                    tokens += word;
                }
            }
            return tokens;
        }

        private static float parse_float (string token)
        {
            return (float) double.parse (token);
        }

        private static GLib.HashTable<string, Geometry.Vec3?> load_materials (
            string[] files, string? directory,
            GLib.HashTable<string, string>? embedded)
        {
            var materials = new GLib.HashTable<string, Geometry.Vec3?> (str_hash, str_equal);
            if (files.length == 0) {
                return materials;
            }

            foreach (var file in files) {
                string? contents = null;
                if (embedded != null && embedded.contains (file)) {
                    contents = embedded.lookup (file);
                } else if (directory != null && directory.length > 0) {
                    try {
                        FileUtils.get_contents (Path.build_filename (directory, file), out contents);
                    } catch (FileError file_error) {
                        continue;
                    }
                }
                if (contents == null) {
                    continue;
                }

                string? current = null;
                foreach (var raw_line in contents.split ("\n")) {
                    var line = raw_line.strip ();
                    if (line.length == 0 || line.has_prefix ("#")) {
                        continue;
                    }
                    var tokens = split_tokens (line);
                    if (tokens.length == 0) {
                        continue;
                    }
                    if (tokens[0] == "newmtl" && tokens.length >= 2) {
                        current = tokens[1];
                    } else if (tokens[0] == "Kd" && tokens.length >= 4 && current != null) {
                        materials.insert (current, Geometry.Vec3 (
                            parse_float (tokens[1]), parse_float (tokens[2]), parse_float (tokens[3])));
                    }
                }
            }
            return materials;
        }
    }

    // Accumulates the vertices and triangles of one material while the file
    // is being read. Welding by position/uv/normal keeps furniture from
    // exploding into one vertex per triangle.
    private class ObjPartBuilder : Object
    {

        public string name;
        public Geometry.MeshData mesh;
        private GLib.HashTable<string, uint> vertex_ids;
        private GLib.GenericArray<bool> has_supplied_normal;

        public ObjPartBuilder (string name)
        {
            this.name = name;
            mesh = new Geometry.MeshData ();
            vertex_ids = new GLib.HashTable<string, uint> (str_hash, str_equal);
            has_supplied_normal = new GLib.GenericArray<bool> ();
        }

        public uint? resolve (string token, Geometry.Vec3[] positions,
            Geometry.Vec2[] texture_coordinates, Geometry.Vec3[] normals)
        {
            var indices = token.split ("/");
            int position_index = parse_index (indices.length > 0 ? indices[0] : "", positions.length);
            if (position_index < 0) {
                return null;
            }
            int texture_index = indices.length > 1 ? parse_index (indices[1], texture_coordinates.length) : -1;
            int normal_index = indices.length > 2 ? parse_index (indices[2], normals.length) : -1;

            string key = "%d/%d/%d".printf (position_index, texture_index, normal_index);
            if (vertex_ids.contains (key)) {
                return vertex_ids.lookup (key);
            }

            var texture = texture_index >= 0
                ? texture_coordinates[texture_index]
                : Geometry.Vec2 (0.0f, 0.0f);
            var normal = normal_index >= 0
                ? normals[normal_index]
                : Geometry.Vec3.zero ();

            uint vertex = mesh.add_vertex (positions[position_index], normal, texture.u, texture.v);
            vertex_ids.insert (key, vertex);
            has_supplied_normal.add (normal_index >= 0);
            return vertex;
        }

        // One-based OBJ indices; negative values count from the end.
        private static int parse_index (string token, int count)
        {
            if (token.length == 0) {
                return -1;
            }
            int value = int.parse (token);
            if (value > 0) {
                return value <= count ? value - 1 : -1;
            }
            if (value < 0) {
                int from_end = count + value;
                return from_end >= 0 ? from_end : -1;
            }
            return -1;
        }

        // Fills in the normals the file did not provide by accumulating the
        // area-weighted normal of every triangle that touches each vertex.
        public void finish_normals ()
        {
            int vertex_count = mesh.vertex_count;
            if (vertex_count == 0) {
                return;
            }

            var sums = new float[vertex_count * 3];
            for (int triangle = 0; triangle + 2 < mesh.index_count; triangle += 3) {
                uint a = mesh.index_at (triangle);
                uint b = mesh.index_at (triangle + 1);
                uint c = mesh.index_at (triangle + 2);
                var normal = triangle_normal (a, b, c);
                add_normal (sums, a, normal);
                add_normal (sums, b, normal);
                add_normal (sums, c, normal);
            }

            for (int vertex = 0; vertex < vertex_count; vertex++) {
                if (has_supplied_normal.get (vertex)) {
                    continue;
                }
                var normal = Geometry.Vec3 (sums[vertex * 3], sums[vertex * 3 + 1], sums[vertex * 3 + 2]);
                mesh.set_normal (vertex, normal.length_squared () <= 1e-12f
                    ? Geometry.Vec3.up () : normal.normalized ());
            }
        }

        private Geometry.Vec3 triangle_normal (uint a, uint b, uint c)
        {
            var first = mesh.position_at ((int) a);
            var second = mesh.position_at ((int) b);
            var third = mesh.position_at ((int) c);
            return second.subtract (first).cross (third.subtract (first));
        }

        private static void add_normal (float[] sums, uint vertex, Geometry.Vec3 normal)
        {
            sums[vertex * 3] += normal.x;
            sums[vertex * 3 + 1] += normal.y;
            sums[vertex * 3 + 2] += normal.z;
        }
    }
}
