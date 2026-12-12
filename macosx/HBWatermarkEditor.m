/* Part of HandBrake. GNU GPL v2. See COPYING. */
#import "HBWatermarkEditor.h"
@import HandBrakeKit;

@implementation HBWatermarkEditor
{
    NSPopUpButton *_layers;
    NSImageView *_thumbnail;
    NSTextField *_path;
    NSButton *_master;
    NSButton *_add;
    NSMutableDictionary<NSString *, NSControl *> *_fields;
    NSInteger _index;
}

- (NSButton *)button:(NSString *)title action:(SEL)action
{
    NSButton *button = [NSButton buttonWithTitle:title target:self action:action];
    button.controlSize = NSControlSizeSmall;
    return button;
}

- (NSButton *)check:(NSString *)key title:(NSString *)title
{
    NSButton *button = [NSButton checkboxWithTitle:title target:self action:@selector(change:)];
    button.identifier = key;
    _fields[key] = button;
    return button;
}

- (NSTextField *)field:(NSString *)key title:(NSString *)title max:(double)max
{
    NSTextField *field = [NSTextField textFieldWithString:@""];
    NSNumberFormatter *format = [[NSNumberFormatter alloc] init];
    format.numberStyle = NSNumberFormatterDecimalStyle;
    format.usesGroupingSeparator = NO;
    format.minimum = @0;
    format.maximum = @(max);
    format.maximumFractionDigits = 3;
    field.formatter = format;
    field.identifier = key;
    field.target = self;
    field.action = @selector(change:);
    field.cell.sendsActionOnEndEditing = YES;
    field.accessibilityLabel = title;
    field.toolTip = title;
    [field.widthAnchor constraintEqualToConstant:62].active = YES;
    _fields[key] = field;
    return field;
}

- (void)row:(NSArray *)items
{
    NSStackView *row = [NSStackView stackViewWithViews:@[]];
    row.spacing = 7;
    for (id item in items)
    {
        NSControl *view = [item isKindOfClass:NSString.class] ? [NSTextField labelWithString:item] : item;
        view.controlSize = NSControlSizeSmall;
        view.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
        [row addArrangedSubview:view];
    }
    [self addArrangedSubview:row];
}

- (instancetype)initWithFrame:(NSRect)frame
{
    if (!(self = [super initWithFrame:frame]))
        return nil;
    self.orientation = NSUserInterfaceLayoutOrientationVertical;
    self.alignment = NSLayoutAttributeLeading;
    self.spacing = 6;
    _fields = [NSMutableDictionary dictionary];
    _layers = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _layers.target = self;
    _layers.action = @selector(selectLayer:);
    _layers.accessibilityLabel = @"Watermark layer";
    [_layers.widthAnchor constraintEqualToConstant:156].active = YES;
    _add = [self button:@"Add Image…" action:@selector(choose:)];
    _master = [NSButton checkboxWithTitle:@"Watermark" target:self action:@selector(toggleWatermarks:)];
    [self row:@[_master, _add, _layers, [self check:@"enabled" title:@"Enabled"],
                [self button:@"Replace…" action:@selector(choose:)],
                [self button:@"Remove" action:@selector(removeLayer:)],
                [self button:@"Back" action:@selector(back:)],
                [self button:@"Forward" action:@selector(forward:)],
                [self button:@"Reset" action:@selector(resetLayers:)]]];
    _thumbnail = [[NSImageView alloc] init];
    _thumbnail.imageScaling = NSImageScaleProportionallyUpOrDown;
    [_thumbnail.widthAnchor constraintEqualToConstant:64].active = YES;
    [_thumbnail.heightAnchor constraintEqualToConstant:36].active = YES;
    _path = [NSTextField labelWithString:@""];
    _path.selectable = YES;
    _path.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [_path.widthAnchor constraintEqualToConstant:545].active = YES;
    [self row:@[_thumbnail, _path]];
    NSPopUpButton *position = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [position addItemsWithTitles:@[@"Top Left", @"Top Center", @"Top Right", @"Middle Left",
                                   @"Center", @"Middle Right", @"Bottom Left", @"Bottom Center",
                                   @"Bottom Right", @"Custom"]];
    position.target = self;
    position.action = @selector(change:);
    position.identifier = @"position";
    position.accessibilityLabel = @"Position";
    _fields[@"position"] = position;
    [self row:@[@"Position", position, @"X", [self field:@"x" title:@"X" max:65535],
                @"Y", [self field:@"y" title:@"Y" max:65535],
                @"Margins (px)   H", [self field:@"marginX" title:@"Horizontal margin" max:65535],
                @"V", [self field:@"marginY" title:@"Vertical margin" max:65535]]];
    [self row:@[@"Width", [self field:@"width" title:@"Width (px)" max:100000],
                @"Height", [self field:@"height" title:@"Height (px)" max:100000],
                [self check:@"lock" title:@"Lock ratio"], [self button:@"Original Size" action:@selector(original:)],
                @"Scale %", [self field:@"scale" title:@"Scale" max:10000],
                [self check:@"relative" title:@"Relative to output width"]]];
    [self row:@[@"Opacity %", [self field:@"opacity" title:@"Opacity" max:100],
                [self check:@"entire" title:@"Entire video"],
                @"Start (s)", [self field:@"start" title:@"Start time" max:999999],
                @"End (s)", [self field:@"end" title:@"End time" max:999999]]];
    [self row:@[@"Fade in (s)", [self field:@"fadeIn" title:@"Fade in" max:999999],
                @"Fade out (s)", [self field:@"fadeOut" title:@"Fade out" max:999999]]];
    return self;
}

- (void)setFilters:(HBFilters *)filters
{
    [NSNotificationCenter.defaultCenter removeObserver:self name:HBFiltersChangedNotification object:nil];
    _filters = filters;
    _index = 0;
    if (filters)
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh:)
                                                 name:HBFiltersChangedNotification object:filters];
    [self refresh:nil];
}

- (void)refresh:(NSNotification *)note
{
    NSArray *layers = self.filters.watermarks;
    _index = MAX(0, MIN(_index, (NSInteger)layers.count - 1));
    [_layers removeAllItems];
    for (NSDictionary *layer in layers)
        [_layers addItemWithTitle:[NSString stringWithFormat:@"%ld · %@", (long)_layers.numberOfItems + 1,
                                   [layer[@"path"] lastPathComponent]]];
    _master.enabled = layers.count > 0;
    _master.state = layers.count && !self.filters.watermarksDisabled ? NSControlStateValueOn : NSControlStateValueOff;
    _add.enabled = self.filters && layers.count < 64;
    for (NSView *row in self.arrangedSubviews)
    {
        if (row == self.arrangedSubviews.firstObject)
        {
            for (NSView *view in ((NSStackView *)row).arrangedSubviews)
                if (view != _add && view != ((NSStackView *)row).arrangedSubviews.firstObject)
                    view.hidden = !layers.count;
        }
        else
            row.hidden = !layers.count;
    }
    if (!layers.count)
    {
        _thumbnail.image = nil;
        _path.stringValue = @"";
        return;
    }
    [_layers selectItemAtIndex:_index];
    NSDictionary *layer = layers[_index];
    NSString *path = layer[@"path"];
    if (![_path.toolTip isEqualToString:path] || !_thumbnail.image)
        _thumbnail.image = [[NSImage alloc] initWithContentsOfFile:path];
    _path.stringValue = _thumbnail.image ? path : [@"Missing or invalid image — Replace…   " stringByAppendingString:path];
    _path.textColor = _thumbnail.image ? NSColor.secondaryLabelColor : NSColor.systemRedColor;
    _path.toolTip = path;
    for (NSString *key in _fields)
    {
        NSControl *control = _fields[key];
        if ([control isKindOfClass:NSPopUpButton.class])
            [(NSPopUpButton *)control selectItemAtIndex:[layer[key] integerValue]];
        else
            control.objectValue = layer[key];
    }
    BOOL custom = [layer[@"position"] integerValue] == 9;
    _fields[@"x"].enabled = _fields[@"y"].enabled = custom;
    _fields[@"marginX"].enabled = _fields[@"marginY"].enabled = !custom;
    _fields[@"start"].enabled = _fields[@"end"].enabled = ![layer[@"entire"] boolValue];
    _fields[@"width"].enabled = ![layer[@"relative"] boolValue];
    _fields[@"height"].enabled = ![layer[@"lock"] boolValue];
}

- (void)toggleWatermarks:(NSButton *)sender
{
    self.filters.watermarksDisabled = sender.state == NSControlStateValueOff;
}

- (void)selectLayer:(NSPopUpButton *)sender
{
    _index = sender.indexOfSelectedItem;
    [self refresh:nil];
}

- (void)save:(NSDictionary *)layer
{
    NSMutableArray *layers = self.filters.watermarks.mutableCopy;
    if (_index == layers.count)
        [layers addObject:layer];
    else
        layers[_index] = layer;
    self.filters.watermarks = layers;
}

- (void)change:(NSControl *)sender
{
    if (_index >= self.filters.watermarks.count)
        return;
    NSMutableDictionary *layer = [self.filters.watermarks[_index] mutableCopy];
    NSString *key = sender.identifier;
    layer[key] = [sender isKindOfClass:NSPopUpButton.class] ?
        @([(NSPopUpButton *)sender indexOfSelectedItem]) : @(sender.doubleValue);
    if ([key isEqualToString:@"relative"])
        layer[@"scale"] = sender.integerValue ? @15 : @100;
    if ([layer[@"lock"] boolValue])
        layer[@"height"] = @(MAX(1, round([layer[@"width"] doubleValue] * [layer[@"ih"] doubleValue] / [layer[@"iw"] doubleValue])));
    if ([layer[@"width"] doubleValue] <= 0 || [layer[@"height"] doubleValue] <= 0 ||
        [layer[@"scale"] doubleValue] <= 0 || [layer[@"end"] doubleValue] <= [layer[@"start"] doubleValue])
    {
        [self refresh:nil];
        NSBeep();
        return;
    }
    [self save:layer];
}

- (void)choose:(NSButton *)sender
{
    NSOpenPanel *panel = NSOpenPanel.openPanel;
    panel.allowedFileTypes = @[@"png", @"jpg", @"jpeg"];
    [panel beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        if (response != NSModalResponseOK)
            return;
        NSImageRep *rep = [NSBitmapImageRep imageRepWithContentsOfURL:panel.URL];
        if (!rep || !rep.pixelsWide || !rep.pixelsHigh)
        {
            NSAlert *alert = [[NSAlert alloc] init];
            alert.messageText = @"Choose a valid PNG or JPEG image.";
            [alert beginSheetModalForWindow:self.window completionHandler:nil];
            return;
        }
        NSMutableDictionary *layer;
        if (sender == self->_add)
        {
            if (!self.filters.watermarks.count)
                self.filters.watermarksDisabled = NO;
            self->_index = self.filters.watermarks.count;
            layer = [@{@"enabled": @YES, @"position": @2, @"marginX": @16, @"marginY": @16,
                       @"x": @0, @"y": @0, @"lock": @YES, @"relative": @NO, @"scale": @100,
                       @"opacity": @100, @"entire": @YES, @"start": @0, @"end": @60,
                       @"fadeIn": @0, @"fadeOut": @0, @"width": @(rep.pixelsWide),
                       @"height": @(rep.pixelsHigh)} mutableCopy];
        }
        else
            layer = [self.filters.watermarks[self->_index] mutableCopy];
        NSData *bookmark = [HBUtilities bookmarkFromURL:panel.URL
                                               options:NSURLBookmarkCreationWithSecurityScope |
                                                       NSURLBookmarkCreationSecurityScopeAllowOnlyReadAccess];
        if (bookmark)
            [NSUserDefaults.standardUserDefaults setObject:bookmark forKey:[@"HBWatermark:" stringByAppendingString:panel.URL.path]];
        layer[@"path"] = panel.URL.path;
        layer[@"iw"] = @(rep.pixelsWide);
        layer[@"ih"] = @(rep.pixelsHigh);
        if ([layer[@"lock"] boolValue])
            layer[@"height"] = @(MAX(1, round([layer[@"width"] doubleValue] * rep.pixelsHigh / rep.pixelsWide)));
        [self save:layer];
    }];
}

- (void)original:(id)sender
{
    NSMutableDictionary *layer = [self.filters.watermarks[_index] mutableCopy];
    [layer addEntriesFromDictionary:@{@"width":layer[@"iw"], @"height":layer[@"ih"],
                                      @"scale":@100, @"relative":@NO, @"lock":@YES}];
    [self save:layer];
}

- (void)removeLayer:(id)sender
{
    NSMutableArray *layers = self.filters.watermarks.mutableCopy;
    [layers removeObjectAtIndex:_index];
    self.filters.watermarks = layers;
}

- (void)move:(NSInteger)delta
{
    NSMutableArray *layers = self.filters.watermarks.mutableCopy;
    NSInteger next = _index + delta;
    if (next >= 0 && next < layers.count)
    {
        [layers exchangeObjectAtIndex:_index withObjectAtIndex:next];
        _index = next;
        self.filters.watermarks = layers;
    }
}

- (void)back:(id)sender { [self move:-1]; }
- (void)forward:(id)sender { [self move:1]; }
- (void)resetLayers:(id)sender { self.filters.watermarks = @[]; }

@end
