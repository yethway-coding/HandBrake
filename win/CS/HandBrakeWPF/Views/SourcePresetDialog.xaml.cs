// Kiwi Encoder, GPL v2.
namespace HandBrakeWPF.Views
{
    using System;
    using System.Collections.Generic;
    using System.Linq;
    using System.Windows;

    using HandBrake.Interop.Interop;
    using HandBrake.Interop.Interop.Interfaces.Model.Encoders;
    using HandBrakeWPF.Services.Encode.Model.Models;
    using HandBrakeWPF.Services.Scan.Model;

    internal sealed record SourceChoice(string Label, HBVideoEncoder Encoder, string Speed, double Quality, string Options);

    public partial class SourcePresetDialog : Window
    {
        private readonly OutputFormat current;
        private readonly OutputFormat? detected;

        internal SourcePresetDialog(Title title, SourceEncoding source, OutputFormat currentFormat)
        {
            this.InitializeComponent();
            this.current = currentFormat;
            this.detected = source.Format switch { "MKV" => OutputFormat.Mkv, "MP4" => OutputFormat.Mp4, _ => null };
            this.UseFormat.Content = this.detected.HasValue ? $"Use source format ({source.Format})" : "Keep current format (source format unavailable)";
            this.UseFormat.IsEnabled = this.detected.HasValue;
            this.UseFormat.IsChecked = this.detected.HasValue;
            this.SourceInfo.Text = $"{title.VideoCodec}  ·  {title.Resolution.Width}×{title.Resolution.Height}  ·  {title.ColorInformation?.BitDepth}-bit  ·  Source CRF {source.Crf?.ToString() ?? "unknown"}";

            var encoders = HandBrakeEncoderHelpers.VideoEncoders;
            var choices = new List<SourceChoice>();
            void Add(string label, HBVideoEncoder encoder, string speed, double quality, string options = "")
            {
                if (encoder == null || !encoder.SupportsQualityAdjustment) return;
                var limits = HandBrakeEncoderHelpers.GetVideoQualityLimits(encoder);
                if (limits == null) return;
                var speeds = encoder.Presets;
                string selected = speeds?.FirstOrDefault(p => p == speed) ??
                                  speeds?.FirstOrDefault(p => p == "medium") ??
                                  speeds?.ElementAtOrDefault(speeds.Count / 2);
                choices.Add(new SourceChoice(label, encoder, selected, Math.Clamp(quality, limits.Low, limits.High), options));
            }

            var match = encoders.FirstOrDefault(e => e.ShortName == source.Encoder);
            Add("Match Source Encoding", match, source.UltraFast ? "ultrafast" : "medium",
                source.Crf ?? (match?.IsX264 == true ? 20 : 23), source.AdvancedOptions());
            Add("Balance Quality and Size (x265)", encoders.FirstOrDefault(e => e.ShortName == "x265_10bit"), "medium", 23);
            foreach (var encoder in encoders.Where(e => e.IsHardwareEncoder && e.ShortName.Contains("_h265")))
            {
                Add("Hardware · " + encoder.DisplayName, encoder, "quality", encoder.IsMediaFoundation ? 70 : 23);
            }

            this.Modes.ItemsSource = choices;
            this.Modes.SelectedIndex = 0;
            this.Modes.SelectionChanged += (_, _) => this.Refresh();
            this.UseFormat.Click += (_, _) => this.Refresh();
            this.ApplyButton.Click += (_, _) => this.DialogResult = true;
            this.Refresh();
        }

        internal SourceChoice Choice => this.Modes.SelectedItem as SourceChoice;

        internal OutputFormat Format => this.UseFormat.IsChecked == true ? this.detected ?? this.current : this.current;

        private void Refresh()
        {
            var choice = this.Choice;
            this.ApplyButton.IsEnabled = choice != null && (this.Format switch
            {
                OutputFormat.Mkv => choice.Encoder.SupportsMKV,
                OutputFormat.Mp4 => choice.Encoder.SupportsMP4,
                OutputFormat.Mov => choice.Encoder.SupportsMOV,
                OutputFormat.WebM => choice.Encoder.SupportsWebM,
                _ => false
            });
            this.Report.Text = !this.ApplyButton.IsEnabled
                ? "No compatible encoder for this selection. Try another mode or choose MP4 or MKV in Summary."
                : $"{this.Format} · {choice.Encoder.DisplayName} · {choice.Speed ?? "default"} · {HandBrakeEncoderHelpers.GetVideoQualityRateControlName(choice.Encoder.ShortName)} {choice.Quality}\n" +
                  (choice.Options.Length == 0 ? "No advanced options copied." : choice.Options);
        }
    }
}
