using Planly.Project;

namespace PlanlyTests {

    private uint8[] project_string_bytes (string text)
    {
        uint8[] bytes = new uint8[text.length];
        for (int index = 0; index < text.length; index++) {
            bytes[index] = (uint8) text[index];
        }
        return bytes;
    }

    private bool project_bytes_equal (uint8[] first, uint8[] second)
    {
        if (first.length != second.length) {
            return false;
        }
        for (int index = 0; index < first.length; index++) {
            if (first[index] != second[index]) {
                return false;
            }
        }
        return true;
    }

    private uint8[] project_slice (uint8[] data, int start, int length)
    {
        uint8[] copy = new uint8[length];
        for (int index = 0; index < length; index++) {
            copy[index] = data[start + index];
        }
        return copy;
    }

    private int project_find_bytes (uint8[] data, uint8[] needle, int from = 0)
    {
        if (needle.length == 0) {
            return from;
        }
        for (int start = from; start + needle.length <= data.length; start++) {
            bool match = true;
            for (int offset = 0; offset < needle.length; offset++) {
                if (data[start + offset] != needle[offset]) {
                    match = false;
                    break;
                }
            }
            if (match) {
                return start;
            }
        }
        return -1;
    }

    private void project_replace_bytes (ref uint8[] data, uint8[] from,
        uint8[] to)
    {
        int position = project_find_bytes (data, from, 0);
        while (position >= 0) {
            for (int offset = 0; offset < to.length; offset++) {
                data[position + offset] = to[offset];
            }
            position = project_find_bytes (data, from, position + to.length);
        }
    }

    private void project_write_u32 (uint8[] data, int offset, uint32 value)
    {
        data[offset] = (uint8) (value & 0xff);
        data[offset + 1] = (uint8) ((value >> 8) & 0xff);
        data[offset + 2] = (uint8) ((value >> 16) & 0xff);
        data[offset + 3] = (uint8) ((value >> 24) & 0xff);
    }

    private string project_temp_directory (string prefix)
    {
        string? directory = null;
        try {
            directory = DirUtils.make_tmp (prefix);
        } catch (GLib.Error error) {
            GLib.assert_not_reached ();
        }
        return directory != null ? directory : "";
    }

    private void project_remove_tree (string path)
    {
        if (!FileUtils.test (path, FileTest.EXISTS)) {
            return;
        }
        if (FileUtils.test (path, FileTest.IS_DIR)) {
            try {
                var dir = Dir.open (path);
                string? name;
                while ((name = dir.read_name ()) != null) {
                    project_remove_tree (Path.build_filename (path, name));
                }
            } catch (GLib.FileError error) {
                // Best-effort cleanup of test directories.
            }
            DirUtils.remove (path);
        } else {
            FileUtils.unlink (path);
        }
    }

    private uint8[]? project_sample_zip_bytes ()
    {
        var writer = ZipArchive.create_writer ();
        string error = "";
        GLib.assert_true (writer.add_file ("file.txt",
            project_string_bytes ("sample payload"), true, out error));
        uint8[]? bytes = writer.to_bytes (out error);
        GLib.assert_true (bytes != null);
        return bytes;
    }

    public void add_zip_archive_tests ()
    {
        GLib.Test.add_func ("/project/zip_stored_round_trip", () => {
            var writer = ZipArchive.create_writer ();
            string error = "";
            uint8[] hello = project_string_bytes ("hello world");
            uint8[] empty = new uint8[0];
            uint8[] binary = new uint8[256];
            for (int index = 0; index < binary.length; index++) {
                binary[index] = (uint8) (255 - index);
            }
            GLib.assert_true (writer.add_file ("hello.txt", hello, false,
                out error));
            GLib.assert_true (writer.add_file ("empty.bin", empty, false,
                out error));
            GLib.assert_true (writer.add_file ("dir/binary.dat", binary, false,
                out error));
            uint8[]? archive = writer.to_bytes (out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                return;
            }
            GLib.assert_true (error.length == 0);

            var zip = ZipArchive.from_bytes (archive, out error);
            GLib.assert_true (zip != null);
            if (zip == null) {
                return;
            }
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, zip.entry_count);
            var names = zip.names ();
            GLib.assert_cmpint (3, GLib.CompareOperator.EQ, names.length);
            GLib.assert_true (names[0] == "dir/binary.dat");
            GLib.assert_true (names[1] == "empty.bin");
            GLib.assert_true (names[2] == "hello.txt");
            GLib.assert_true (zip.contains ("hello.txt"));
            GLib.assert_false (zip.contains ("missing.txt"));
            GLib.assert_cmpuint (256, GLib.CompareOperator.EQ,
                zip.uncompressed_size ("dir/binary.dat"));

            // Local header: UTF-8 flag set, stored method.
            GLib.assert_cmpuint (0x50, GLib.CompareOperator.EQ, archive[0]);
            GLib.assert_cmpuint (0x4b, GLib.CompareOperator.EQ, archive[1]);
            GLib.assert_cmpuint (0x00, GLib.CompareOperator.EQ, archive[6]);
            GLib.assert_cmpuint (0x08, GLib.CompareOperator.EQ, archive[7]);
            GLib.assert_cmpuint (0, GLib.CompareOperator.EQ, archive[8]);
            GLib.assert_cmpuint (0, GLib.CompareOperator.EQ, archive[9]);

            uint8[] read_hello = {};
            GLib.assert_true (zip.read ("hello.txt", out read_hello, out error));
            GLib.assert_true (project_bytes_equal (hello, read_hello));
            uint8[] read_empty = {};
            GLib.assert_true (zip.read ("empty.bin", out read_empty, out error));
            GLib.assert_cmpint (0, GLib.CompareOperator.EQ, read_empty.length);
            uint8[] read_binary = {};
            GLib.assert_true (zip.read ("dir/binary.dat", out read_binary,
                out error));
            GLib.assert_true (project_bytes_equal (binary, read_binary));
        });

        GLib.Test.add_func ("/project/zip_deflate_round_trip", () => {
            var builder = new StringBuilder ();
            for (int index = 0; index < 200; index++) {
                builder.append ("Planly project compression test line ");
                builder.append ("0123456789\n");
            }
            uint8[] raw = project_string_bytes (builder.str);
            var writer = ZipArchive.create_writer ();
            string error = "";
            GLib.assert_true (writer.add_file ("repeated.txt", raw, true,
                out error));
            GLib.assert_true (writer.add_file ("empty.txt", new uint8[0], true,
                out error));
            uint8[]? archive = writer.to_bytes (out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                return;
            }
            GLib.assert_true (archive != null
                && archive.length < raw.length);
            uint8[] central_signature = { 0x50, 0x4b, 0x01, 0x02 };
            int central = project_find_bytes (archive, central_signature, 0);
            GLib.assert_cmpint (central, GLib.CompareOperator.GT, 1);
            GLib.assert_cmpuint (8, GLib.CompareOperator.EQ,
                archive[central + 10]);
            GLib.assert_cmpuint (0, GLib.CompareOperator.EQ,
                archive[central + 11]);

            var zip = ZipArchive.from_bytes (archive, out error);
            GLib.assert_true (zip != null);
            if (zip == null) {
                return;
            }
            uint8[] read = {};
            GLib.assert_true (zip.read ("repeated.txt", out read, out error));
            GLib.assert_true (project_bytes_equal (raw, read));
            // Empty data is stored because deflating it cannot shrink it.
            var names = zip.names ();
            GLib.assert_true (names.length == 2);
        });

        GLib.Test.add_func ("/project/zip_load_writes_and_reads_file", () => {
            string directory = project_temp_directory ("planly-zip-file-XXXXXX");
            string path = Path.build_filename (directory, "sample.zip");
            var writer = ZipArchive.create_writer ();
            string error = "";
            uint8[] payload = project_string_bytes ("saved to disk");
            GLib.assert_true (writer.add_file ("data.bin", payload, true,
                out error));
            uint8[]? archive = writer.to_bytes (out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                project_remove_tree (directory);
                return;
            }
            try {
                GLib.assert_true (FileUtils.set_data (path, archive));
            } catch (GLib.Error write_error) {
                GLib.assert_not_reached ();
            }

            var zip = ZipArchive.load (path, out error);
            GLib.assert_true (zip != null);
            if (zip != null) {
                uint8[] read = {};
                GLib.assert_true (zip.read ("data.bin", out read, out error));
                GLib.assert_true (project_bytes_equal (payload, read));
            }
            var missing = ZipArchive.load (path + ".missing", out error);
            GLib.assert_true (missing == null);
            GLib.assert_true (error.length > 0);
            project_remove_tree (directory);
        });

        GLib.Test.add_func ("/project/zip_rejects_garbage_and_truncated", () => {
            string error = "";
            var garbage = ZipArchive.from_bytes (project_string_bytes ("not a zip"),
                out error);
            GLib.assert_true (garbage == null);
            GLib.assert_true (error.length > 0);

            uint8[]? valid = project_sample_zip_bytes ();
            GLib.assert_true (valid != null);
            if (valid == null) {
                return;
            }
            uint8[] half = project_slice (valid, 0, valid.length / 2);
            var truncated = ZipArchive.from_bytes (half, out error);
            GLib.assert_true (truncated == null);
            GLib.assert_true (error.length > 0);

            var empty = ZipArchive.from_bytes (new uint8[0], out error);
            GLib.assert_true (empty == null);
            GLib.assert_true (error.length > 0);
        });

        GLib.Test.add_func ("/project/zip_detects_corrupt_payload_crc", () => {
            var writer = ZipArchive.create_writer ();
            string error = "";
            uint8[] payload = project_string_bytes ("payload-1234567890");
            GLib.assert_true (writer.add_file ("file.txt", payload, false,
                out error));
            uint8[]? archive = writer.to_bytes (out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                return;
            }
            int position = project_find_bytes (archive, payload, 0);
            GLib.assert_cmpint (position, GLib.CompareOperator.GT, 0);
            archive[position] ^= 0xff;

            var zip = ZipArchive.from_bytes (archive, out error);
            GLib.assert_true (zip != null);
            if (zip == null) {
                return;
            }
            uint8[] read = {};
            GLib.assert_false (zip.read ("file.txt", out read, out error));
            GLib.assert_true (error.length > 0);
        });

        GLib.Test.add_func ("/project/zip_rejects_unsupported_method", () => {
            var writer = ZipArchive.create_writer ();
            string error = "";
            GLib.assert_true (writer.add_file ("file.txt",
                project_string_bytes ("abc"), false, out error));
            uint8[]? archive = writer.to_bytes (out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                return;
            }
            uint8[] central_signature = { 0x50, 0x4b, 0x01, 0x02 };
            int central = project_find_bytes (archive, central_signature, 0);
            GLib.assert_cmpint (central, GLib.CompareOperator.GT, 1);
            archive[central + 10] = 12;
            archive[central + 11] = 0;

            var zip = ZipArchive.from_bytes (archive, out error);
            GLib.assert_true (zip == null);
            GLib.assert_true (error.length > 0);
        });

        GLib.Test.add_func ("/project/zip_rejects_unsafe_and_duplicate_names", () => {
            var writer = ZipArchive.create_writer ();
            string error = "";
            uint8[] payload = project_string_bytes ("x");
            GLib.assert_false (writer.add_file ("../evil", payload, true,
                out error));
            GLib.assert_true (error.length > 0);
            GLib.assert_false (writer.add_file ("/absolute", payload, true,
                out error));
            GLib.assert_true (error.length > 0);
            GLib.assert_false (writer.add_file ("a\\b", payload, true,
                out error));
            GLib.assert_true (error.length > 0);
            GLib.assert_false (writer.add_file ("", payload, true, out error));
            GLib.assert_true (error.length > 0);
            GLib.assert_false (writer.add_file ("a/./b", payload, true,
                out error));
            GLib.assert_true (error.length > 0);

            GLib.assert_true (writer.add_file ("aa/file1", payload, false,
                out error));
            GLib.assert_false (writer.add_file ("aa/file1", payload, false,
                out error));
            GLib.assert_true (error.length > 0);

            uint8[]? archive = writer.to_bytes (out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                return;
            }
            // Patching both the local and central names turns the entry into
            // a path traversal that the reader must refuse.
            project_replace_bytes (ref archive, project_string_bytes ("aa/file1"),
                project_string_bytes ("../file1"));
            var zip = ZipArchive.from_bytes (archive, out error);
            GLib.assert_true (zip == null);
            GLib.assert_true (error.length > 0);

            // Two entries with the same name must also be rejected by the
            // reader, not only by the writer.
            var duplicate_writer = ZipArchive.create_writer ();
            GLib.assert_true (duplicate_writer.add_file ("one",
                project_string_bytes ("1"), false, out error));
            GLib.assert_true (duplicate_writer.add_file ("two",
                project_string_bytes ("2"), false, out error));
            uint8[]? duplicates = duplicate_writer.to_bytes (out error);
            GLib.assert_true (duplicates != null);
            if (duplicates == null) {
                return;
            }
            project_replace_bytes (ref duplicates, project_string_bytes ("two"),
                project_string_bytes ("one"));
            var duplicate_zip = ZipArchive.from_bytes (duplicates, out error);
            GLib.assert_true (duplicate_zip == null);
            GLib.assert_true (error.length > 0);
        });

        GLib.Test.add_func ("/project/zip_rejects_inflated_payload_beyond_declared_size", () => {
            var builder = new StringBuilder ();
            for (int index = 0; index < 300; index++) {
                builder.append ("repeated deflate payload 0123456789\n");
            }
            uint8[] raw = project_string_bytes (builder.str);
            var writer = ZipArchive.create_writer ();
            string error = "";
            GLib.assert_true (writer.add_file ("data.txt", raw, true,
                out error));
            uint8[]? archive = writer.to_bytes (out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                return;
            }
            uint8[] central_signature = { 0x50, 0x4b, 0x01, 0x02 };
            int central = project_find_bytes (archive, central_signature, 0);
            GLib.assert_cmpint (central, GLib.CompareOperator.GT, 1);
            project_write_u32 (archive, central + 24,
                (uint32) raw.length - 1);

            var zip = ZipArchive.from_bytes (archive, out error);
            GLib.assert_true (zip != null);
            if (zip == null) {
                return;
            }
            uint8[] read = {};
            GLib.assert_false (zip.read ("data.txt", out read, out error));
            GLib.assert_true (error.length > 0);
        });

        GLib.Test.add_func ("/project/zip_rejects_embedded_nul_name", () => {
            var writer = ZipArchive.create_writer ();
            string error = "";
            GLib.assert_true (writer.add_file ("abcd", project_string_bytes ("x"),
                false, out error));
            uint8[]? archive = writer.to_bytes (out error);
            GLib.assert_true (archive != null);
            if (archive == null) {
                return;
            }
            uint8[] valid_name = project_string_bytes ("abcd");
            uint8[] nul_name = { (uint8) 'a', (uint8) 'b', 0, (uint8) 'd' };
            project_replace_bytes (ref archive, valid_name, nul_name);
            var zip = ZipArchive.from_bytes (archive, out error);
            GLib.assert_true (zip == null);
            GLib.assert_true (error.length > 0);
        });
    }
}
