//
//  POXPreferences.m
//

#import "POXPreferences.h"
#import "POXRuntime.h"

NSString * const POXPrefsDomain = @"com.tsangbaby.pulloverx.roothide";
NSString * const POXPrefsChangedNote = @"com.tsangbaby.pulloverx.roothide.settingschanged";

static NSString * const kSettingsFile = @"settings.plist";
static NSString * const kAppSupportDir = @"Library/Application Support/PullOverX";

@interface POXPreferences ()
@property (nonatomic, strong) NSDictionary *dict;
@end

@implementation POXPreferences
POXSingletonImpl(POXPreferences)

- (instancetype)init {
    if (self = [super init]) {
        _dict = @{};
        [self reload];
        // 监听偏好面板写入后的 Darwin 通知，跨进程刷新
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            (__bridge const void *)self,
            POXPrefsDidChangeCallback,
            (__bridge CFStringRef)POXPrefsChangedNote,
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately);
    }
    return self;
}

static void POXPrefsDidChangeCallback(CFNotificationCenterRef center, void *observer,
                                      CFStringRef name, const void *object,
                                      CFDictionaryRef userInfo) {
    (void)center; (void)name; (void)object; (void)userInfo;
    POXPreferences *prefs = (__bridge POXPreferences *)observer;
    [prefs reload];
}

- (NSString *)settingsPath {
    NSString *sub = [NSString stringWithFormat:@"/%@", kAppSupportDir];
    NSString *dir = POXJBRoot((sub));  // 外层括号避免逗号被宏拆分
    return [dir stringByAppendingPathComponent:kSettingsFile];
}

- (void)reload {
    NSString *path = [self settingsPath];
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:path];
    self.dict = d ?: @{};
}

- (id)objectForKey:(NSString *)key default:(id)def {
    id v = self.dict[key];
    return v ?: def;
}
- (BOOL)boolForKey:(NSString *)key default:(BOOL)def {
    id v = self.dict[key];
    return [v isKindOfClass:NSNumber.class] ? [v boolValue] : def;
}
- (CGFloat)floatForKey:(NSString *)key default:(CGFloat)def {
    id v = self.dict[key];
    return [v isKindOfClass:NSNumber.class] ? [v floatValue] : def;
}
- (NSInteger)integerForKey:(NSString *)key default:(NSInteger)def {
    id v = self.dict[key];
    return [v isKindOfClass:NSNumber.class] ? [v integerValue] : def;
}
- (NSString *)stringForKey:(NSString *)key default:(NSString *)def {
    id v = self.dict[key];
    return [v isKindOfClass:NSString.class] ? v : def;
}

#pragma mark - 设置项 getter

- (BOOL)enabled          { return [self boolForKey:@"enabled" default:YES]; }
- (BOOL)leftHanded       { return [self boolForKey:@"leftHanded" default:NO]; }
- (BOOL)dualSide         { return [self boolForKey:@"dualSide" default:NO]; }
- (BOOL)fixedHandle      { return [self boolForKey:@"fixedHandle" default:NO]; }
- (BOOL)activationGuard  { return [self boolForKey:@"activationGuard" default:NO]; }
- (CGFloat)handleSize    { return [self floatForKey:@"handleSize" default:34]; }
- (CGFloat)nubHidden     { return [self floatForKey:@"nubHidden" default:67]; }
- (CGFloat)portraitRadius  { return [self floatForKey:@"portraitRadius" default:20]; }
- (CGFloat)landscapeRadius { return [self floatForKey:@"landscapeRadius" default:20]; }
- (BOOL)hideOnScreenshot { return [self boolForKey:@"hideOnScreenshot" default:YES]; }
- (BOOL)hideQSLabels     { return [self boolForKey:@"hideQSLabels" default:NO]; }
- (BOOL)hideInLandscape  { return [self boolForKey:@"hideInLandscape" default:NO]; }
- (BOOL)haptic           { return [self boolForKey:@"haptic" default:YES]; }
- (BOOL)sound            { return [self boolForKey:@"sound" default:YES]; }
- (BOOL)keyboardAvoiding { return [self boolForKey:@"keyboardAvoiding" default:NO]; }
- (BOOL)enlargeLandscapeKeyboard { return [self boolForKey:@"enlargeLandscapeKeyboard" default:NO]; }
- (BOOL)portraitMini     { return [self boolForKey:@"portraitMini" default:NO]; }
- (BOOL)autoNub          { return [self boolForKey:@"autoNub" default:NO]; }
- (CGFloat)nubAfter      { return [self floatForKey:@"nubAfter" default:5]; }
- (NSString *)qsStyle    { return [self stringForKey:@"QSStyle" default:@"Recent Apps"]; }
- (NSArray<NSString *> *)favorites {
    id v = self.dict[@"favorites"];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}
- (NSInteger)recentAppsCount { return [self integerForKey:@"recentAppsCount" default:5]; }
- (NSInteger)portraitPerPage { return [self integerForKey:@"portraitPerPage" default:12]; }
- (NSInteger)landscapePerPage { return [self integerForKey:@"landscapePerPage" default:10]; }
- (BOOL)externalURL { return [self boolForKey:@"externalURL" default:NO]; }
- (BOOL)notificationRouting { return [self boolForKey:@"notificationRouting" default:YES]; }
- (NSArray<NSString *> *)excludedDomains {
    NSString *s = [self stringForKey:@"excludedDomains" default:@""];
    if (!s.length) return @[];
    NSArray *parts = [s componentsSeparatedByString:@","];
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *p in parts) {
        NSString *t = [p stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (t.length) [out addObject:t];
    }
    return out;
}
- (NSArray<NSString *> *)excludedApps {
    id v = self.dict[@"excludedApps"];
    return [v isKindOfClass:NSArray.class] ? v : @[];
}

@end
