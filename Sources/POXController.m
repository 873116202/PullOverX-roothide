//
//  POXController.m
//

#import "POXController.h"
#import "POXRuntime.h"
#import "POXPreferences.h"
#import "POXWindow.h"
#import "POXHandle.h"
#import "POXQuickSwitch.h"
#import "POXSceneHost.h"
#import "POXAppList.h"

@interface POXController () <POXHandleDelegate, POXQuickSwitchDelegate>
@property (nonatomic, strong) POXWindow *window;
@property (nonatomic, strong) POXHandle *handle;
@property (nonatomic, strong) POXQuickSwitch *quickSwitch;
@property (nonatomic, strong) NSString *currentBundleID;
@property (nonatomic, strong) NSString *requester;
@property (nonatomic, assign) BOOL initialized;
@property (nonatomic, assign) BOOL quickSwitchVisible;
@property (nonatomic, assign) BOOL keyboardVisible;
@property (nonatomic, assign) UIInterfaceOrientation lastOrientation;
@end

@implementation POXController
POXSingletonImpl(POXController)

- (instancetype)init {
    if (self = [super init]) {
        _requester = @"com.tsangbaby.pulloverx.roothide.host";
        _window = [POXWindow shared];
        _handle = [POXHandle shared];
        _quickSwitch = [POXQuickSwitch shared];
        _handle.delegate = self;
        _quickSwitch.delegate = self;
    }
    return self;
}

#pragma mark - 初始化

- (void)initializeIfNeeded {
    if (self.initialized) return;
    if (![POXPreferences shared].enabled) return;
    self.initialized = YES;
    self.lastOrientation = [UIApplication sharedApplication].statusBarOrientation;

    // 把窗口和把手挂到 SpringBoard 的 keyWindow 上
    UIWindow *sbWindow = [self springBoardWindow];
    if (!sbWindow) {
        POXLog(@"未找到 SpringBoard window，延迟初始化");
        return;
    }
    [sbWindow addSubview:self.window];
    [sbWindow addSubview:self.handle];
    [self.handle setIcon:[[POXAppList shared] iconForBundleID:self.currentBundleID]];
    [self.handle refreshAppearance];
    [self.handle scheduleAutoNub];

    // 监听键盘
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(onKeyboardWillShow:) name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(onKeyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];
    // 监听设置变更
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge const void *)self, POXPrefsChangedCallback,
        (__bridge CFStringRef)POXPrefsChangedNote, NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately);

    POXLog(@"初始化完成 iOS %.1f", POXIOSVersion());
}

static void POXPrefsChangedCallback(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef u) {
    (void)c; (void)n; (void)obj; (void)u;
    POXController *self = (__bridge POXController *)o;
    [self preferencesChanged];
}

- (UIWindow *)springBoardWindow {
    UIApplication *app = [UIApplication sharedApplication];
    if ([app isKindOfClass:NSClassFromString(@"SpringBoard")]) {
        return app.keyWindow ?: app.windows.firstObject;
    }
    return nil;
}

#pragma mark - 生命周期

- (void)applicationDidBecomeActive {
    if (![POXPreferences shared].enabled) {
        [self.window hideAnimated:NO];
        return;
    }
    // 应用回到前台：恢复把手外观并重新调度自动收起
    [self.handle refreshAppearance];
    [self.handle cancelAutoNub];
    [self.handle scheduleAutoNub];
}

- (void)applicationDidEnterBackground {
    [self closeWindow];
}

#pragma mark - 方向

- (void)interfaceOrientationChanged:(UIInterfaceOrientation)orientation {
    self.lastOrientation = orientation;
    POXPreferences *prefs = [POXPreferences shared];

    if (prefs.hideInLandscape && UIInterfaceOrientationIsLandscape(orientation)) {
        [self closeWindow];
        self.handle.hidden = YES;
    } else {
        self.handle.hidden = NO;
    }
    [self.window applyCornerRadiusForOrientation:orientation];
    [self.window layoutIfNeeded];
}

#pragma mark - 键盘

- (void)onKeyboardWillShow:(NSNotification *)note {
    CGRect f = [note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    [self keyboardWillShowWithFrame:f];
}
- (void)onKeyboardWillHide:(NSNotification *)note {
    (void)note;
    [self keyboardWillHide];
}
- (void)keyboardWillShowWithFrame:(CGRect)frame {
    self.keyboardVisible = YES;
    [self.handle avoidKeyboardWithFrame:frame];
}
- (void)keyboardWillHide {
    self.keyboardVisible = NO;
    [self.handle restoreFromKeyboardAvoidance];
}

- (void)setHandleHiddenForScreenshot:(BOOL)hidden {
    if ([POXPreferences shared].hideOnScreenshot) {
        self.handle.hidden = hidden;
    }
}

#pragma mark - POXHandleDelegate

- (void)handle:(POXHandle *)handle didTriggerAction:(POXHandleAction)action {
    switch (action) {
        case POXHandleActionToggle:
            [self toggleWindow];
            break;
        case POXHandleActionQuickSwitch:
            [self showQuickSwitch];
            break;
        case POXHandleActionDoubleTap:
            [self handleDoubleTap];
            break;
        case POXHandleActionPan:
            // 拖动仅更新把手位置，无额外动作
            break;
    }
}

- (void)handle:(POXHandle *)handle quickSwitchMovedToPoint:(CGPoint)point {
    if (!self.quickSwitchVisible) return;
    [self.quickSwitch updateSelectionAtPoint:point];
}

- (void)handle:(POXHandle *)handle quickSwitchEndedAtPoint:(CGPoint)point {
    if (!self.quickSwitchVisible) return;
    [self.quickSwitch finishAtPoint:point];
}

#pragma mark - 双击分支（方向相关）

- (void)handleDoubleTap {
    POXWindow *win = self.window;
    if (!win.isVisible) return;

    UIInterfaceOrientation o = self.lastOrientation;
    BOOL landscape = UIInterfaceOrientationIsLandscape(o);
    POXPreferences *prefs = [POXPreferences shared];

    // 按说明书：先判断方向/键盘，再决定双击分支
    if (!landscape) {
        // 竖屏双击：当前托管 App 交给系统全屏打开
        [self openCurrentAppFullScreen];
    } else if (landscape && self.keyboardVisible && prefs.enlargeLandscapeKeyboard) {
        // 主屏横屏 + 有键盘 + 放大开关：整张窗口 UI 放大
        [self toggleEnlargedUI];
    } else if (landscape && !self.keyboardVisible && !self.quickSwitchVisible) {
        // 双横屏且无键盘：优先进入/退出浮动窗口
        [self toggleFloatingWindow];
    }
}

- (void)toggleFloatingWindow {
    POXSetAssoc(self.window, @"floating", POXGetAssoc(self.window, @"floating") ? nil : @(YES));
    BOOL floating = POXGetAssoc(self.window, @"floating") != nil;
    CGRect s = [UIScreen mainScreen].bounds;
    if (floating) {
        CGSize fs = CGSizeMake(s.size.width * 0.5, s.size.height * 0.5);
        [UIView animateWithDuration:0.25 animations:^{
            self.window.cardView.frame = CGRectMake((s.size.width - fs.width) / 2,
                                                    (s.size.height - fs.height) / 2,
                                                    fs.width, fs.height);
            self.window.contentView.frame = self.window.cardView.bounds;
        }];
    } else {
        [self.window layoutCardForCurrentOrientation];
    }
}

- (void)toggleEnlargedUI {
    POXSetAssoc(self.window, @"enlarged", POXGetAssoc(self.window, @"enlarged") ? nil : @(YES));
    [self.window layoutCardForCurrentOrientation];
}

- (void)openCurrentAppFullScreen {
    if (!self.currentBundleID) return;
    [self closeWindow];
    [[POXAppList shared] launchApplication:self.currentBundleID];
}

#pragma mark - 窗口开关 / 切换

- (void)toggleWindow {
    if (self.window.isVisible) {
        [self closeWindow];
    } else {
        if (self.currentBundleID) {
            [self openWindowForBundleID:self.currentBundleID];
        } else {
            [self showQuickSwitch];
        }
    }
}

- (void)openWindowForBundleID:(NSString *)bundleID {
    if (!bundleID.length) return;
    self.currentBundleID = bundleID;

    // 先启动/激活 App，拿到 scene 后再托管
    [[POXAppList shared] launchApplication:bundleID];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIView *hostView = [[POXSceneHost shared] startHostingBundleID:bundleID requester:self.requester];
        if (hostView) {
            for (UIView *v in self.window.contentView.subviews) [v removeFromSuperview];
            [self.window.contentView addSubview:hostView];
            hostView.frame = self.window.contentView.bounds;
            [[POXSceneHost shared] setBackgrounded:YES forBundleID:bundleID];
            [self.window showAnimated:YES];
            [self.handle setIcon:[[POXAppList shared] iconForBundleID:bundleID]];
            [self.handle setActivationGuardArmed:YES];
            [self.handle cancelAutoNub];
        } else {
            POXLog(@"托管失败，仍显示空卡片: %@", bundleID);
            [self.window showAnimated:YES];
        }
    });
}

- (void)closeWindow {
    if (self.currentBundleID) {
        [[POXSceneHost shared] stopHostingBundleID:self.currentBundleID requester:self.requester];
    }
    [self.window hideAnimated:YES];
    [self.handle setActivationGuardArmed:YES];
    [self.handle scheduleAutoNub];
}

#pragma mark - QuickSwitch

- (void)showQuickSwitch {
    // 浮动状态禁用长按，先恢复
    if (POXGetAssoc(self.window, @"floating")) {
        [self toggleFloatingWindow];
    }
    self.quickSwitchVisible = YES;
    [self.quickSwitch showInView:[self springBoardWindow] ?: self.window];
}

- (void)quickSwitch:(POXQuickSwitch *)qs didSelectBundleID:(NSString *)bundleID {
    self.quickSwitchVisible = NO;
    [self openWindowForBundleID:bundleID];
}

- (void)quickSwitch:(POXQuickSwitch *)qs didRequestFullScreenForBundleID:(NSString *)bundleID {
    self.quickSwitchVisible = NO;
    [self closeWindow];
    [[POXAppList shared] launchApplication:bundleID];
}

- (void)quickSwitchDidDismiss:(POXQuickSwitch *)qs {
    self.quickSwitchVisible = NO;
}

#pragma mark - 外部路由

- (BOOL)routeExternalURL:(NSURL *)url sourceApplication:(NSString *)sourceBundleID {
    POXPreferences *prefs = [POXPreferences shared];
    if (!prefs.enabled || !prefs.externalURL) return NO;   // 未开启则原生打开
    if (sourceBundleID && [prefs.excludedApps containsObject:sourceBundleID]) return NO;

    NSString *host = url.host.lowercaseString;
    for (NSString *domain in prefs.excludedDomains) {
        if ([host isEqualToString:domain.lowercaseString] ||
            [host hasSuffix:[@"." stringByAppendingString:domain.lowercaseString]]) return NO;
    }

    // 从 URL scheme 推断目标 App（如 https -> Safari）
    NSString *target = nil;
    if ([url.scheme isEqualToString:@"https"] || [url.scheme isEqualToString:@"http"]) {
        target = @"com.apple.mobilesafari";
    } else {
        target = url.scheme; // 自定义 scheme 通常等于目标 App 的 URL Scheme 标识
    }
    if (!target.length || [[POXAppList shared] isSystemApplication:target]) return NO;

    [self openWindowForBundleID:target];
    return YES;
}

- (BOOL)routeNotificationForBundleID:(NSString *)bundleID {
    POXPreferences *prefs = [POXPreferences shared];
    if (!prefs.enabled || !prefs.notificationRouting) return NO;
    if (bundleID && [prefs.excludedApps containsObject:bundleID]) return NO;
    if ([[POXAppList shared] isSystemApplication:bundleID]) return NO;
    [self openWindowForBundleID:bundleID];
    return YES;
}

#pragma mark - 设置变更

- (void)preferencesChanged {
    [[POXPreferences shared] reload];
    POXPreferences *prefs = [POXPreferences shared];
    if (!prefs.enabled) {
        [self closeWindow];
        self.handle.hidden = YES;
    } else {
        self.handle.hidden = NO;
        [self.handle refreshAppearance];
        [self.window applyCornerRadiusForOrientation:self.lastOrientation];
    }
}

@end
