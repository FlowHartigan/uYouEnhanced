#import "UYTLocalMedia.h"
#import <stdlib.h>

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 2) return EXIT_FAILURE;
        NSString *dir = @(argv[1]);
        NSArray *names = @[@"muxed.mp4", @"video-only.mp4", @"audio-only.m4a",
                           @"corrupt.mp4", @"empty.mp4", @"missing.mp4"];
        NSUInteger index = 0;
        for (NSString *name in names) {
            NSString *path = [dir stringByAppendingPathComponent:name];
            NSTimeInterval duration = -1;
            BOOL accepted = UYTValidateLocalMedia(path, AVMediaTypeVideo, YES, &duration);
            if (accepted != (index == 0) || (accepted ? duration <= 0 : duration != -1)) {
                NSLog(@"Unexpected result for %@ (accepted=%d duration=%f)", name, accepted, duration);
                return EXIT_FAILURE;
            }
            index++;
        }
        if (!UYTValidateLocalMedia([dir stringByAppendingPathComponent:@"audio-only.m4a"],
                                   AVMediaTypeAudio, NO, NULL)) return EXIT_FAILURE;
        NSLog(@"7 local media checks passed.");
        return EXIT_SUCCESS;
    }
}
