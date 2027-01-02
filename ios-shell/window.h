// The app's one window, as SDL has it and as UIKit does, or nil before SDL has made it.
#import <UIKit/UIKit.h>
#include <SDL3/SDL.h>

static inline SDL_Window *heaps_ios_sdl_window(void) {
    SDL_Window *window = NULL;
    int count = 0;
    SDL_Window **windows = SDL_GetWindows(&count);
    if (windows) {
        if (count > 0) window = windows[0];
        SDL_free(windows);
    }
    return window;
}

static inline UIWindow *heaps_ios_window(void) {
    SDL_Window *window = heaps_ios_sdl_window();
    return window ? (__bridge UIWindow *)SDL_GetPointerProperty(SDL_GetWindowProperties(window), SDL_PROP_WINDOW_UIKIT_WINDOW_POINTER, NULL) : nil;
}
