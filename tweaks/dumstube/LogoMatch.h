#ifndef DUMSTUBE_LOGO_MATCH_H
#define DUMSTUBE_LOGO_MATCH_H
#include <stdbool.h>
#include <string.h>

static inline bool DTIsWordmark(const char *description) {
    return description && (
        strstr(description, "Resources: youtube_logo)") ||
        strstr(description, "Resources: youtube_logo_dark)") ||
        strstr(description, "Resources: youtube_premium_logo)") ||
        strstr(description, "Resources: youtube_premium_logo_white)"));
}
#endif
