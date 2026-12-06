#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "LogoMatch.h"

static NSString *const DTWordmark = @"DumsTube";
static void (*DTOriginalLayout)(UIView *, SEL);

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

static void DTUpdateHeader(UIView *view, BOOL dark) {
    if ([view isKindOfClass:UIImageView.class]) {
        UIImageView *imageView = (UIImageView *)view;
        UIImage *source = imageView.image;
        if (DTIsWordmark(source.description.UTF8String)) {
            UIImage *replacement = DTDrawWordmark(source, dark);
            if (replacement) imageView.image = replacement;
        }
    }
    for (UIView *child in view.subviews) DTUpdateHeader(child, dark);
}

static void DTLayout(UIView *header, SEL cmd) {
    DTOriginalLayout(header, cmd);
    DTUpdateHeader(header, header.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
}

__attribute__((constructor))
static void DTInstall(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        Class header = NSClassFromString(@"YTHeaderView");
        if (!header || ![header isSubclassOfClass:UIView.class]) return;
        SEL selector = @selector(layoutSubviews);
        Method method = class_getInstanceMethod(header, selector);
        if (!method) return;
        DTOriginalLayout = (void (*)(UIView *, SEL))method_getImplementation(method);
        if (!class_addMethod(header, selector, (IMP)DTLayout, method_getTypeEncoding(method))) {
            class_replaceMethod(header, selector, (IMP)DTLayout, method_getTypeEncoding(method));
        }
    });
}
