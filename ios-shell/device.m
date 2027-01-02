// The native behind haxe.ui.backend.ios.Device.
#import <UIKit/UIKit.h>
#include <hl.h>

// @:hlNative("haxeui", "device_model"): "iPhone", "iPad" or "iPod touch", zero-terminated UTF-16.
vbyte *haxeui_device_model(void) {
    @autoreleasepool {
        const char *model = UIDevice.currentDevice.model.UTF8String;
        return (vbyte *)hl_to_utf16(model ? model : "");
    }
}
