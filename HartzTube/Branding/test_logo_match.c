#include "LogoMatch.h"
#include <assert.h>

static unsigned char pixels[96 * 24 * 4];

static void rect(int x0, int y0, int x1, int y1, unsigned char r, unsigned char g, unsigned char b) {
    for (int y = y0; y < y1; ++y) {
        for (int x = x0; x < x1; ++x) {
            unsigned char *p = pixels + (y * 96 + x) * 4;
            p[0] = r; p[1] = g; p[2] = b; p[3] = 255;
        }
    }
}

int main(void) {
    assert(DTIsWordmark("<UIImage Resources: youtube_logo) @3x>"));
    assert(DTIsWordmark("<UIImage Resources: youtube_logo_dark) @3x>"));
    assert(DTIsWordmark("<UIImage Resources: youtube_premium_logo) @3x>"));
    assert(DTIsWordmark("<UIImage Resources: youtube_premium_logo_white) @3x>"));
    assert(!DTIsWordmark("<UIImage Resources: youtube_logo_badge)>"));
    assert(!DTIsWordmark("<UIImage Resources: shorts_logo)>"));
    assert(!DTIsWordmark("<UIImage Resources: youtube_logo_dark_alt)>"));
    assert(DTIsWordmark("<UIImage Resources: youtube_logo_light.png) @2x>"));
    assert(DTIsWordmark("<UIImage Resources: youtube_premium_logo_dark, renderingMode=original>"));
    assert(DTIsLogoAsset("youtube_logo_dark"));
    assert(!DTIsLogoAsset("youtube_logo_badge"));
    assert(!DTIsWordmark("https://example.invalid/youtube_logo.png"));
    assert(!DTIsWordmark(""));
    assert(!DTIsWordmark(NULL));

    assert(!DTLooksLikePlayWordmark(pixels, 96, 24));
    rect(1, 4, 25, 20, 230, 15, 25);
    rect(31, 7, 77, 17, 15, 15, 15);
    assert(!DTLooksLikePlayWordmark(pixels, 96, 24)); // no play glyph
    rect(10, 9, 15, 15, 250, 250, 250);
    assert(DTLooksLikePlayWordmark(pixels, 96, 24));
    rect(31, 7, 77, 17, 230, 15, 25);
    assert(!DTLooksLikePlayWordmark(pixels, 96, 24)); // colorful content
    memset(pixels, 0, sizeof pixels);
    rect(1, 4, 25, 20, 230, 15, 25);
    rect(10, 9, 15, 15, 250, 250, 250);
    assert(!DTLooksLikePlayWordmark(pixels, 96, 24)); // play icon without text
}
