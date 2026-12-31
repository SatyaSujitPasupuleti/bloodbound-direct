// Encode Blood's RGBA output using the system PNG codec.
#import <AppKit/AppKit.h>
int main(void) {
    @autoreleasepool {
        NSData *pixels = [NSData dataWithContentsOfFile:@".build/icon.rgba"];
        if (pixels.length != 1024*1024*4) return 1;
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:1024 pixelsHigh:1024 bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:4096 bitsPerPixel:32];
        if (!rep) return 1;
        memcpy(rep.bitmapData, pixels.bytes, pixels.length);
        return ![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@".build/icon.png" atomically:YES];
    }
}
