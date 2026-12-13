// Kiwi Encoder, GPL v2.
namespace HandBrakeWPF.Services.Scan.Model
{
    using System;
    using System.Collections.Generic;
    using System.Globalization;
    using System.IO;
    using System.Linq;
    using System.Text;

    // Codec and container come from libhb. The optional encoder record is only
    // a hint. Never forward a source-supplied argument string to an encoder.
    internal sealed class SourceEncoding
    {
        private readonly Dictionary<string, string> options = new();

        public string Format { get; private init; }

        public string Encoder { get; private init; }

        public double? Crf => this.Get("rc") == "crf" ? this.Number("crf", 1, 51) : null;

        public bool UltraFast => this.Encoder?.StartsWith("x265", StringComparison.Ordinal) == true &&
            this.Get("ctu") == "32" && this.Get("ref") == "1" && this.Get("subme") == "0" &&
            this.Get("rc-lookahead") == "5" && this.Get("b-adapt") == "0" &&
            this.Get("rd") == "2" && this.Get("min-cu-size") == "16";

        public static SourceEncoding Read(string path, string container, string codec, int depth)
        {
            using var stream = File.OpenRead(path);
            string[] formats = (container ?? string.Empty).Split(',');
            string format = Path.GetExtension(path).ToLowerInvariant() switch
            {
                ".mkv" when formats.Contains("matroska") => "MKV",
                ".mp4" or ".m4v" when formats.Contains("mp4") => "MP4",
                _ => null
            };
            string family = codec?.ToLowerInvariant() switch
            {
                "hevc" or "h265" => "x265",
                "h264" => "x264",
                _ => null
            };
            var result = new SourceEncoding
            {
                Format = format,
                Encoder = family != null && depth is 8 or 10 ? family + (depth == 10 ? "_10bit" : "") : null
            };
            if (result.Encoder == null) return result;

            // Search a bounded prefix for the unregistered SEI UUID and banner.
            // Missing, truncated and non-ASCII records use the suggested defaults.
            byte[] data = new byte[Math.Min(stream.Length, 8 * 1024 * 1024)];
            stream.ReadExactly(data);
            byte[] uuid = Convert.FromHexString(family == "x265"
                ? "2CA2DE09B51747DBBB55A4FE7FC2FC4E" : "DC45E9BDE6D948B7962CD820D923EEEF");
            int index = data.AsSpan().IndexOf(uuid);
            if (index < 2) return result;

            // payloadType 5 (unregistered user data) is followed by a size
            // encoded as zero or more 0xff bytes plus a final remainder.
            int header = index - 2;
            int size = data[index - 1];
            while (header >= 0 && data[header] == 255 && size <= 16384)
            {
                size += 255;
                header--;
            }

            if (header < 0 || data[header] != 5 || size <= uuid.Length ||
                size > 16384 || size > data.Length - index) return result;
            var bytes = data.AsSpan(index + uuid.Length, size - uuid.Length);
            if (bytes[^1] == 0) bytes = bytes[..^1];
            if (bytes.IndexOfAnyExceptInRange((byte)32, (byte)126) >= 0) return result;
            string banner = Encoding.ASCII.GetString(bytes);
            int marker = banner.IndexOf("options: ", StringComparison.Ordinal);
            if (!banner.StartsWith(family + " ", StringComparison.Ordinal) || marker < 0) return result;
            foreach (string token in banner[(marker + 9)..].Split(' ', StringSplitOptions.RemoveEmptyEntries))
            {
                int eq = token.IndexOf('=');
                if (eq > 0) result.options[token[..eq]] = token[(eq + 1)..];
                else if (token.StartsWith("no-", StringComparison.Ordinal)) result.options[token[3..]] = "0";
                else result.options[token] = "1";
            }

            return result;
        }

        public string AdvancedOptions()
        {
            if (this.Encoder?.StartsWith("x265", StringComparison.Ordinal) != true) return string.Empty;
            var args = new List<string>();
            void Add(string name, int min, int max, bool fractional = false)
            {
                if (this.Number(name, min, max) is double n && (fractional || n == Math.Truncate(n)))
                {
                    args.Add(name + "=" + n.ToString("0.########", CultureInfo.InvariantCulture));
                }
            }

            Add("keyint", 1, 1000);
            Add("min-keyint", 0, (int)Math.Min(250, this.Number("keyint", 1, 1000) ?? 0));
            Add("ref", 1, 6);
            Add("bframes", 0, 8);
            Add("rc-lookahead", 1 + (int)Math.Max(4, this.Number("bframes", 0, 8) ?? 0), 120);
            Add("frame-threads", 1, 8);
            Add("lookahead-slices", 0, 16);
            Add("aq-mode", 0, 4);
            Add("aq-strength", 0, 3, true);
            Add("psy-rd", 0, 5, true);
            Add("psy-rdoq", 0, 10, true);
            foreach (string key in new[] { "cutree", "deblock", "sao", "weightp", "weightb", "b-pyramid" })
            {
                string value = this.Get(key);
                if (value is "0" or "1") args.Add(key + (value == "1" ? "=true" : "=false"));
            }

            return string.Join(":", args);
        }

        private string Get(string key) => this.options.GetValueOrDefault(key);

        private double? Number(string key, int min, int max)
        {
            string s = this.Get(key);
            return s is { Length: > 0 and <= 10 } &&
                double.TryParse(s, NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out double n) &&
                n >= min && n <= max ? n : null;
        }
    }
}
