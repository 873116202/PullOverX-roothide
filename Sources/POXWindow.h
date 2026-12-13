//
//  POXWindow.h
//  PullOver 悬浮窗口：叠加在 SpringBoard 之上的独立 UIWindow。
//

#import <UIKit/UIKit.h>

@interface POXWindow : UIWindow
+ (instancetype)shared;

// 内容区（放被托管 App 的 host view）
@property (nonatomic, strong, readonly) UIView *contentView;

// 卡片容器（负责圆角/缩放）
@property (nonatomic, strong, readonly) UIView *cardView;

// 显示 / 隐藏
- (void)showAnimated:(BOOL)animated;
- (void)hideAnimated:(BOOL)animated;
- (BOOL)isVisible;

// 根据方向更新圆角与布局
- (void)applyCornerRadiusForOrientation:(UIInterfaceOrientation)orientation;
- (void)layoutCardForCurrentOrientation;
@end
