// Between the launch screen and the app's first frame iOS shows SDL's windows, which have no colour of
// their own: that was a white moment, or a black one in Dark Mode. They get the launch screen's colour
// (launchcolor=), before they are seen.
#import <UIKit/UIKit.h>

// Before main, as SDL has a window up by the time it calls the app's.
__attribute__((constructor)) static void watch_windows(void) {
    @autoreleasepool {
        [NSNotificationCenter.defaultCenter addObserverForName:UIWindowDidBecomeVisibleNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            UIWindow *window = n.object;
            // Only a plain one, as SDL's are. The keyboard, the menus and the alerts are in windows of iOS's
            // own classes, over the app's, and would hide it.
            if (![window isMemberOfClass:[UIWindow class]] || window.backgroundColor) return;
            NSString *name = NSBundle.mainBundle.infoDictionary[@"UILaunchScreen"][@"UIColorName"];
            if (name) window.backgroundColor = [UIColor colorNamed:name];
        }];
    }
}
