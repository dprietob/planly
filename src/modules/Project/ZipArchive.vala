using ZLib;

namespace Planly.Project {

    // A single entry described by the ZIP central directory. The payload is
    // read lazily from the archive so opening a project only pays for the
    // manifest until an asset is actually needed.
    public class ZipEntry : Object
    {
        public string name { get; private set; }
        public uint16 method { get; private set; }
        public uint32 crc32 { get; private set; }
        public uint32 compressed_size { get; private set; }
        public uint32 uncompressed_size { get; private set; }
        public uint32 local_header_offset { get; private set; }

        public ZipEntry (string name, uint16 method, uint32 crc32,
            uint32 compressed_size, uint32 uncompressed_size,
            uint32 local_header_offset)
        {
            this.name = name;
            this.method = method;
            this.crc32 = crc32;
            this.compressed_size = compressed_size;
            this.uncompressed_size = uncompressed_size;
            this.local_header_offset = local_header_offset;
        }
    }

    // Minimal ZIP reader/writer built over zlib. It supports the two methods
    // Planly itself produces (stored and raw deflate) and validates sizes,
    // CRCs and paths so malformed project files fail with a clear error
    // instead of corrupting memory or escaping the archive directory.
    public class ZipArchive : Object
    {

        private const uint32 SIGNATURE_LOCAL = 0x04034b50;
        private const uint32 SIGNATURE_CENTRAL = 0x02014b50;
        private const uint32 SIGNATURE_EOCD = 0x06054b50;

        private const uint16 METHOD_STORED = 0;
        private const uint16 METHOD_DEFLATE = 8;

        private const uint16 FLAG_ENCRYPTED = 0x0001;
        private const uint16 FLAG_UTF8 = 0x0800;

        private const uint32 MAX_ENTRIES = 65535;
        private const uint32 MAX_ARCHIVE_SIZE = 256 * 1024 * 1024;
        private const uint32 MAX_TOTAL_UNCOMPRESSED = 512 * 1024 * 1024;

        private uint8[] bytes;
        private GLib.HashTable<string, ZipEntry> entry_map =
            new GLib.HashTable<string, ZipEntry> (str_hash, str_equal);

        public int entry_count {
            get {
                return (int) entry_map.size ();
            }
        }

        private ZipArchive (uint8[] bytes)
        {
            this.bytes = bytes;
        }

        // Opens a ZIP archive from disk.
        public static ZipArchive? load (string path, out string error)
        {
            error = "";
            if (!FileUtils.test (path, FileTest.EXISTS)) {
                error = _("The file does not exist.");
                return null;
            }
            uint8[] contents;
            try {
                if (!FileUtils.get_data (path, out contents)) {
                    error = _("Could not read the file.");
                    return null;
                }
            } catch (GLib.Error read_error) {
                error = _("Could not read the file: %s").printf (read_error.message);
                return null;
            }
            return from_bytes (contents, out error);
        }

        public static ZipArchive? from_bytes (uint8[] contents, out string error)
        {
            error = "";
            if (contents == null || contents.length < 22) {
                error = _("The file is not a valid Planly archive.");
                return null;
            }
            if ((uint64) contents.length > MAX_ARCHIVE_SIZE) {
                error = _("The project file is too large.");
                return null;
            }

            int eocd = find_eocd (contents);
            if (eocd < 0) {
                error = _("The file is not a valid ZIP archive.");
                return null;
            }

            uint16 disk_number = read_u16 (contents, eocd + 4);
            uint16 central_disk = read_u16 (contents, eocd + 6);
            uint16 entries_disk = read_u16 (contents, eocd + 8);
            uint16 entries_total = read_u16 (contents, eocd + 10);
            uint32 central_size = read_u32 (contents, eocd + 12);
            uint32 central_offset = read_u32 (contents, eocd + 16);
            uint16 comment_length = read_u16 (contents, eocd + 20);

            if (disk_number != 0 || central_disk != 0
                || entries_disk != entries_total) {
                error = _("Multi-volume ZIP archives are not supported.");
                return null;
            }
            if (eocd + 22 + comment_length != contents.length) {
                error = _("The ZIP directory is inconsistent.");
                return null;
            }
            if (entries_total == 0xFFFF || central_offset == 0xFFFFFFFF
                || central_size == 0xFFFFFFFF) {
                error = _("ZIP64 archives are not supported.");
                return null;
            }
            if (entries_total > MAX_ENTRIES
                || (uint64) central_offset + central_size > (uint64) eocd) {
                error = _("The ZIP directory is outside the file.");
                return null;
            }

            var archive = new ZipArchive (contents);
            int cursor = (int) central_offset;
            int central_end = (int) (central_offset + central_size);
            uint64 total_uncompressed = 0;

            for (uint32 index = 0; index < entries_total; index++) {
                if (cursor < 0 || cursor + 46 > central_end) {
                    error = _("The ZIP directory is truncated.");
                    return null;
                }
                if (read_u32 (contents, cursor) != SIGNATURE_CENTRAL) {
                    error = _("The ZIP directory entry is invalid.");
                    return null;
                }

                uint16 flags = read_u16 (contents, cursor + 8);
                uint16 method = read_u16 (contents, cursor + 10);
                uint32 crc = read_u32 (contents, cursor + 16);
                uint32 compressed = read_u32 (contents, cursor + 20);
                uint32 uncompressed = read_u32 (contents, cursor + 24);
                uint16 name_length = read_u16 (contents, cursor + 28);
                uint16 extra_length = read_u16 (contents, cursor + 30);
                uint16 entry_comment_length = read_u16 (contents, cursor + 32);
                uint32 local_offset = read_u32 (contents, cursor + 42);

                int name_start = cursor + 46;
                int entry_end = name_start + name_length + extra_length
                    + entry_comment_length;
                if (entry_end > central_end) {
                    error = _("The ZIP directory is truncated.");
                    return null;
                }
                if ((flags & FLAG_ENCRYPTED) != 0) {
                    error = _("Encrypted ZIP entries are not supported.");
                    return null;
                }
                if (method != METHOD_STORED && method != METHOD_DEFLATE) {
                    error = _("Unsupported ZIP compression method %u.").printf (method);
                    return null;
                }
                if (compressed == 0xFFFFFFFF || uncompressed == 0xFFFFFFFF
                    || local_offset == 0xFFFFFFFF) {
                    error = _("ZIP64 archives are not supported.");
                    return null;
                }
                if ((uint64) local_offset + 30 > (uint64) contents.length) {
                    error = _("The ZIP entry is outside the file.");
                    return null;
                }
                if (method == METHOD_STORED && compressed != uncompressed) {
                    error = _("The ZIP entry sizes are inconsistent.");
                    return null;
                }
                total_uncompressed += uncompressed;
                if (total_uncompressed > MAX_TOTAL_UNCOMPRESSED) {
                    error = _("The project expands to an unreasonable size.");
                    return null;
                }

                string name = bytes_to_string (
                    contents[name_start : name_start + name_length]);
                if (name.length != name_length || !name.validate ()) {
                    error = _("The archive contains an invalid entry name.");
                    return null;
                }
                if (!validate_entry_name (name, out error)) {
                    return null;
                }
                if (archive.entry_map.contains (name)) {
                    error = _("The archive contains duplicate entry \"%s\".").printf (name);
                    return null;
                }

                archive.entry_map.insert (name,
                    new ZipEntry (name, method, crc, compressed, uncompressed,
                        local_offset));
                cursor = entry_end;
            }

            return archive;
        }

        public bool contains (string name)
        {
            return entry_map.contains (name);
        }

        public string[] names ()
        {
            var sorted = new GLib.GenericArray<string> ();
            var iter = HashTableIter<string, ZipEntry> (entry_map);
            unowned string key;
            unowned ZipEntry value;
            while (iter.next (out key, out value)) {
                sorted.add (key);
            }
            // The directory is already deterministic for our own archives,
            // but sorting keeps callers independent of hash order.
            sorted.sort ((a, b) => strcmp (a, b));
            string[] result = {};
            foreach (var name in sorted) {
                result += name;
            }
            return result;
        }

        public uint32 uncompressed_size (string name)
        {
            var entry = entry_map.lookup (name);
            return entry != null ? entry.uncompressed_size : 0;
        }

        // Extracts and validates one entry. Empty entries are valid, so the
        // result is reported separately from the payload instead of using a
        // nullable array return (which cannot tell empty from missing).
        public bool read (string name, out uint8[] data, out string error)
        {
            data = {};
            error = "";
            var entry = entry_map.lookup (name);
            if (entry == null) {
                error = _("The archive does not contain \"%s\".").printf (name);
                return false;
            }

            size_t header_offset = entry.local_header_offset;
            if (header_offset + 30 > bytes.length
                || read_u32 (bytes, (int) header_offset) != SIGNATURE_LOCAL) {
                error = _("The ZIP entry header is invalid.");
                return false;
            }
            uint16 name_length = read_u16 (bytes, (int) header_offset + 26);
            uint16 extra_length = read_u16 (bytes, (int) header_offset + 28);
            uint64 data_start = (uint64) header_offset + 30 + name_length + extra_length;
            uint64 data_end = data_start + entry.compressed_size;
            if (data_end > (uint64) bytes.length) {
                error = _("The ZIP entry data is truncated.");
                return false;
            }

            uint8[] compressed = bytes[(int) data_start : (int) data_end];
            uint8[] payload = {};
            if (entry.method == METHOD_STORED) {
                if (compressed.length != entry.uncompressed_size) {
                    error = _("The ZIP entry sizes are inconsistent.");
                    return false;
                }
                payload = compressed;
            } else {
                if (!inflate_raw (compressed, entry.uncompressed_size,
                    out payload, out error)) {
                    return false;
                }
            }

            uint32 actual_crc = (uint32) Utility.crc32 (0, payload);
            if (actual_crc != entry.crc32) {
                error = _("The ZIP entry \"%s\" is corrupted.").printf (name);
                return false;
            }
            data = payload;
            return true;
        }

        // ---- Writing ---------------------------------------------------

        public static ZipWriter create_writer ()
        {
            return new ZipWriter ();
        }

        private static int find_eocd (uint8[] contents)
        {
            int minimum = contents.length - 22 - 65535;
            if (minimum < 0) {
                minimum = 0;
            }
            for (int position = contents.length - 22; position >= minimum; position--) {
                if (read_u32 (contents, position) == SIGNATURE_EOCD) {
                    uint16 comment = read_u16 (contents, position + 20);
                    if (position + 22 + comment == contents.length) {
                        return position;
                    }
                }
            }
            return -1;
        }

        internal static bool validate_entry_name (string name, out string error)
        {
            error = "";
            if (name.length == 0) {
                error = _("The archive contains an empty entry name.");
                return false;
            }
            if (name.has_prefix ("/") || name.has_prefix ("\\")
                || name.contains ("\\")) {
                error = _("The archive contains an unsafe entry name.");
                return false;
            }
            foreach (string segment in name.split ("/")) {
                if (segment == ".." || segment == ".") {
                    error = _("The archive contains an unsafe entry name.");
                    return false;
                }
            }
            return true;
        }

        internal static string bytes_to_string (uint8[] data)
        {
            var buffer = new uint8[data.length + 1];
            for (int index = 0; index < data.length; index++) {
                buffer[index] = data[index];
            }
            buffer[data.length] = 0;
            return (string) buffer;
        }

        private static uint16 read_u16 (uint8[] data, int offset)
        {
            return (uint16) (((uint) data[offset])
                | ((uint) data[offset + 1] << 8));
        }

        private static uint32 read_u32 (uint8[] data, int offset)
        {
            return ((uint32) data[offset])
                | ((uint32) data[offset + 1] << 8)
                | ((uint32) data[offset + 2] << 16)
                | ((uint32) data[offset + 3] << 24);
        }

        internal static bool deflate_raw (uint8[] data, out uint8[] result)
        {
            result = {};
            var stream = DeflateStream.full (Level.DEFAULT_COMPRESSION,
                Algorithm.DEFLATED, -15);
            stream.next_in = data;
            stream.avail_in = (uint) data.length;
            var output = new ByteArray ();
            uint8[] buffer = new uint8[16384];
            int status = Status.OK;
            while (true) {
                stream.next_out = buffer;
                stream.avail_out = (uint) buffer.length;
                status = stream.deflate (Flush.FINISH);
                if (status != Status.OK && status != Status.STREAM_END) {
                    return false;
                }
                uint produced = buffer.length - stream.avail_out;
                if (produced > 0) {
                    output.append (buffer[0:produced]);
                }
                if (status == Status.STREAM_END) {
                    break;
                }
            }
            result = output.data;
            return true;
        }

        internal static bool inflate_raw (uint8[] data, uint32 expected_size,
            out uint8[] result, out string error)
        {
            result = {};
            error = "";
            var stream = InflateStream.full (-15);
            stream.next_in = data;
            stream.avail_in = (uint) data.length;
            var output = new ByteArray ();
            uint8[] buffer = new uint8[16384];
            int status = Status.OK;
            while (true) {
                stream.next_out = buffer;
                stream.avail_out = (uint) buffer.length;
                status = stream.inflate (Flush.NO_FLUSH);
                if (status != Status.OK && status != Status.STREAM_END) {
                    error = _("The ZIP entry could not be decompressed.");
                    return false;
                }
                uint produced = buffer.length - stream.avail_out;
                if (produced > 0) {
                    if ((uint64) output.len + produced > (uint64) expected_size) {
                        error = _("The ZIP entry is larger than declared.");
                        return false;
                    }
                    output.append (buffer[0:produced]);
                }
                if (status == Status.STREAM_END) {
                    break;
                }
                if (stream.avail_in == 0 && produced == 0) {
                    error = _("The ZIP entry data is truncated.");
                    return false;
                }
            }
            if (output.len != expected_size) {
                error = _("The ZIP entry size does not match its directory entry.");
                return false;
            }
            result = output.data;
            return true;
        }
    }

    // Builds a plain ZIP archive in memory. Planly writes every entry without
    // data descriptors, always with the UTF-8 flag set in the general
    // purpose bit field.
    public class ZipWriter : Object
    {

        private class PendingEntry : Object
        {
            public string name;
            public uint8[] data;
            public uint8[] compressed;
            public uint16 method;
            public uint32 crc;
            public uint32 offset;
        }

        private GLib.GenericArray<PendingEntry> entries =
            new GLib.GenericArray<PendingEntry> ();
        private GLib.HashTable<string, bool> names =
            new GLib.HashTable<string, bool> (str_hash, str_equal);

        // Adds a file to the archive. When compress is true the payload is
        // deflated unless stored is smaller.
        public bool add_file (string name, uint8[] data, bool compress,
            out string error)
        {
            error = "";
            if (!ZipArchive.validate_entry_name (name, out error)) {
                return false;
            }
            if (names.contains (name)) {
                error = _("The archive already contains \"%s\".").printf (name);
                return false;
            }
            if ((uint64) data.length > uint32.MAX) {
                error = _("The file is too large for a ZIP entry.");
                return false;
            }
            if (entries.length >= 65535) {
                error = _("The archive has too many entries.");
                return false;
            }

            var entry = new PendingEntry ();
            entry.name = name;
            entry.data = data;
            entry.crc = (uint32) ZLib.Utility.crc32 (0, data);
            entry.method = 0;
            entry.compressed = data;

            if (compress && data.length > 0) {
                uint8[] deflated;
                if (ZipArchive.deflate_raw (data, out deflated)
                    && deflated.length < data.length) {
                    entry.compressed = deflated;
                    entry.method = 8;
                }
            }

            entries.add (entry);
            names.insert (name, true);
            return true;
        }

        public uint8[]? to_bytes (out string error)
        {
            error = "";
            var output = new ByteArray ();
            uint16 timestamp_time;
            uint16 timestamp_date;
            dos_timestamp (out timestamp_time, out timestamp_date);

            // Local file headers and payloads.
            foreach (var entry in entries) {
                if ((uint64) output.len > uint32.MAX) {
                    error = _("The archive is too large.");
                    return null;
                }
                entry.offset = (uint32) output.len;
                uint8[] name_bytes = string_to_bytes (entry.name);
                if (name_bytes.length > uint16.MAX) {
                    error = _("The entry name is too long.");
                    return null;
                }

                append_u32 (output, 0x04034b50);
                append_u16 (output, 20);
                append_u16 (output, 0x0800);
                append_u16 (output, entry.method);
                append_u16 (output, timestamp_time);
                append_u16 (output, timestamp_date);
                append_u32 (output, entry.crc);
                append_u32 (output, (uint32) entry.compressed.length);
                append_u32 (output, (uint32) entry.data.length);
                append_u16 (output, (uint16) name_bytes.length);
                append_u16 (output, 0);
                output.append (name_bytes);
                output.append (entry.compressed);
            }

            if ((uint64) output.len > uint32.MAX) {
                error = _("The archive is too large.");
                return null;
            }
            uint32 central_offset = (uint32) output.len;

            // Central directory.
            foreach (var entry in entries) {
                uint8[] name_bytes = string_to_bytes (entry.name);
                append_u32 (output, 0x02014b50);
                append_u16 (output, 0x0314);
                append_u16 (output, 20);
                append_u16 (output, 0x0800);
                append_u16 (output, entry.method);
                append_u16 (output, timestamp_time);
                append_u16 (output, timestamp_date);
                append_u32 (output, entry.crc);
                append_u32 (output, (uint32) entry.compressed.length);
                append_u32 (output, (uint32) entry.data.length);
                append_u16 (output, (uint16) name_bytes.length);
                append_u16 (output, 0);
                append_u16 (output, 0);
                append_u16 (output, 0);
                append_u16 (output, 0);
                append_u32 (output, 0);
                append_u32 (output, entry.offset);
                output.append (name_bytes);
            }

            if ((uint64) output.len > uint32.MAX) {
                error = _("The archive is too large.");
                return null;
            }
            uint32 central_size = (uint32) output.len - central_offset;
            uint16 count = (uint16) entries.length;

            append_u32 (output, 0x06054b50);
            append_u16 (output, 0);
            append_u16 (output, 0);
            append_u16 (output, count);
            append_u16 (output, count);
            append_u32 (output, central_size);
            append_u32 (output, central_offset);
            append_u16 (output, 0);

            return output.data;
        }

        private static uint8[] string_to_bytes (string text)
        {
            uint8[] bytes = new uint8[text.length];
            for (int index = 0; index < text.length; index++) {
                bytes[index] = (uint8) text[index];
            }
            return bytes;
        }

        private static void dos_timestamp (out uint16 time, out uint16 date)
        {
            var now = new GLib.DateTime.now_local ();
            int year = now.get_year ();
            if (year < 1980) {
                year = 1980;
            } else if (year > 2107) {
                year = 2107;
            }
            time = (uint16) ((now.get_hour () << 11)
                | (now.get_minute () << 5) | (now.get_second () / 2));
            date = (uint16) (((year - 1980) << 9)
                | (now.get_month () << 5) | now.get_day_of_month ());
        }

        private static void append_u16 (ByteArray output, uint16 value)
        {
            uint8[] buffer = new uint8[2];
            buffer[0] = (uint8) (value & 0xff);
            buffer[1] = (uint8) ((value >> 8) & 0xff);
            output.append (buffer);
        }

        private static void append_u32 (ByteArray output, uint32 value)
        {
            uint8[] buffer = new uint8[4];
            buffer[0] = (uint8) (value & 0xff);
            buffer[1] = (uint8) ((value >> 8) & 0xff);
            buffer[2] = (uint8) ((value >> 16) & 0xff);
            buffer[3] = (uint8) ((value >> 24) & 0xff);
            output.append (buffer);
        }
    }
}
