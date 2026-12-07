#import "LegacyArtworkProbe.h"
#import "../Shared/UYTPlaybackArtwork.h"
#import <MediaPlayer/MediaPlayer.h>

BOOL UYTTestLegacyArtwork(BOOL hasArtwork) {
    UIImage *original = nil;
    if (hasArtwork) {
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(24, 24)];
        original = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
            [[UIColor blueColor] setFill];
            CGContextFillRect(context.CGContext, CGRectMake(0, 0, 24, 24));
        }];
        if (!original) return NO;
    }
    UIImage *image = UYTArtworkForNowPlayingImage(original);
    if (!image.CGImage || (original && image != original)) return NO;
    @try {
        // Match the system constructor named in the device crash report.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        MPMediaItemArtwork *artwork = [[MPMediaItemArtwork alloc] initWithImage:image];
#pragma clang diagnostic pop
        return artwork.bounds.size.width > 0 && artwork.bounds.size.height > 0;
    } @catch (__unused NSException *exception) {
        return NO;
    }
}
