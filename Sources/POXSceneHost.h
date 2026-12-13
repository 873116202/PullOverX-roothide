//
//  POXSceneHost.h
//  视图托管核心：把某个 App 的 scene 画面「借」出来显示到 PullOver 卡片里。
//
//  原理（iOS 15+）：
//    SBSceneManager / FBSceneManager 找到目标 scene，
//    通过 scene.hostManager 的 enableHostingForRequester: 打开图层托管，
//    再用 hostViewForRequester:enableAndOrderFront: 拿到可嵌入的 UIView。
//  不同 iOS 版本方法名有差异，这里按优先级逐个探测。
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface POXSceneHost : NSObject
+ (instancetype)shared;

// 开始托管 bundleID 对应的 App，返回可添加到卡片上的视图（失败返回 nil）
- (UIView *)startHostingBundleID:(NSString *)bundleID requester:(NSString *)requester;

// 停止托管
- (void)stopHostingBundleID:(NSString *)bundleID requester:(NSString *)requester;

// 让被托管 App 保持「后台但存活」（避免它切走后被系统挂起/杀掉）
- (void)setBackgrounded:(BOOL)backgrounded forBundleID:(NSString *)bundleID;

// 当前正在托管的 scene（调试用）
- (id)sceneForBundleID:(NSString *)bundleID;

@end
