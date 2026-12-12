// --------------------------------------------------------------------------------------------------------------------
// <copyright file="FiltersView.xaml.cs" company="HandBrake Project (http://handbrake.fr)">
//   This file is part of the HandBrake source code - It may be used under the terms of the GNU General Public License.
// </copyright>
// <summary>
//   Interaction logic for FiltersView.xaml
// </summary>
// --------------------------------------------------------------------------------------------------------------------

namespace HandBrakeWPF.Views
{
    using System;
    using System.Collections.Generic;
    using System.ComponentModel;
    using System.IO;
    using System.Text.Json;
    using System.Windows;
    using System.Windows.Controls;
    using System.Windows.Data;
    using System.Windows.Media.Imaging;
    using HandBrakeWPF.Services.Encode.Model;
    using HandBrakeWPF.ViewModels;

    /// <summary>
    /// Interaction logic for FiltersView.xaml
    /// </summary>
    public partial class FiltersView : UserControl
    {
        /// <summary>
        /// Initializes a new instance of the <see cref="FiltersView"/> class.
        /// </summary>
        public FiltersView()
        {
            InitializeComponent();
            this.DataContextChanged += this.ModelChanged;
            if (this.Model != null)
                this.ModelChanged(this, new DependencyPropertyChangedEventArgs(DataContextProperty, null, this.Model));
        }

        private List<WatermarkLayer> layers = new();
        private FiltersViewModel Model => this.DataContext as FiltersViewModel;
        private WatermarkLayer Selected => this.Layers.SelectedItem as WatermarkLayer;

        private void ModelChanged(object sender, DependencyPropertyChangedEventArgs e)
        {
            if (e.OldValue is FiltersViewModel old)
                PropertyChangedEventManager.RemoveHandler(old, this.Reload, nameof(old.CurrentTask));
            if (e.NewValue is FiltersViewModel model)
            {
                PropertyChangedEventManager.AddHandler(model, this.Reload, nameof(model.CurrentTask));
                this.Reload(null, null);
            }
        }

        private void Reload(object sender, PropertyChangedEventArgs e)
        {
            if (this.Model?.CurrentTask == null) return;
            var task = this.Model.CurrentTask;
            this.Bypass.IsChecked = task.PictureWatermarksDisabled;
            try
            {
                this.layers = WatermarkLayer.Read(task.PictureWatermarks);
                this.RefreshLayers(0);
            }
            catch (JsonException)
            {
                this.layers = new();
                this.RefreshLayers(-1);
                this.Warning.Text = "Invalid watermark preset. Reset the list or choose a different preset.";
            }
        }

        private void RefreshLayers(int index)
        {
            this.Layers.ItemsSource = null;
            this.Layers.ItemsSource = this.layers;
            this.Layers.SelectedIndex = Math.Min(index, this.layers.Count - 1);
            if (this.Layers.SelectedIndex < 0) this.RefreshSelection();
        }

        private static BitmapImage ReadImage(string path)
        {
            if (!Path.IsPathFullyQualified(path) || path.StartsWith(@"\\"))
                throw new IOException("Choose a local image.");
            using var stream = File.OpenRead(path);
            var decoder = BitmapDecoder.Create(stream, BitmapCreateOptions.DelayCreation, BitmapCacheOption.None);
            if (decoder is not PngBitmapDecoder && decoder is not JpegBitmapDecoder)
                throw new IOException("Select a PNG or JPEG image.");
            var frame = decoder.Frames[0];
            if ((long)frame.PixelWidth * frame.PixelHeight > 64000000)
                throw new IOException("Image exceeds 64 megapixels.");
            stream.Position = 0;
            var bitmap = new BitmapImage();
            bitmap.BeginInit();
            bitmap.CacheOption = BitmapCacheOption.OnLoad;
            bitmap.StreamSource = stream;
            bitmap.EndInit();
            bitmap.Freeze();
            return bitmap;
        }

        private void RefreshSelection()
        {
            this.LayerControls.DataContext = this.Selected;
            this.LayerControls.Visibility = this.Selected == null ? Visibility.Collapsed : Visibility.Visible;
            this.Thumb.Source = null;
            this.Warning.Text = string.Empty;
            if (this.Selected == null) return;
            try { this.Thumb.Source = ReadImage(this.Selected.Path); }
            catch (Exception ex) { this.Warning.Text = "Replace this image. " + ex.Message; }
        }

        private void PickImage(object sender, RoutedEventArgs e)
        {
            bool replace = sender == this.Replace;
            if (replace && this.Selected == null) return;
            if (!replace && this.layers.Count >= 64)
            {
                this.Warning.Text = "Up to 64 layers are supported.";
                return;
            }
            var picker = new Microsoft.Win32.OpenFileDialog { Filter = "PNG or JPEG|*.png;*.jpg;*.jpeg" };
            if (picker.ShowDialog(Window.GetWindow(this)) != true) return;
            try
            {
                var image = ReadImage(picker.FileName);
                var layer = replace ? this.Selected : new WatermarkLayer();
                layer.Path = picker.FileName;
                layer.Iw = image.PixelWidth;
                layer.Ih = image.PixelHeight;
                if (!replace)
                {
                    layer.Width = layer.Iw;
                    layer.Height = layer.Ih;
                    this.layers.Add(layer);
                }
                this.RefreshLayers(this.layers.IndexOf(layer));
                this.Save();
            }
            catch (Exception ex) { this.Warning.Text = ex.Message; }
        }

        private void OriginalSize(object sender, RoutedEventArgs e)
        {
            var layer = this.Selected;
            if (layer == null) return;
            layer.Width = layer.Iw;
            layer.Height = layer.Ih;
            layer.Scale = 100;
            layer.Relative = false;
            this.LayerControls.DataContext = null;
            this.RefreshSelection();
            this.Save();
        }

        private void RemoveImage(object sender, RoutedEventArgs e)
        {
            int index = this.Layers.SelectedIndex;
            if (index < 0) return;
            this.layers.RemoveAt(index);
            this.RefreshLayers(index);
            this.Save();
        }

        private void MoveLayer(object sender, RoutedEventArgs e)
        {
            int i = this.Layers.SelectedIndex;
            int j = i + int.Parse((string)((Button)sender).Tag);
            if (i < 0 || j < 0 || j >= this.layers.Count) return;
            (this.layers[i], this.layers[j]) = (this.layers[j], this.layers[i]);
            this.RefreshLayers(j);
            this.Save();
        }

        private void ResetLayers(object sender, RoutedEventArgs e)
        {
            this.layers.Clear();
            this.Bypass.IsChecked = false;
            this.RefreshLayers(-1);
            this.Save();
        }

        private void Save()
        {
            if (this.Model?.CurrentTask == null) return;
            var task = this.Model.CurrentTask;
            task.PictureWatermarks = this.layers.Count == 0 ? string.Empty :
                JsonSerializer.Serialize(this.layers, JsonSerializerOptions.Web);
            task.PictureWatermarksDisabled = this.Bypass.IsChecked == true;
            this.Model.WatermarksChanged();
        }

        private void SelectLayer(object sender, SelectionChangedEventArgs e) => this.RefreshSelection();
        private void SaveLayer(object sender, DataTransferEventArgs e) => this.Save();
        private void BypassClick(object sender, RoutedEventArgs e) => this.Save();
    }
}
