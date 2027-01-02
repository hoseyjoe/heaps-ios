// The natives behind haxe.ui.backend.ios.Device.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include "window.h"
#include <hl.h>

// @:hlNative("haxeui", "device_model"): "iPhone", "iPad" or "iPod touch", zero-terminated UTF-16.
vbyte *haxeui_device_model(void) {
    @autoreleasepool {
        const char *model = UIDevice.currentDevice.model.UTF8String;
        return (vbyte *)hl_to_utf16(model ? model : "");
    }
}

static UIStatusBarStyle status_bar_style = UIStatusBarStyleDefault;
static UIStatusBarStyle preferred_status_bar_style(id self, SEL _cmd) { return status_bar_style; }

// @:hlNative("haxeui", "status_bar_light"): white text in the status bar, or black. iOS asks the window's
// view controller, which is SDL's and does not answer: its class is given the method the first time.
void haxeui_status_bar_light(bool light) {
    @autoreleasepool {
        UIViewController *vc = heaps_ios_window().rootViewController;
        if (!vc) return;
        status_bar_style = light ? UIStatusBarStyleLightContent : UIStatusBarStyleDarkContent;
        Method inherited = class_getInstanceMethod([UIViewController class], @selector(preferredStatusBarStyle));
        class_addMethod([vc class], @selector(preferredStatusBarStyle), (IMP)preferred_status_bar_style, method_getTypeEncoding(inherited));
        [vc setNeedsStatusBarAppearanceUpdate];
    }
}
