// The app's one window, as UIKit has it, or nil before SDL has made it.
#import <UIKit/UIKit.h>
#include <SDL3/SDL.h>

static inline UIWindow *heaps_ios_window(void) {
    UIWindow *window = nil;
    int count = 0;
    SDL_Window **windows = SDL_GetWindows(&count);
    if (windows) {
        if (count > 0) window = (__bridge UIWindow *)SDL_GetPointerProperty(SDL_GetWindowProperties(windows[0]), SDL_PROP_WINDOW_UIKIT_WINDOW_POINTER, NULL);
        SDL_free(windows);
    }
    return window;
}
