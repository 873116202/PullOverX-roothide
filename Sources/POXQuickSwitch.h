//
//  POXQuickSwitch.h
//  QuickSwitch 面板：长按把手后出现的应用网格，移动手指选图标后松手切换。
//

#import <UIKit/UIKit.h>

@class POXQuickSwitch;

@protocol POXQuickSwitchDelegate <NSObject>
// 选中了某个 App（在图标上松手）——在窗口内打开
- (void)quickSwitch:(POXQuickSwitch *)qs didSelectBundleID:(NSString *)bundleID;
// 拖拽到「全屏打开区」松手——系统原生全屏打开
- (void)quickSwitch:(POXQuickSwitch *)qs didRequestFullScreenForBundleID:(NSString *)bundleID;
- (void)quickSwitchDidDismiss:(POXQuickSwitch *)qs;
@end

@interface POXQuickSwitch : UIView
+ (instancetype)shared;
@property (nonatomic, weak) id<POXQuickSwitchDelegate> delegate;

// 当前数据源（bundleID 列表）
@property (nonatomic, strong) NSArray<NSString *> *items;

// 在指定视图中显示面板
- (void)showInView:(UIView *)view;
- (void)dismiss;

// 外部（把手长按移动）驱动选中与落点
- (void)updateSelectionAtPoint:(CGPoint)point;   // point 在 view 坐标系
- (void)finishAtPoint:(CGPoint)point;

@end
