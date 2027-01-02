// iOS takes the launch screen away while the app is still starting, before SDL has made its window, and
// then shows what is there: nothing, which is black. So there is a window from the start, in the launch
// screen's colour (launchcolor=). It lies under SDL's, and stays: that one is empty at first, so this one
// is seen through it, and covers it once its OpenGL view is there.
#import <UIKit/UIKit.h>

static UIWindow *launch_window;

// Before main: iOS connects the scene before SDL calls the app's.
__attribute__((constructor)) static void watch_scene(void) {
    @autoreleasepool {
        [NSNotificationCenter.defaultCenter addObserverForName:UISceneWillConnectNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            NSString *name = NSBundle.mainBundle.infoDictionary[@"UILaunchScreen"][@"UIColorName"];
            if (launch_window || !name || ![n.object isKindOfClass:[UIWindowScene class]]) return;
            UIWindowScene *scene = n.object;
            // the keyboard's is one too, and comes while SDL makes its window
            if (![scene.session.role isEqualToString:UIWindowSceneSessionRoleApplication]) return;
            launch_window = [[UIWindow alloc] initWithWindowScene:scene];
            launch_window.windowLevel = UIWindowLevelNormal - 1;
            launch_window.backgroundColor = [UIColor colorNamed:name];
            launch_window.rootViewController = [[UIViewController alloc] init];
            launch_window.userInteractionEnabled = NO;
            launch_window.hidden = NO;  // and not the key window, which SDL's is to be
        }];
    }
}
