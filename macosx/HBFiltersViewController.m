/*  HBPictureViewController.m $

 This file is part of the HandBrake source code.
 Homepage: <http://handbrake.fr/>.
 It may be used under the terms of the GNU General Public License. */

#import "HBFiltersViewController.h"

@import HandBrakeKit;
#import "HBWatermarkEditor.h"

@interface HBFiltersDocument : NSView
@end

@implementation HBFiltersDocument
- (BOOL)isFlipped { return YES; }
@end

@interface HBFiltersViewController ()

@property (nonatomic, strong) HBWatermarkEditor *editor;
@property (nonatomic, readwrite) NSColor *labelColor;

@end

@implementation HBFiltersViewController

- (instancetype)init
{
    self = [super initWithNibName:@"HBFiltersViewController" bundle:nil];
    if (self)
    {
        _labelColor = [NSColor disabledControlTextColor];
    }
    return self;
}

- (void)loadView
{
    [super loadView];
    NSView *original = self.view;
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:original.frame];
    scroll.drawsBackground = NO;
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    NSView *document = [[HBFiltersDocument alloc] initWithFrame:original.bounds];
    scroll.documentView = document;
    self.editor = [[HBWatermarkEditor alloc] initWithFrame:NSZeroRect];
    self.editor.filters = self.filters;
    original.translatesAutoresizingMaskIntoConstraints = NO;
    self.editor.translatesAutoresizingMaskIntoConstraints = NO;
    document.translatesAutoresizingMaskIntoConstraints = NO;
    [document addSubview:self.editor];
    [document addSubview:original];
    [NSLayoutConstraint activateConstraints:@[
        [document.topAnchor constraintEqualToAnchor:scroll.contentView.topAnchor],
        [document.leadingAnchor constraintEqualToAnchor:scroll.contentView.leadingAnchor],
        [document.widthAnchor constraintEqualToAnchor:scroll.contentView.widthAnchor],
        [self.editor.leadingAnchor constraintEqualToAnchor:document.leadingAnchor constant:16],
        [self.editor.topAnchor constraintEqualToAnchor:document.topAnchor constant:8],
        [original.topAnchor constraintEqualToAnchor:self.editor.bottomAnchor constant:6],
        [original.leadingAnchor constraintEqualToAnchor:document.leadingAnchor],
        [original.trailingAnchor constraintEqualToAnchor:document.trailingAnchor],
        [original.heightAnchor constraintEqualToConstant:NSHeight(original.bounds)],
        [original.bottomAnchor constraintEqualToAnchor:document.bottomAnchor]
    ]];
    self.view = scroll;
}

- (void)setFilters:(HBFilters *)filters
{
    _filters = filters;
    self.editor.filters = filters;

    if (_filters)
    {
        self.labelColor = [NSColor controlTextColor];
    }
    else
    {
        self.labelColor = [NSColor disabledControlTextColor];
    }

}

@end
