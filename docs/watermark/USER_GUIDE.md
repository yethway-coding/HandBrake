# Using Watermark

Kiwi Encoder uses its own bundle ID, preferences and queue. It leaves upstream HandBrake installed separately. Export presets from FrameMark or HandBrake and import them in Kiwi Encoder if needed. Use Kiwi Encoder Releases… for updates. This Apple Silicon prerelease is ad hoc signed and unnotarized. macOS may block it.

1. Open a source and choose an encoding preset. Set output size, cropping, rotation and padding in Dimensions.
2. In Filters, choose Add Image… in Watermark. Select a PNG or JPEG. Transparent PNG is recommended. The first layer defaults to top right with 16-pixel margins.
3. Use the layer menu to edit one image. The Watermark checkbox bypasses every layer without deleting them. Enabled applies to the selected layer. Forward paints later, Back paints earlier. Replace… keeps placement settings. Remove deletes one layer and Reset clears all layers.
4. Choose an anchor or Custom. X and Y count output pixels from the upper left. Margins inset anchored edges. Centered axes ignore their margin. The image stays inside the frame.
5. Set display pixel width and scale. On anamorphic video, leave Lock ratio on for the original logo shape. Custom X/Y and margins continue to use storage pixels. Lock ratio derives height. Unlock it to set height independently. Original Size resets dimensions and scale. Relative to output width interprets Scale as a percentage of the display width. With the ratio unlocked in this mode, height remains in pixels.
6. Set Opacity from 0 to 100 percent. Clear Entire video for a timed interval. Enter the end first if the start would exceed the current end. Start and end are seconds from the encoded range. Fade durations also use seconds. Commit numeric edits with Return or Tab.
7. Check Preview. Use Movie Preview for burned subtitles together with watermarks and for checking fades. The original still preview omits subtitle rendering.
8. Save a custom preset to reuse the settings. Preset JSON includes absolute image paths. It does not include the images or local security permissions. Keep files accessible through queue completion. If a file is missing, damaged or inaccessible, use Replace… and resave the job or preset.

## Myanmar subtitle workflow

Select H.265 (VideoToolbox) or its 10-bit variant where available. Import the Unicode Myanmar SRT with UTF-8 encoding and select Burn In. Check a subtitle cue in Movie Preview and avoid placing the watermark over that region. Select AAC Passthru for a compatible AAC source or an appropriate passthrough option for the selected container. Keep existing quality and frame rate choices. File size depends on the source and encoder. Use MKV for extra subtitle or audio formats unsupported in MP4.

If a source shows decoder errors or drops frames, clear “Enable the VideoToolbox hardware decoders” in Settings and rescan the source. Leave H.265 (VideoToolbox) selected as the video encoder. This combination passed the full 1080p test. Check the activity log for decoder errors before discarding originals.
