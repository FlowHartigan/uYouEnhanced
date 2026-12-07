#import "UYTLocalMedia.h"
#include <math.h>

static BOOL UYTHasPlayableTrack(AVAsset *asset, AVMediaType mediaType) {
    for (AVAssetTrack *track in [asset tracksWithMediaType:mediaType]) {
        if (track.playable && track.enabled && track.formatDescriptions.count
            && CMTimeCompare(track.timeRange.duration, kCMTimeZero) > 0) return YES;
    }
    return NO;
}

BOOL UYTValidateLocalMedia(NSString *path, AVMediaType requiredTrack, BOOL requiresAudio, NSTimeInterval *duration) {
    if (!path.length) return NO;
    NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
    if (![attributes.fileType isEqualToString:NSFileTypeRegular] || attributes.fileSize == 0) return NO;
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path]
                                        options:@{AVURLAssetPreferPreciseDurationAndTimingKey: @YES}];
    NSTimeInterval seconds = CMTimeGetSeconds(asset.duration);
    if (!asset.playable || !isfinite(seconds) || seconds <= 0 ||
        !UYTHasPlayableTrack(asset, requiredTrack) ||
        (requiresAudio && !UYTHasPlayableTrack(asset, AVMediaTypeAudio))) return NO;
    if (duration) *duration = seconds;
    return YES;
}
