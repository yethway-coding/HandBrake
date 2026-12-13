// Kiwi Encoder, GPL v2.
namespace HandBrakeWPF.ViewModels
{
    using System;
    using System.IO;
    using System.Threading.Tasks;
    using System.Windows;

    using HandBrake.Interop.Interop;
    using HandBrake.Interop.Interop.Interfaces.Model.Picture;
    using HandBrakeWPF.Model.Filters;
    using HandBrakeWPF.Model.Picture;
    using HandBrakeWPF.Model.Video;
    using HandBrakeWPF.Services.Encode.Model;
    using HandBrakeWPF.Services.Encode.Model.Models;
    using HandBrakeWPF.Services.Encode.Model.Models.Video;
    using HandBrakeWPF.Services.Presets.Factories;
    using HandBrakeWPF.Services.Presets.Model;
    using HandBrakeWPF.Services.Scan.Model;
    using HandBrakeWPF.Views;

    public partial class MainViewModel
    {
        private bool inspectingSource;

        public async void ExtractSourcePreset()
        {
            var title = this.SelectedTitle;
            var task = this.CurrentTask;
            if (this.inspectingSource || title == null || task == null) return;
            this.inspectingSource = true;
            try
            {
                var source = await Task.Run(() => SourceEncoding.Read(title.SourcePath, title.Container,
                    title.VideoCodec, title.ColorInformation?.BitDepth ?? 0));
                if (title != this.SelectedTitle || task != this.CurrentTask) return;
                var dialog = new SourcePresetDialog(title, source, task.OutputFormat) { Owner = Application.Current.MainWindow };
                if (dialog.ShowDialog() != true || title != this.SelectedTitle || task != this.CurrentTask) return;

                var preview = this.StaticPreviewViewModel as StaticPreviewViewModel;
                if (dialog.Actions.SelectedIndex == 1 && (preview == null || preview.IsEncoding))
                {
                    this.errorService.ShowMessageBox("Finish the current preview first.", "Extract Source Preset", MessageBoxButton.OK, MessageBoxImage.Information);
                    return;
                }

                this.ApplySourceSettings(dialog);
                switch (dialog.Actions.SelectedIndex)
                {
                    case 1:
                        this.OpenPreviewWindow();
                        preview.UpdatePreviewFrame(title, task, this.ScannedSource);
                        preview.Duration = 10;
                        preview.EncodeFile();
                        break;
                    case 2:
                        this.PresetAdd();
                        break;
                    case 3:
                        this.ExportSourcePreset();
                        break;
                }
            }
            catch (Exception ex)
            {
                this.errorService.ShowError("Could not complete the source preset action.", ex.Message, ex.ToString());
            }
            finally
            {
                this.inspectingSource = false;
            }
        }

        private void ApplySourceSettings(SourcePresetDialog dialog)
        {
            var choice = dialog.Choice;
            var task = this.CurrentTask;
            var settings = new EncodeTask(task)
            {
                VideoEncoder = choice.Encoder,
                VideoEncodeRateType = VideoEncodeRateType.ConstantQuality,
                Quality = choice.Quality,
                VideoBitrate = null,
                Framerate = null,
                FramerateMode = FramerateMode.VFR,
                MultiPass = false,
                TurboAnalysisPass = false,
                VideoPreset = choice.Speed == null ? null : new VideoPreset(choice.Speed, choice.Speed),
                VideoProfile = choice.Encoder.ShortName == "x265_10bit" ? new VideoProfile("Main 10", "main10") : null,
                VideoLevel = null,
                VideoTunes = new(),
                ExtraAdvancedArguments = choice.Options,
                OutputFormat = dialog.Format
            };

            // Switching back to a source container can produce the input path.
            // Keep the extension change from targeting the original file.
            if (task.OutputFormat != dialog.Format && !string.IsNullOrEmpty(task.Destination) &&
                string.Equals(Path.ChangeExtension(task.Destination, Path.GetExtension(task.Source)), task.Source, StringComparison.OrdinalIgnoreCase))
            {
                this.Destination = Path.Combine(Path.GetDirectoryName(task.Destination) ?? "",
                    Path.GetFileNameWithoutExtension(task.Destination) + "-encoded" + Path.GetExtension(task.Destination));
            }

            this.SummaryViewModel.SetContainer(dialog.Format);
            var preset = new Preset { Task = settings };
            if (dialog.UseDimensions.IsChecked == true)
            {
                settings.Cropping = new Cropping { CropMode = (int)CropMode.None };
                settings.Padding = new PaddingFilter();
                settings.MaxWidth = settings.MaxHeight = null;
                settings.OptimalSize = settings.KeepDisplayAspect = true;
                settings.AllowUpscaling = false;
                settings.Anamorphic = this.SelectedTitle.ParVal.Width == this.SelectedTitle.ParVal.Height ? Anamorphic.None : Anamorphic.Automatic;
                this.PictureSettingsViewModel.SetPreset(preset, task);
            }

            this.VideoViewModel.SetPreset(preset, task);
            this.IsModifiedPreset = true;
            this.SummaryViewModel.UpdateTask(task);
        }

        private void ExportSourcePreset()
        {
            var save = new Microsoft.Win32.SaveFileDialog
            {
                Filter = "JSON preset (*.json)|*.json",
                FileName = Path.GetFileNameWithoutExtension(this.SelectedTitle.SourcePath),
                DefaultExt = ".json",
                AddExtension = true
            };
            if (save.ShowDialog() != true) return;
            var preset = new Preset { Name = Path.GetFileNameWithoutExtension(save.FileName), Category = "Custom" };
            preset.Update(new EncodeTask(this.CurrentTask), this.AudioViewModel.AudioBehaviours, this.SubtitleViewModel.SubtitleBehaviours);
            HandBrakePresetService.ExportPreset(save.FileName, JsonPresetFactory.ExportPreset(preset));
        }
    }
}
