using Planly.Domain;

namespace Planly.Project {

    // Reads and writes .planly project files: a ZIP container holding a
    // versioned manifest.json plus one entry per custom asset under
    // assets/<sha256>. Saving is atomic and loading installs missing assets
    // into the per-user global library so other projects can reuse them.
    public class ProjectStore : Object
    {

        public const string EXTENSION = ".planly";
        public const string MANIFEST_ENTRY = "manifest.json";
        public const string ASSETS_PREFIX = "assets/";
        public const string APPLICATION_ID = "io.github.dprietob.planly";

        public string library_directory { get; private set; }

        public ProjectStore (string? library_directory = null)
        {
            this.library_directory = library_directory
                ?? default_library_directory ();
        }

        public static string default_library_directory ()
        {
            return Path.build_filename (Environment.get_user_data_dir (),
                APPLICATION_ID, "library");
        }

        // Appends the project extension when the user did not type it.
        public static string ensure_extension (string path)
        {
            if (path.down ().has_suffix (EXTENSION)) {
                return path;
            }
            return path + EXTENSION;
        }

        public static string asset_entry_name (string hash)
        {
            return ASSETS_PREFIX + hash;
        }

        public bool save (string path, FloorPlan plan, ProjectAsset[] assets,
            out string error)
        {
            error = "";
            if (path.length == 0) {
                error = _("No file name was given.");
                return false;
            }
            if (plan == null) {
                error = _("There is no plan to save.");
                return false;
            }

            // Deduplicate and validate assets before building the manifest so
            // the manifest and the archive entries always agree.
            ProjectAsset[] unique_assets = {};
            var seen = new GLib.HashTable<string, bool> (str_hash, str_equal);
            foreach (var asset in assets) {
                if (asset == null) {
                    continue;
                }
                if (!ProjectAsset.is_valid_hash (asset.hash)) {
                    error = _("An asset has an invalid SHA-256 hash.");
                    return false;
                }
                string actual = ProjectAsset.sha256_hex (asset.data);
                if (actual != asset.hash) {
                    error = _("Asset \"%s\" does not match its checksum.").printf (
                        asset.file_name);
                    return false;
                }
                if ((uint64) asset.data.length > (uint64) uint32.MAX) {
                    error = _("Asset \"%s\" is too large for a project file.").printf (
                        asset.file_name);
                    return false;
                }
                if (seen.contains (asset.hash)) {
                    continue;
                }
                seen.insert (asset.hash, true);
                unique_assets += asset;
            }

            string manifest = ProjectSerializer.serialize (plan, unique_assets);
            var writer = ZipArchive.create_writer ();
            if (!writer.add_file (MANIFEST_ENTRY, manifest.data, true, out error)) {
                return false;
            }
            foreach (var asset in unique_assets) {
                if (!writer.add_file (asset_entry_name (asset.hash), asset.data,
                    true, out error)) {
                    return false;
                }
            }

            uint8[]? archive = writer.to_bytes (out error);
            if (archive == null) {
                return false;
            }
            return atomic_write (path, archive, out error);
        }

        public bool load (string path, out FloorPlan? plan,
            out ProjectAsset[] assets, out string error)
        {
            plan = null;
            assets = {};
            error = "";

            var archive = ZipArchive.load (path, out error);
            if (archive == null) {
                return false;
            }
            if (!archive.contains (MANIFEST_ENTRY)) {
                error = _("The project file does not contain a manifest.");
                return false;
            }
            uint8[] manifest_data = {};
            if (!archive.read (MANIFEST_ENTRY, out manifest_data, out error)) {
                return false;
            }
            if (!ProjectSerializer.is_valid_utf8 (manifest_data)) {
                error = _("The project manifest is not valid UTF-8.");
                return false;
            }
            string manifest_text = ProjectSerializer.bytes_to_string (manifest_data);

            FloorPlan? loaded_plan;
            ProjectAssetRef[] asset_refs;
            if (!ProjectSerializer.deserialize (manifest_text, out loaded_plan,
                out asset_refs, out error)) {
                return false;
            }

            ProjectAsset[] loaded_assets = {};
            foreach (var asset_ref in asset_refs) {
                var asset = load_asset (archive, asset_ref, out error);
                if (asset == null) {
                    return false;
                }
                loaded_assets += asset;
            }

            plan = loaded_plan;
            assets = loaded_assets;
            return true;
        }

        private ProjectAsset? load_asset (ZipArchive archive,
            ProjectAssetRef asset_ref, out string error)
        {
            error = "";
            string library_path = Path.build_filename (library_directory,
                asset_ref.hash);
            uint8[]? data = null;
            bool from_library = false;

            // Prefer an already installed, checksum-valid copy from the
            // global library, matching the import flow described by the
            // project specification.
            if (FileUtils.test (library_path, FileTest.EXISTS)) {
                try {
                    uint8[] existing;
                    if (FileUtils.get_data (library_path, out existing)
                        && ProjectAsset.sha256_hex (existing) == asset_ref.hash) {
                        data = existing;
                        from_library = true;
                    }
                } catch (GLib.Error library_error) {
                    // A corrupt or unreadable library file falls back to the
                    // embedded copy below.
                }
            }

            if (data == null) {
                string entry_name = asset_entry_name (asset_ref.hash);
                if (!archive.contains (entry_name)) {
                    error = _("The project is missing its embedded asset \"%s\".").printf (
                        asset_ref.name);
                    return null;
                }
                uint8[] embedded;
                if (!archive.read (entry_name, out embedded, out error)) {
                    return null;
                }
                data = embedded;
                if (ProjectAsset.sha256_hex (data) != asset_ref.hash) {
                    error = _("Embedded asset \"%s\" does not match its checksum.").printf (
                        asset_ref.name);
                    return null;
                }
            }

            if ((uint64) data.length != asset_ref.size) {
                error = _("Asset \"%s\" does not match the size recorded in the manifest.").printf (
                    asset_ref.name);
                return null;
            }

            if (!from_library) {
                if (!install_in_library (asset_ref.hash, data, out error)) {
                    error = _("Could not install asset \"%s\" into the library: %s").printf (
                        asset_ref.name, error);
                    return null;
                }
            }

            return new ProjectAsset.with_hash (asset_ref.hash, asset_ref.name,
                data);
        }

        private bool install_in_library (string hash, uint8[] data,
            out string error)
        {
            error = "";
            string path = Path.build_filename (library_directory, hash);
            if (FileUtils.test (path, FileTest.EXISTS)) {
                try {
                    uint8[] existing;
                    if (FileUtils.get_data (path, out existing)
                        && ProjectAsset.sha256_hex (existing) == hash) {
                        return true;
                    }
                } catch (GLib.Error library_error) {
                    // Rewrite the corrupted entry below.
                }
            }
            return atomic_write (path, data, out error);
        }

        // Writes through a temporary file in the destination directory and
        // renames it into place, so an interrupted save never leaves a
        // truncated project behind.
        private static bool atomic_write (string path, uint8[] data,
            out string error)
        {
            error = "";
            string directory = Path.get_dirname (path);
            if (DirUtils.create_with_parents (directory, 0755) != 0) {
                error = _("Could not create the folder \"%s\".").printf (directory);
                return false;
            }

            string temporary_path = Path.build_filename (directory,
                ".planly-XXXXXX");
            int descriptor = Posix.mkstemp (temporary_path);
            if (descriptor < 0) {
                error = _("Could not create a temporary file.");
                return false;
            }
            Posix.close (descriptor);

            bool renamed = false;
            try {
                FileUtils.set_data (temporary_path, data);
                renamed = FileUtils.rename (temporary_path, path) == 0;
            } catch (GLib.Error write_error) {
                error = _("Could not write the project file: %s").printf (
                    write_error.message);
            }
            if (!renamed) {
                FileUtils.unlink (temporary_path);
                if (error.length == 0) {
                    error = _("Could not write the project file.");
                }
                return false;
            }
            return true;
        }
    }
}
