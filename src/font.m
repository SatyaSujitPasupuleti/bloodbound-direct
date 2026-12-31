// Rasterize one horizontal line into an 8-bit coverage mask. Blood handles layout.
#import <CoreText/CoreText.h>
#import <Foundation/Foundation.h>
uint64_t room_mask(uint64_t size, uint64_t bold, const uint8_t *bytes, uint64_t length,
                   uint8_t *mask, uint64_t capacity) {
    if (!size || size>36 || !length || length>1024 || capacity!=1024*56) return 0;
    @autoreleasepool {
        NSString *text=[[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding];
        if (!text) return 0;
        CTFontRef font=CTFontCreateWithName(bold ? CFSTR("Georgia-Bold") : CFSTR("Georgia"),size,NULL);
        NSDictionary *attrs=@{(__bridge NSString *)kCTFontAttributeName:(__bridge id)font,
                              (__bridge NSString *)kCTForegroundColorFromContextAttributeName:@YES};
        NSAttributedString *str=[[NSAttributedString alloc] initWithString:text attributes:attrs];
        CTLineRef line=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)str);
        CGFloat ascent,descent;
        double width=CTLineGetTypographicBounds(line,&ascent,&descent,NULL);
        CGColorSpaceRef gray=CGColorSpaceCreateDeviceGray();
        CGContextRef ctx=CGBitmapContextCreate(mask,1024,56,8,1024,gray,kCGImageAlphaNone);
        if (ctx) {
            CGContextSetGrayFillColor(ctx,1,1);
            CGContextSetTextPosition(ctx,0,round(28-(ascent-descent)/2));
            CTLineDraw(line,ctx);
            CGContextRelease(ctx);
        } else width=0;
        CGColorSpaceRelease(gray);
        CFRelease(line);
        CFRelease(font);
        return (uint64_t)ceil(width);
    }
}
