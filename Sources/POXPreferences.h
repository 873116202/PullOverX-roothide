//
//  POXPreferences.h
//  设置读取：SpringBoard 与偏好面板通过同一 plist 文件共享设置。
//  路径经 jbroot() 适配 roothide。
//

#import <Foundation/Foundation.h>

extern NSString * const POXPrefsDomain;      // com.tsangbaby.pulloverx.roothide
extern NSString * const POXPrefsChangedNote; // Darwin 通知名

@interface POXPreferences : NSObject

+ (instancetype)shared;

// 强制从磁盘重新载入（收到变更通知时调用）
- (void)reload;

// 泛型读取（带默认值）
- (id)objectForKey:(NSString *)key default:(id)def;
- (BOOL)boolForKey:(NSString *)key default:(BOOL)def;
- (CGFloat)floatForKey:(NSString *)key default:(CGFloat)def;
- (NSInteger)integerForKey:(NSString *)key default:(NSInteger)def;
- (NSString *)stringForKey:(NSString *)key default:(NSString *)def;

// 说明书里的设置项（便捷 getter）
@property (nonatomic, readonly) BOOL enabled;
@property (nonatomic, readonly) BOOL leftHanded;
@property (nonatomic, readonly) BOOL dualSide;
@property (nonatomic, readonly) BOOL fixedHandle;
@property (nonatomic, readonly) BOOL activationGuard;
@property (nonatomic, readonly) CGFloat handleSize;
@property (nonatomic, readonly) CGFloat nubHidden;      // 0..80 百分比
@property (nonatomic, readonly) CGFloat portraitRadius;
@property (nonatomic, readonly) CGFloat landscapeRadius;
@property (nonatomic, readonly) BOOL hideOnScreenshot;
@property (nonatomic, readonly) BOOL hideQSLabels;
@property (nonatomic, readonly) BOOL hideInLandscape;
@property (nonatomic, readonly) BOOL haptic;
@property (nonatomic, readonly) BOOL sound;
@property (nonatomic, readonly) BOOL keyboardAvoiding;
@property (nonatomic, readonly) BOOL enlargeLandscapeKeyboard;
@property (nonatomic, readonly) BOOL portraitMini;
@property (nonatomic, readonly) BOOL autoNub;
@property (nonatomic, readonly) CGFloat nubAfter;
@property (nonatomic, readonly) NSString *qsStyle;      // Recent Apps / Favorite Apps
@property (nonatomic, readonly) NSArray<NSString *> *favorites;
@property (nonatomic, readonly) NSInteger recentAppsCount;
@property (nonatomic, readonly) NSInteger portraitPerPage;
@property (nonatomic, readonly) NSInteger landscapePerPage;
@property (nonatomic, readonly) BOOL externalURL;
@property (nonatomic, readonly) BOOL notificationRouting;
@property (nonatomic, readonly) NSArray<NSString *> *excludedDomains;
@property (nonatomic, readonly) NSArray<NSString *> *excludedApps;

@end
