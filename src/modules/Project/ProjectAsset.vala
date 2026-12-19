namespace Planly.Project {

    // A custom model or texture used by a project. Its identity is the
    // SHA-256 of the payload, which lets the project file, the global asset
    // library and other projects share the same blob without duplication.
    public class ProjectAsset : Object
    {

        public string hash { get; private set; }
        public string file_name { get; private set; }
        public uint8[] data { get; private set; }

        public ProjectAsset (string file_name, uint8[] data)
        {
            this.file_name = file_name.length > 0 ? file_name : "asset";
            this.data = data;
            this.hash = sha256_hex (data);
        }

        // Reconstructs an asset whose checksum is already known (for example
        // while loading an archive). Callers validate the hash before using
        // this constructor.
        public ProjectAsset.with_hash (string hash, string file_name,
            uint8[] data)
        {
            this.hash = hash;
            this.file_name = file_name.length > 0 ? file_name : "asset";
            this.data = data;
        }

        public uint64 size {
            get {
                return data.length;
            }
        }

        public static string sha256_hex (uint8[] data)
        {
            return GLib.Checksum.compute_for_data (
                GLib.ChecksumType.SHA256, data);
        }

        public static bool is_valid_hash (string hash)
        {
            if (hash.length != 64) {
                return false;
            }
            for (int index = 0; index < hash.length; index++) {
                char character = hash[index];
                bool digit = character >= '0' && character <= '9';
                bool lower = character >= 'a' && character <= 'f';
                if (!digit && !lower) {
                    return false;
                }
            }
            return true;
        }
    }
}
