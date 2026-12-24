// Lab only: a Retina display that exists only on the build machine, so pictures come out sharp.
#import <AppKit/AppKit.h>
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)w height:(unsigned int)h refreshRate:(double)r;
@end
@interface CGVirtualDisplaySettings : NSObject
@property(nonatomic) unsigned int hiDPI;
@property(nonatomic, strong) NSArray *modes;
@end
@interface CGVirtualDisplayDescriptor : NSObject
@property(nonatomic, strong) dispatch_queue_t queue;
@property(nonatomic, strong) NSString *name;
@property(nonatomic) CGPoint redPrimary, greenPrimary, bluePrimary, whitePoint;
@property(nonatomic) unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property(nonatomic) CGSize sizeInMillimeters;
@property(nonatomic, copy) void (^terminationHandler)(id, id);
@end
@interface CGVirtualDisplay : NSObject
@property(nonatomic, readonly) unsigned int displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)d;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)s;
@end
int main(void) { @autoreleasepool {
    [NSApplication sharedApplication];
    CGVirtualDisplayDescriptor *d = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
    d.queue = dispatch_get_main_queue(); d.name = @"Sharp"; d.maxPixelsWide = 3024; d.maxPixelsHigh = 1964;
    d.sizeInMillimeters = CGSizeMake(302, 196); d.productID = 0x1234; d.vendorID = 0x3456; d.serialNum = 1;
    d.redPrimary = CGPointMake(0.64, 0.33); d.greenPrimary = CGPointMake(0.3, 0.6); d.bluePrimary = CGPointMake(0.15, 0.06); d.whitePoint = CGPointMake(0.3127, 0.329);
    CGVirtualDisplay *v = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
    CGVirtualDisplaySettings *s = [NSClassFromString(@"CGVirtualDisplaySettings") new]; s.hiDPI = 1;
    s.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:1512 height:982 refreshRate:60]];
    BOOL ok = [v applySettings:s];
    printf("virtual display %u applied %d\n", v.displayID, ok); fflush(stdout);
    if (!ok) return 1;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        CGDisplayConfigRef c; CGBeginDisplayConfiguration(&c);
        CGConfigureDisplayOrigin(c, v.displayID, 0, 0); CGConfigureDisplayOrigin(c, CGMainDisplayID(), 1512, 0);
        printf("made main: %d\n", CGCompleteDisplayConfiguration(c, kCGConfigureForSession));
        for (NSScreen *n in NSScreen.screens) printf("screen %s %s %.0fx\n", n.localizedName.UTF8String, NSStringFromRect(n.frame).UTF8String, n.backingScaleFactor);
        fflush(stdout);
    });
    [NSApp run]; } return 0; }
