//
//  POXHandle.h
//  侧边把手：轻点开/关、长按 QuickSwitch、双击方向动作、拖动移位。
//

#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, POXHandleAction) {
    POXHandleActionToggle,        // 轻点：开关窗口
    POXHandleActionQuickSwitch,   // 长按：唤出 QuickSwitch
    POXHandleActionDoubleTap,     // 双击：方向相关高级动作
    POXHandleActionPan,           // 拖动
};

@class POXHandle;

@protocol POXHandleDelegate <NSObject>
- (void)handle:(POXHandle *)handle didTriggerAction:(POXHandleAction)action;
// 长按 QuickSwitch 过程中手指位置（用于选中/翻页）
- (void)handle:(POXHandle *)handle quickSwitchMovedToPoint:(CGPoint)point;
- (void)handle:(POXHandle *)handle quickSwitchEndedAtPoint:(CGPoint)point;
@end

@interface POXHandle : UIView
+ (instancetype)shared;
@property (nonatomic, weak) id<POXHandleDelegate> delegate;

// 当前把手的纵向中心位置（相对屏幕）
@property (nonatomic, assign) CGFloat trackCenterY;

// 是否处于「半隐藏」收起态
@property (nonatomic, assign) BOOL nubbed;

// 刷新外观（大小/左右手/双侧/半隐藏比例）
- (void)refreshAppearance;
- (void)setIcon:(UIImage *)icon;

// 设置防误触首击状态
- (void)setActivationGuardArmed:(BOOL)armed;

// 键盘避让：把手是否发生实际重叠并移动
- (void)avoidKeyboardWithFrame:(CGRect)keyboardFrame;
- (void)restoreFromKeyboardAvoidance;

// 自动收起调度
- (void)scheduleAutoNub;
- (void)cancelAutoNub;
@end
