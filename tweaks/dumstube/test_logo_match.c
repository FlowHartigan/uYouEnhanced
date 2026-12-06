#include "LogoMatch.h"
#include <assert.h>

int main(void) {
    assert(DTIsWordmark("<UIImage Resources: youtube_logo) @3x>"));
    assert(DTIsWordmark("<UIImage Resources: youtube_logo_dark) @3x>"));
    assert(DTIsWordmark("<UIImage Resources: youtube_premium_logo) @3x>"));
    assert(DTIsWordmark("<UIImage Resources: youtube_premium_logo_white) @3x>"));
    assert(!DTIsWordmark("<UIImage Resources: youtube_logo_badge)>"));
    assert(!DTIsWordmark("<UIImage Resources: shorts_logo)>"));
    assert(!DTIsWordmark("<UIImage Resources: youtube_logo_dark_alt)>"));
    assert(!DTIsWordmark(""));
    assert(!DTIsWordmark(NULL));
}
