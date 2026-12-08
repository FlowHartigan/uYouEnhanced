#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <TargetConditionals.h>
#import "LogoMatch.h"

static NSString *const DTWordmark = @"HartzTube";
static Class DTHeaderClass;
static NSHashTable<UIView *> *DTHeaders;
static char DTSlotKey, DTReplacementKey, DTCustomTitleKey, DTVisualKey;
static void (*DTOriginalLayout)(UIView *, SEL);
static void (*DTOriginalDidMove)(UIView *, SEL);
static void (*DTOriginalSetCustomTitle)(UIView *, SEL, UIView *);
static void (*DTOriginalSetTitle)(UIView *, SEL, NSString *);
static void (*DTOriginalSetImage)(UIImageView *, SEL, UIImage *);
static UIImage *(*DTOriginalNamedImage)(id, SEL, NSString *);
static UIImage *(*DTOriginalBundleImage)(id, SEL, NSString *, NSBundle *, UITraitCollection *);
static char DTResourceKey;

static UIImage *DTDrawWordmark(UIImage *original, BOOL dark) {
    CGSize size = original.size;
    if (size.width < 32 || size.height < 10 || size.width > 400 || size.height > 100) return nil;

    CGFloat iconHeight = MIN(size.height * .72, 22);
    CGFloat iconWidth = iconHeight * 1.4;
    CGFloat gap = iconHeight * .24;
    CGFloat space = size.width - iconWidth - gap;
    if (space < 20) return nil;
    UIColor *foreground = dark ? UIColor.whiteColor : UIColor.blackColor;
    CGFloat fontSize = MIN(size.height * .8, 24);
    NSDictionary *attrs;
    CGSize text;
    do {
        attrs = @{NSFontAttributeName: [UIFont systemFontOfSize:fontSize weight:UIFontWeightBold],
                  NSForegroundColorAttributeName: foreground};
        text = [DTWordmark sizeWithAttributes:attrs];
        if (text.width <= space && text.height <= size.height) break;
        fontSize -= .5;
    } while (fontSize >= 8);
    if (text.width > space || text.height > size.height) return nil;

    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = MAX(1, original.scale);
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
    UIImage *image = [renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *ctx) {
        CGFloat y = (size.height - iconHeight) / 2;
        UIBezierPath *badge = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, y, iconWidth, iconHeight)
                                                         cornerRadius:iconHeight * .23];
        [[UIColor colorWithRed:1 green:.08 blue:.15 alpha:1] setFill];
        [badge fill];
        UIBezierPath *play = [UIBezierPath bezierPath];
        [play moveToPoint:CGPointMake(iconWidth * .42, y + iconHeight * .28)];
        [play addLineToPoint:CGPointMake(iconWidth * .42, y + iconHeight * .72)];
        [play addLineToPoint:CGPointMake(iconWidth * .68, y + iconHeight * .5)];
        [play closePath];
        [UIColor.whiteColor setFill];
        [play fill];
        [DTWordmark drawAtPoint:CGPointMake(iconWidth + gap, (size.height - text.height) / 2)
                 withAttributes:attrs];
    }];
    return [image imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}

static UIImage *DTMarkNamedImage(UIImage *image, NSString *name) {
    if (image && DTIsLogoAsset(name.UTF8String))
        objc_setAssociatedObject(image, &DTResourceKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return image;
}

static UIImage *DTNamedImage(id type, SEL cmd, NSString *name) {
    return DTMarkNamedImage(DTOriginalNamedImage(type, cmd, name), name);
}

static UIImage *DTBundleImage(id type, SEL cmd, NSString *name, NSBundle *bundle, UITraitCollection *traits) {
    return DTMarkNamedImage(DTOriginalBundleImage(type, cmd, name, bundle, traits), name);
}

static UIView *DTFindHeader(UIView *view) {
    for (; view; view = view.superview)
        if ([view isKindOfClass:DTHeaderClass]) return view;
    return nil;
}

static BOOL DTIsWideLogoImage(UIImage *image) {
    CGFloat w = image.size.width, h = image.size.height;
    return w >= 36 && w <= 190 && h >= 10 && h <= 55 && w / h >= 2.2 && w / h <= 6.5;
}

static BOOL DTIsNativeTitle(NSString *value) {
    if (![value isKindOfClass:NSString.class]) return NO;
    NSString *title = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString;
    return [title isEqualToString:@"youtube"] || [title isEqualToString:@"youtube premium"];
}

static UIView *DTLiveCustomTitle(UIView *header) {
    // At a warm data restore, the native setter may have run before the
    // hook was installed. Recover the live slot, never a global cached view.
    SEL selector = NSSelectorFromString(@"customTitleView");
    if ([header respondsToSelector:selector]) {
        id current = ((id (*)(id, SEL))objc_msgSend)(header, selector);
        if ([current isKindOfClass:UIView.class]) return current;
    }
    Ivar ivar = class_getInstanceVariable(DTHeaderClass, "_customTitleView");
    const char *encoding = ivar ? ivar_getTypeEncoding(ivar) : NULL;
    if (encoding && encoding[0] == '@') {
        id current = object_getIvar(header, ivar);
        if ([current isKindOfClass:UIView.class]) return current;
    }
    return objc_getAssociatedObject(header, &DTCustomTitleKey);
}

static BOOL DTInCustomTitle(UIView *view, UIView *header) {
    UIView *slot = DTLiveCustomTitle(header);
    if (!slot) return NO;
    for (UIView *node = view; node && node != header; node = node.superview)
        if (node == slot) return YES;
    return NO;
}

static BOOL DTMatchesAnonymousTitle(UIImage *image) {
    NSNumber *cached = objc_getAssociatedObject(image, &DTVisualKey);
    if (cached) return cached.boolValue;
    CGImageRef source = image.CGImage;
    if (!source) return NO;
    enum { width = 96, height = 24 };
    unsigned char rgba[width * height * 4] = {0};
    CGColorSpaceRef colors = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(rgba, width, height, 8, width * 4, colors,
        (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(colors);
    if (!context) return NO;
    CGContextDrawImage(context, CGRectMake(0, 0, width, height), source);
    CGContextRelease(context);
    BOOL matches = DTLooksLikePlayWordmark(rgba, width, height);
    objc_setAssociatedObject(image, &DTVisualKey, @(matches), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return matches;
}

static BOOL DTHasLogoIdentity(UIImageView *view, UIImage *image, UIView *header) {
    if ([objc_getAssociatedObject(image, &DTResourceKey) boolValue] || DTIsWordmark(image.description.UTF8String)) return YES;
    NSString *identifier = view.accessibilityIdentifier.lowercaseString;
    if (DTIsLogoAsset(identifier.UTF8String) || [identifier isEqualToString:@"youtube_wordmark"]) return YES;
    if (DTIsNativeTitle(view.accessibilityLabel)) return YES;
    if ([objc_getAssociatedObject(view, &DTSlotKey) boolValue]) return YES;
    if (DTInCustomTitle(view, header) && DTMatchesAnonymousTitle(image)) return YES;
    // Some refreshed Home headers wrap a pre-rendered (unnamed) logo in a
    // logo/wordmark-specific view. Never infer identity from size alone.
    CGRect position = [view convertRect:view.bounds toView:header];
    if (CGRectIsEmpty(position) || header.bounds.size.width < 80 ||
        CGRectGetMidX(position) >= header.bounds.size.width * 0.45) return NO;
    for (UIView *node = view; node && node != header; node = node.superview) {
        NSString *name = NSStringFromClass(node.class).lowercaseString;
        if ([name containsString:@"wordmark"] || [name containsString:@"youtubelogo"]) return YES;
    }
    return NO;
}

static UIImage *DTReplacement(UIImageView *view, UIImage *image, UIView *header) {
    if (!header || !image || !DTIsWideLogoImage(image)) return nil;
    BOOL dark = header.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    NSNumber *renderStyle = objc_getAssociatedObject(image, &DTReplacementKey);
    if (renderStyle && renderStyle.boolValue == dark) return nil;
    if (!renderStyle && !DTHasLogoIdentity(view, image, header)) return nil;
    UIImage *replacement = DTDrawWordmark(image, dark);
    if (!replacement) return nil;
    objc_setAssociatedObject(view, &DTSlotKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(replacement, &DTReplacementKey, @(dark), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    view.accessibilityLabel = DTWordmark;
    return replacement;
}

static void DTSetImage(UIImageView *view, SEL cmd, UIImage *image) {
    if (!NSThread.isMainThread) { DTOriginalSetImage(view, cmd, image); return; }
    UIView *header = DTFindHeader(view);
    DTOriginalSetImage(view, cmd, DTReplacement(view, image, header) ?: image);
}

static void DTUpdateHeader(UIView *view, UIView *header) {
    if ([view isKindOfClass:UIImageView.class]) {
        UIImageView *imageView = (UIImageView *)view;
        UIImage *replacement = DTReplacement(imageView, imageView.image, header);
        if (replacement) DTOriginalSetImage(imageView, @selector(setImage:), replacement);
    } else if ([view isKindOfClass:UILabel.class] && DTInCustomTitle(view, header)) {
        UILabel *label = (UILabel *)view;
        if (DTIsNativeTitle(label.text)) {
            NSDictionary *attributes = label.attributedText.length
                ? [label.attributedText attributesAtIndex:0 effectiveRange:NULL] : nil;
            if (attributes)
                label.attributedText = [[NSAttributedString alloc] initWithString:DTWordmark attributes:attributes];
            else
                label.text = DTWordmark;
            label.accessibilityLabel = DTWordmark;
        }
    }
    for (UIView *child in view.subviews) DTUpdateHeader(child, header);
}

static void DTSetCustomTitle(UIView *header, SEL cmd, UIView *title) {
    if (NSThread.isMainThread)
        objc_setAssociatedObject(header, &DTCustomTitleKey, title, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DTOriginalSetCustomTitle(header, cmd, title);
    if (title && NSThread.isMainThread) DTUpdateHeader(title, header);
}

static void DTSetTitle(UIView *header, SEL cmd, NSString *title) {
    DTOriginalSetTitle(header, cmd, DTIsNativeTitle(title) ? DTWordmark : title);
}

static void DTLayout(UIView *header, SEL cmd) {
    DTOriginalLayout(header, cmd);
    [DTHeaders addObject:header];
    DTUpdateHeader(header, header);
}

static void DTDidMove(UIView *header, SEL cmd) {
    DTOriginalDidMove(header, cmd);
    if (header.window) {
        [DTHeaders addObject:header];
        DTUpdateHeader(header, header);
    }
}

static IMP DTSwap(Class cls, SEL selector, IMP replacement) {
    Method method = class_getInstanceMethod(cls, selector);
    if (!method) return NULL;
    IMP original = method_getImplementation(method);
    const char *encoding = method_getTypeEncoding(method);
    if (!class_addMethod(cls, selector, replacement, encoding))
        class_replaceMethod(cls, selector, replacement, encoding);
    return original;
}

static void DTInstallOnMain(void) {
    if (DTHeaderClass) return;
    Class header = NSClassFromString(@"YTHeaderView");
    if (!header || ![header isSubclassOfClass:UIView.class]) return;
    DTHeaderClass = header;
    DTHeaders = [NSHashTable weakObjectsHashTable];
    Class imageMeta = object_getClass(UIImage.class);
    DTOriginalNamedImage = (UIImage *(*)(id, SEL, NSString *))DTSwap(imageMeta, @selector(imageNamed:), (IMP)DTNamedImage);
    DTOriginalBundleImage = (UIImage *(*)(id, SEL, NSString *, NSBundle *, UITraitCollection *))DTSwap(
        imageMeta, @selector(imageNamed:inBundle:compatibleWithTraitCollection:), (IMP)DTBundleImage);
    DTOriginalSetImage = (void (*)(UIImageView *, SEL, UIImage *))DTSwap(UIImageView.class, @selector(setImage:), (IMP)DTSetImage);
    if (!DTOriginalSetImage) return;
    DTOriginalLayout = (void (*)(UIView *, SEL))DTSwap(DTHeaderClass, @selector(layoutSubviews), (IMP)DTLayout);
    DTOriginalDidMove = (void (*)(UIView *, SEL))DTSwap(DTHeaderClass, @selector(didMoveToWindow), (IMP)DTDidMove);
    DTOriginalSetCustomTitle = (void (*)(UIView *, SEL, UIView *))DTSwap(
        DTHeaderClass, NSSelectorFromString(@"setCustomTitleView:"), (IMP)DTSetCustomTitle);
    DTOriginalSetTitle = (void (*)(UIView *, SEL, NSString *))DTSwap(
        DTHeaderClass, NSSelectorFromString(@"setTitle:"), (IMP)DTSetTitle);
#if TARGET_OS_SIMULATOR
    NSLog(@"HartzTube fixture hooks: native slot=%d text=%d", DTOriginalSetCustomTitle != NULL, DTOriginalSetTitle != NULL);
#endif
}

__attribute__((constructor))
static void DTInstall(void) {
    // Do not miss synchronous header setup on subsequent launches. If the
    // host's framework is not loaded yet, retry on the main queue/activation.
    if (NSThread.isMainThread) DTInstallOnMain();
    dispatch_async(dispatch_get_main_queue(), ^{
        DTInstallOnMain();
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                DTInstallOnMain();
                for (UIView *header in DTHeaders.allObjects)
                    if (header.window) DTUpdateHeader(header, header);
            }];
    });
}
