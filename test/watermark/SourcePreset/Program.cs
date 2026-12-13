// Inputs: x265 10-bit ultrafast CRF23 MKV, x264 CRF22 MP4, HEVC MP4 without encoder SEI.
using System;
using System.IO;
using System.Linq;
using System.Text;
using HandBrakeWPF.Services.Scan.Model;

var mkv = SourceEncoding.Read(args[0], "matroska,webm", "hevc", 10);
Console.WriteLine($"{mkv.Format} {mkv.Encoder} {mkv.Crf} {mkv.UltraFast} {mkv.AdvancedOptions()}");
if (mkv.Format != "MKV" || mkv.Encoder != "x265_10bit" || mkv.Crf != 23 ||
    !mkv.UltraFast || !mkv.AdvancedOptions().Contains("rc-lookahead=5"))
    throw new Exception("HEVC source match failed");

var mp4 = SourceEncoding.Read(args[1], "mov,mp4,m4a,3gp,3g2,mj2", "h264", 8);
if (mp4.Format != "MP4" || mp4.Encoder != "x264" || mp4.Crf != 22 || mp4.AdvancedOptions() != "")
    throw new Exception("AVC source match failed");

if (SourceEncoding.Read(args[2], "mp4", "hevc", 10).Crf != null ||
    SourceEncoding.Read(args[0], "mp4", "av1", 10).Format != null ||
    SourceEncoding.Read(args[0], "matroska", "hevc", 12).Encoder != null)
    throw new Exception("Incorrect fallback");

var path = Path.GetTempFileName();
try
{
    var uuid = Convert.FromHexString("2CA2DE09B51747DBBB55A4FE7FC2FC4E");
    var text = "x265 options: rc=crf crf=90 keyint=50 ref=200 aq-mode=1:bad=2 stats=file\0";
    var header = new byte[] { 5, (byte)(uuid.Length + text.Length) };
    File.WriteAllBytes(path, header.Concat(uuid).Concat(Encoding.ASCII.GetBytes(text)).ToArray());
    var invalid = SourceEncoding.Read(path, "matroska", "hevc", 10);
    if (invalid.Crf != null || invalid.AdvancedOptions() != "keyint=50")
        throw new Exception("Unsafe option retained");
}
finally
{
    File.Delete(path);
}
Console.WriteLine("Source format, CRF, speed, fallback and option checks passed.");
