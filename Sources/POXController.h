//
//  POXController.h
//  总控：串联窗口 / 把手 / QuickSwitch / 视图托管，实现说明书里的全部行为分支。
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface POXController : NSObject
+ (instancetype)shared;

// SpringBoard 启动完成后初始化
- (void)initializeIfNeeded;

// 生命周期
- (void)applicationDidBecomeActive;
- (void)applicationDidEnterBackground;

// 方向变化
- (void)interfaceOrientationChanged:(UIInterfaceOrientation)orientation;

// 键盘出现/消失
- (void)keyboardWillShowWithFrame:(CGRect)frame;
- (void)keyboardWillHide;

// 截图时隐藏把手
- (void)setHandleHiddenForScreenshot:(BOOL)hidden;

// 外部打开（URL / 通知）窗口化路由入口
- (BOOL)routeExternalURL:(NSURL *)url sourceApplication:(NSString *)sourceBundleID;
- (BOOL)routeNotificationForBundleID:(NSString *)bundleID;

// 重新载入设置
- (void)preferencesChanged;

// 打开/关闭/切换
- (void)openWindowForBundleID:(NSString *)bundleID;
- (void)toggleWindow;
- (void)closeWindow;
@end
