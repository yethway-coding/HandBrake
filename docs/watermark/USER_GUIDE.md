# Using Watermark

Keep the custom application in a separate folder. It has the same app name and bundle ID as upstream HandBrake. Quit other HandBrake instances first. Preferences and queues may be shared. Back up existing presets and queues before switching builds.

1. Open a source and choose an encoding preset. Set output size, cropping, rotation and padding in Dimensions.
2. In Filters, choose Add Image… in Watermark. Select a PNG or JPEG. Transparent PNG is recommended. The first layer defaults to top right with 16-pixel margins.
3. Use the layer menu to edit one image. The Watermark checkbox bypasses every layer without deleting them. Enabled applies to the selected layer. Forward paints later, Back paints earlier. Replace… keeps placement settings. Remove deletes one layer and Reset clears all layers.
4. Choose an anchor or Custom. X and Y count output pixels from the upper left. Margins inset anchored edges. Centered axes ignore their margin. The image stays inside the frame.
5. Set pixel width and scale. Lock ratio derives height. Unlock it to set height independently. Original Size resets dimensions and scale. Relative to output width interprets Scale as a percentage of the output width. With the ratio unlocked in this mode, height remains in pixels.
6. Set Opacity from 0 to 100 percent. Clear Entire video for a timed interval. Enter the end first if the start would exceed the current end. Start and end are seconds from the encoded range. Fade durations also use seconds. Commit numeric edits with Return or Tab.
7. Check Preview. Use Movie Preview for burned subtitles together with watermarks and for checking fades. The original still preview omits subtitle rendering.
8. Save a custom preset to reuse the settings. Preset JSON includes absolute image paths. It does not include the images or local security permissions. Keep files accessible through queue completion. If a file is missing, damaged or inaccessible, use Replace… and resave the job or preset.

## Myanmar subtitle workflow

Select H.265 (VideoToolbox) or its 10-bit variant where available. Import the Unicode Myanmar SRT with UTF-8 encoding and select Burn In. Check a subtitle cue in Movie Preview and avoid placing the watermark over that region. Select AAC Passthru for a compatible AAC source or an appropriate passthrough option for the selected container. Keep existing quality and frame rate choices. File size depends on the source and encoder. Use MKV for extra subtitle or audio formats unsupported in MP4.
