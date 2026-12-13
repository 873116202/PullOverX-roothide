//
//  POXPreferencesController.m
//  偏好面板：读写共享 plist，写入后发 Darwin 通知让 SpringBoard 内的 tweak 刷新。
//

#import "POXPreferencesController.h"
#import <objc/runtime.h>

#if defined(__has_include)
#  if __has_include(<roothide/roothide.h>)
#    import <roothide/roothide.h>
#    define POX_HAS_ROOTHIDE 1
#  endif
#endif

static NSString * const kChangedNote = @"com.tsangbaby.pulloverx.roothide.settingschanged";

// roothide 路径适配（与 tweak 侧一致）
static NSString *POXPath(void) {
    NSString *dir = @"/Library/Application Support/PullOverX";
#ifdef POX_HAS_ROOTHIDE
    dir = jbroot(dir);
#endif
    return [dir stringByAppendingPathComponent:@"settings.plist"];
}

static NSMutableDictionary *POXLoad(void) {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:POXPath()];
    return d ? [d mutableCopy] : [NSMutableDictionary dictionary];
}

static void POXSave(NSMutableDictionary *dict) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *dir = [[POXPath() stringByDeletingLastPathComponent] copy];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    [dict writeToFile:POXPath() atomically:YES];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kChangedNote, NULL, NULL, YES);
}

#pragma mark - 根控制器

@implementation POXPreferencesRootController

- (NSString *)title { return @"PullOver X"; }

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

// PSListController 读写钩子：改为操作共享 plist
- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return nil;
    NSDictionary *dict = POXLoad();
    id v = dict[key];
    if (v) return v;
    // 默认值为 plist 里声明的 default
    return [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return;
    NSMutableDictionary *dict = POXLoad();
    dict[key] = value;
    POXSave(dict);
}

#pragma mark - Actions

- (void)showFavoritePicker:(PSSpecifier *)specifier {
    POXAppPickerController *picker = [[POXAppPickerController alloc] init];
    picker.prefKey = @"favorites";
    [self.navigationController pushViewController:picker animated:YES];
}

- (void)showExcludedPicker:(PSSpecifier *)specifier {
    POXAppPickerController *picker = [[POXAppPickerController alloc] init];
    picker.prefKey = @"excludedApps";
    [self.navigationController pushViewController:picker animated:YES];
}

- (void)openGuide:(PSSpecifier *)specifier {
    NSURL *url = [NSURL URLWithString:@"https://tsangbaby.github.io/depictions/com.tsangbaby.pulloverx/"];
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}

- (void)openRepo:(PSSpecifier *)specifier {
    NSURL *url = [NSURL URLWithString:@"https://github.com/c1d3rdev/PullOver-Pro"];
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}

@end

#pragma mark - 应用多选列表

@interface POXAppPickerController ()
@property (nonatomic, strong) NSArray<NSDictionary *> *apps;
@property (nonatomic, strong) NSMutableArray<NSString *> *selected;
@end

@implementation POXAppPickerController

- (NSString *)title { return [self.prefKey isEqualToString:@"favorites"] ? @"选择收藏应用" : @"排除的应用"; }

- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *s = [NSMutableArray array];

        // 复用 LSApplicationWorkspace 读取应用列表（运行时）
        NSMutableArray<NSDictionary *> *list = [NSMutableArray array];
        Class LSWS = NSClassFromString(@"LSApplicationWorkspace");
        id ws = [LSWS respondsToSelector:NSSelectorFromString(@"defaultWorkspace")]
              ? [LSWS performSelector:NSSelectorFromString(@"defaultWorkspace")] : nil;
        NSArray *proxies = ([ws respondsToSelector:NSSelectorFromString(@"allApplications")])
              ? [ws performSelector:NSSelectorFromString(@"allApplications")] : @[];
        for (id p in proxies) {
            NSString *bid = ([p respondsToSelector:NSSelectorFromString(@"applicationIdentifier")])
                          ? [p performSelector:NSSelectorFromString(@"applicationIdentifier")] : nil;
            NSString *name = ([p respondsToSelector:NSSelectorFromString(@"localizedName")])
                           ? [p performSelector:NSSelectorFromString(@"localizedName")] : bid;
            if (bid.length) [list addObject:@{@"id": bid, @"name": name ?: bid}];
        }
        self.apps = list;

        NSDictionary *dict = POXLoad();
        NSArray *saved = dict[self.prefKey];
        self.selected = [saved isKindOfClass:NSArray.class] ? [saved mutableCopy] : [NSMutableArray array];

        for (NSDictionary *app in list) {
            PSSpecifier *sp = [PSSpecifier preferenceSpecifierNamed:app[@"name"]
                                                            target:self
                                                               set:@selector(setValue:forSpecifier:)
                                                               get:@selector(getValueForSpecifier:)
                                                            detail:nil
                                                              cell:PSSwitchCell
                                                              edit:nil];
            [sp setProperty:app[@"id"] forKey:@"bundleID"];
            [sp setProperty:@YES forKey:@"defaults"]; // 阻止写入系统域
            [s addObject:sp];
        }
        _specifiers = s;
    }
    return _specifiers;
}

- (id)getValueForSpecifier:(PSSpecifier *)specifier {
    NSString *bid = [specifier propertyForKey:@"bundleID"];
    return @([self.selected containsObject:bid]);
}

- (void)setValue:(id)value forSpecifier:(PSSpecifier *)specifier {
    NSString *bid = [specifier propertyForKey:@"bundleID"];
    if (!bid) return;
    if ([value boolValue]) {
        if (![self.selected containsObject:bid]) [self.selected addObject:bid];
    } else {
        [self.selected removeObject:bid];
    }
    NSMutableDictionary *dict = POXLoad();
    dict[self.prefKey] = self.selected;
    POXSave(dict);
}

@end
