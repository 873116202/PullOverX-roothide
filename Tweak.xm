//
//  Tweak.xm
//  PullOver X (roothide rebuild) — 注入入口
//
//  设计原则：
//   1. hook 点尽量选各 iOS 版本都存在的稳定方法；
//   2. 核心逻辑放在 POXController，hook 只做事件转发；
//   3. 截图/键盘/设置变更用通知兜底，避免某个私有方法失效导致整包崩溃。
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "Sources/POXRuntime.h"
#import "Sources/POXController.h"
#import "Sources/POXPreferences.h"

// ---------- 私有接口声明（仅供 Logos 匹配方法签名） ----------
@interface SpringBoard : UIApplication
- (void)applicationDidFinishLaunching:(id)arg1;
- (void)noteInterfaceOrientationChanged:(long long)arg1
                               duration:(double)arg2
                   updateMirroredDisplays:(BOOL)arg3
                                   force:(BOOL)arg4
                              logMessage:(id)arg5;
@end

@interface UIApplication (POXOpenURL)
- (BOOL)openURL:(NSURL *)url options:(NSDictionary<NSString *, id> *)options
completionHandler:(void (^ _Nullable)(BOOL success))completionHandler;
@end

// ---------- 状态 ----------
static BOOL poxInitialized = NO;

static void poxEnsureInit(void) {
    if (poxInitialized) return;
    if (![POXPreferences shared].enabled) return;
    poxInitialized = YES;
    [[POXController shared] initializeIfNeeded];
}

// 是否运行在 SpringBoard 进程
static BOOL poxIsSpringBoard(void) {
    return [UIApplication.sharedApplication isKindOfClass:NSClassFromString(@"SpringBoard")];
}

// ============================================================
// SpringBoard 启动完成 → 初始化
// ============================================================
%hook SpringBoard

- (void)applicationDidFinishLaunching:(id)arg1 {
    %orig(arg1);
    poxEnsureInit();
}

// 方向变化：转发给控制器（方法签名按老版本；新版本由通知兜底）
- (void)noteInterfaceOrientationChanged:(long long)arg1
                               duration:(double)arg2
                   updateMirroredDisplays:(BOOL)arg3
                                   force:(BOOL)arg4
                              logMessage:(id)arg5 {
    %orig(arg1, arg2, arg3, arg4, arg5);
    if (!poxInitialized) poxEnsureInit();
    UIInterfaceOrientation o = (UIInterfaceOrientation)arg1;
    [[POXController shared] interfaceOrientationChanged:o];
}

%end

// ============================================================
// 外部 URL 路由（仅在 SpringBoard 进程拦截）
// ============================================================
%hook UIApplication

- (BOOL)openURL:(NSURL *)url options:(NSDictionary *)options
completionHandler:(void (^)(BOOL))completionHandler {
    if (poxIsSpringBoard() && poxInitialized) {
        NSString *src = options[UIApplicationOpenURLOptionsSourceApplicationKey];
        if ([[POXController shared] routeExternalURL:url sourceApplication:src]) {
            if (completionHandler) completionHandler(YES);
            return YES;   // 已窗口化，阻止原生全屏打开
        }
    }
    return %orig(url, options, completionHandler);
}

%end

// ============================================================
// 构造：注册通知兜底
// ============================================================
%ctor {
    @autoreleasepool {
        POXLog(@"PullOver X loaded (iOS %.1f)", POXIOSVersion());

        // 启动通知兜底（不依赖 SpringBoard 私有方法）
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidFinishLaunchingNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            poxEnsureInit();
        }];

        // 方向变化兜底
        [[NSNotificationCenter defaultCenter] addObserverForName:UIDeviceOrientationDidChangeNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            if (!poxInitialized) return;
            UIInterfaceOrientation o = [UIApplication sharedApplication].statusBarOrientation;
            [[POXController shared] interfaceOrientationChanged:o];
        }];

        // 截图兜底：系统截图通知，隐藏把手
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationUserDidTakeScreenshotNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            if (!poxInitialized) return;
            [[POXController shared] setHandleHiddenForScreenshot:YES];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [[POXController shared] setHandleHiddenForScreenshot:NO];
            });
        }];

        // 应用生命周期
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            poxEnsureInit();
            [[POXController shared] applicationDidBecomeActive];
        }];
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            if (poxInitialized) [[POXController shared] applicationDidEnterBackground];
        }];
    }
}
