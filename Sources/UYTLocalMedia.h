#import <AVFoundation/AVFoundation.h>

#ifdef __cplusplus
extern "C" {
#endif

// Validate a local file before promoting it to the downloads list.
BOOL UYTValidateLocalMedia(NSString *path, AVMediaType requiredTrack, BOOL requiresAudio, NSTimeInterval *duration);

#ifdef __cplusplus
}
#endif
