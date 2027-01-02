// The natives behind haxe.ui.backend.ios.Keyboard.
#import <UIKit/UIKit.h>
#include "window.h"
#include <hl.h>
#include "ios_safe_area.h"

static CGRect keyboard_frame;  // where it goes, on the screen; empty while it is down
static double slide_time;

static void watch_keyboard(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        // Also when it is up already and grows, with a row of suggestions or another language's keys.
        [center addObserverForName:UIKeyboardWillChangeFrameNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            keyboard_frame = [n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
            slide_time = [n.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
        }];
        [center addObserverForName:UIKeyboardWillHideNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            keyboard_frame = CGRectZero;
            slide_time = [n.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
        }];
    });
}

// @:hlNative("haxeui", "keyboard_covers"): how many pixels of what Heaps takes for the window (the safe
// area), from its bottom, the keyboard covers once it is where it goes.
int haxeui_keyboard_covers(void) {
    watch_keyboard();
    if (CGRectIsEmpty(keyboard_frame)) return 0;
    @autoreleasepool {
        SDL_Window *sdl = heaps_ios_sdl_window();
        UIWindow *window = heaps_ios_window();
        if (!sdl || !window) return 0;
        CGRect keys = [window convertRect:keyboard_frame fromCoordinateSpace:window.screen.coordinateSpace];
        // An iPad's floating keyboard is the user's to move, and covers no edge.
        if (CGRectGetMaxY(keys) < CGRectGetMaxY(window.bounds) - 1) return 0;
        int x, y, w, h;
        hl_ios_safe_rect(sdl, &x, &y, &w, &h, NULL);
        int covers = y + h - (int)(CGRectGetMinY(keys) * SDL_GetWindowPixelDensity(sdl));
        return covers < 0 ? 0 : covers > h ? h : covers;
    }
}

// @:hlNative("haxeui", "keyboard_slide_time"): the seconds it takes to get there.
double haxeui_keyboard_slide_time(void) {
    return slide_time;
}
