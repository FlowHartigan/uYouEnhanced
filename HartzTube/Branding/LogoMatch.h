#ifndef DUMSTUBE_LOGO_MATCH_H
#define DUMSTUBE_LOGO_MATCH_H
#include <stdbool.h>
#include <stddef.h>
#include <string.h>

static inline bool DTIsLogoAsset(const char *name) {
    if (!name) return false;
    static const char *const logos[] = {
        "youtube_logo", "youtube_logo_dark", "youtube_logo_light",
        "youtube_logo_black", "youtube_logo_white", "youtube_premium_logo",
        "youtube_premium_logo_dark", "youtube_premium_logo_light",
        "youtube_premium_logo_black", "youtube_premium_logo_white",
    };
    for (size_t i = 0; i < sizeof logos / sizeof *logos; i++)
        if (!strcmp(name, logos[i])) return true;
    return false;
}

static inline bool DTIsWordmark(const char *description) {
    if (!description) return false;
    const char *name = strstr(description, "Resources: ");
    if (!name) return false;
    name += strlen("Resources: ");
    size_t n = strcspn(name, ")> ,");
    char token[64];
    if (n == 0 || n >= sizeof token) return false;
    memcpy(token, name, n);
    token[n] = '\0';
    if (n > 4 && !strcmp(token + n - 4, ".png")) token[n - 4] = '\0';
    return DTIsLogoAsset(token);
}

// Pixel fallback is used only inside the native custom title slot. A red badge
// must have a white play-shaped island and adjacent monochrome wordmark ink.
static inline bool DTLooksLikePlayWordmark(const unsigned char *rgba, int width, int height) {
    int minX = width, minY = height, maxX = -1, maxY = -1, reds = 0;
    for (int y = 0; y < height; ++y) {
        for (int x = 0; x < width; ++x) {
            const unsigned char *p = rgba + 4 * (y * width + x);
            if (p[3] < 128 || p[0] < 145 || p[0] < p[1] + 75 || p[0] < p[2] + 65) continue;
            if (x >= width * 45 / 100) return false;
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
            ++reds;
        }
    }
    int w = maxX - minX + 1, h = maxY - minY + 1;
    if (maxX < 0 || w < width / 8 || h < height / 3 || minX > width / 5 ||
        w * 10 < h * 9 || w * 10 > h * 28 || reds < w * h / 3) return false;
    int white = 0, darkInk = 0, lightInk = 0, transparent = 0;
    for (int y = minY; y <= maxY; ++y) {
        for (int x = minX + w / 4; x < minX + w * 4 / 5; ++x) {
            const unsigned char *p = rgba + 4 * (y * width + x);
            if (y >= minY + h / 4 && y <= maxY - h / 4 &&
                p[3] > 170 && p[0] > 180 && p[1] > 180 && p[2] > 180) ++white;
        }
        for (int x = maxX + 3; x < width; ++x) {
            const unsigned char *p = rgba + 4 * (y * width + x);
            if (p[3] < 64) { ++transparent; continue; }
            if (p[3] < 160) continue;
            if (p[0] < 85 && p[1] < 85 && p[2] < 85) ++darkInk;
            if (p[0] > 165 && p[1] > 165 && p[2] > 165) ++lightInk;
        }
    }
    return white >= 5 && (darkInk >= 12 || lightInk >= 12) &&
           (transparent >= 12 || (darkInk >= 12 && lightInk >= 12));
}
#endif
