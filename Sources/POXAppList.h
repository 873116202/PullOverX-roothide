//
//  POXAppList.h
//  应用列表 / 图标 / 启动 —— 全部通过运行时访问私有 API，兼容 iOS 15-18。
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface POXAppList : NSObject
+ (instancetype)shared;

// 所有可启动应用，返回 @[ @{@"id":bundleID, @"name":displayName}, ... ]
- (NSArray<NSDictionary *> *)allApplications;

// 最近应用 bundleID 列表（尽量按最近使用排序）
- (NSArray<NSString *> *)recentBundleIDs;

// QuickSwitch 的数据源：按设置返回 Recent 或 Favorite，并过滤当前前台应用
- (NSArray<NSString *> *)quickSwitchSources;

// 图标（尽力而为，失败返回 nil）
- (UIImage *)iconForBundleID:(NSString *)bundleID;

// 名称
- (NSString *)nameForBundleID:(NSString *)bundleID;

// 启动 / 激活应用
- (BOOL)launchApplication:(NSString *)bundleID;

// 判断 bundleID 是否为系统/敏感应用（这类链接保持原生打开）
- (BOOL)isSystemApplication:(NSString *)bundleID;

@end
