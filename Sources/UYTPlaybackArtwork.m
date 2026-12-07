#import "UYTPlaybackArtwork.h"

UIImage *UYTArtworkForNowPlayingImage(UIImage *image) {
    if (image && image.size.width > 0 && image.size.height > 0) return image;
    static UIImage *placeholder;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
        format.scale = 1.0;
        format.opaque = YES;
        CGSize size = CGSizeMake(32, 32);
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
        placeholder = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
            [[UIColor colorWithWhite:0.2 alpha:1.0] setFill];
            CGContextFillRect(context.CGContext, CGRectMake(0, 0, size.width, size.height));
        }];
    });
    return placeholder;
}
