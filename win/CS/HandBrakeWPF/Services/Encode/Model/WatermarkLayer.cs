// Kiwi Encoder watermark settings. GPL v2, see COPYING.
namespace HandBrakeWPF.Services.Encode.Model
{
    using System;
    using System.Collections.Generic;
    using System.Text.Json;
    using System.Text.Json.Serialization;

    public sealed class WatermarkLayer
    {
        public string Path { get; set; }
        public bool Enabled { get; set; } = true;
        public int Iw { get; set; }
        public int Ih { get; set; }
        public int Width { get; set; }
        public int Height { get; set; }
        public bool Lock { get; set; } = true;
        public bool Relative { get; set; }
        public double Scale { get; set; } = 100;
        public int Position { get; set; } = 2;
        public int X { get; set; }
        public int Y { get; set; }
        public int MarginX { get; set; } = 16;
        public int MarginY { get; set; } = 16;
        public double Opacity { get; set; } = 100;
        public bool Entire { get; set; } = true;
        public double Start { get; set; }
        public double End { get; set; } = 10;
        public double FadeIn { get; set; }
        public double FadeOut { get; set; }

        [JsonIgnore]
        public string Name => System.IO.Path.GetFileName(this.Path);

        public static List<WatermarkLayer> Read(string json)
        {
            if (string.IsNullOrWhiteSpace(json)) return new();
            var layers = JsonSerializer.Deserialize<List<WatermarkLayer>>(json, JsonSerializerOptions.Web);
            if (layers == null || layers.Count > 64 || layers.Exists(l => l == null))
                throw new JsonException("Invalid watermark list.");
            return layers;
        }
    }
}
