//
//  POXAppList.m
//

#import "POXAppList.h"
#import "POXRuntime.h"
#import "POXPreferences.h"

@implementation POXAppList
POXSingletonImpl(POXAppList)

#pragma mark - LSApplicationWorkspace

- (id)workspace {
    Class LSWS = POXGetClass(@"LSApplicationWorkspace");
    return POXClassResponds(LSWS, NSSelectorFromString(@"defaultWorkspace"))
        ? POXCall(LSWS, NSSelectorFromString(@"defaultWorkspace")) : nil;
}

- (NSArray *)workspaceApplications {
    id ws = [self workspace];
    SEL allApps = NSSelectorFromString(@"allApplications");
    if (POXResponds(ws, allApps)) {
        NSArray *apps = POXCall(ws, allApps);
        return [apps isKindOfClass:NSArray.class] ? apps : @[];
    }
    return @[];
}

- (NSArray<NSDictionary *> *)allApplications {
    NSMutableArray *result = [NSMutableArray array];
    for (id proxy in [self workspaceApplications]) {
        NSString *bid = nil, *name = nil;
        SEL bidSel = NSSelectorFromString(@"applicationIdentifier");
        SEL nameSel = NSSelectorFromString(@"localizedName");
        if (POXResponds(proxy, bidSel)) bid = POXCall(proxy, bidSel);
        if (POXResponds(proxy, nameSel)) name = POXCall(proxy, nameSel);
        if (!name) {
            SEL quickName = NSSelectorFromString(@"localizedShortName");
            if (POXResponds(proxy, quickName)) name = POXCall(proxy, quickName);
        }
        if (bid.length) {
            [result addObject:@{@"id": bid, @"name": name ?: bid}];
        }
    }
    return result;
}

#pragma mark - 最近应用

- (NSArray<NSString *> *)recentBundleIDs {
    NSMutableArray<NSString *> *ids = [NSMutableArray array];

    // 方案 A：SBAppSwitcherModel（iOS 15 早期仍可用）
    Class modelCls = POXGetClass(@"SBAppSwitcherModel");
    id model = POXClassResponds(modelCls, NSSelectorFromString(@"sharedInstance"))
        ? POXCall(modelCls, NSSelectorFromString(@"sharedInstance")) : nil;
    SEL snapshot = NSSelectorFromString(@"snapshotOfFlattenedArrayOfAppIdentifiersWhichIsOnlyTemporary");
    if (POXResponds(model, snapshot)) {
        NSArray *snap = POXCall(model, snapshot);
        for (id item in snap) {
            NSString *bid = [self bundleIDFromDisplayItem:item];
            if (bid.length && ![ids containsObject:bid]) [ids addObject:bid];
        }
    }

    // 方案 B：SBRecentDisplayItemsDataStore（iOS 16+）
    if (ids.count == 0) {
        Class storeCls = POXGetClass(@"SBRecentDisplayItemsDataStore");
        id store = POXClassResponds(storeCls, NSSelectorFromString(@"sharedInstance"))
            ? POXCall(storeCls, NSSelectorFromString(@"sharedInstance")) : nil;
        SEL recents = NSSelectorFromString(@"recentDisplayItemsWithLimit:");
        if (POXResponds(store, recents)) {
            NSArray *items = POXCall1Int(store, recents, 60);
            for (id item in items) {
                NSString *bid = [self bundleIDFromDisplayItem:item];
                if (bid.length && ![ids containsObject:bid]) [ids addObject:bid];
            }
        }
    }

    return ids;
}

- (NSString *)bundleIDFromDisplayItem:(id)item {
    if (!item) return nil;
    // SBDisplayItem.bundleIdentifier
    SEL bidSel = NSSelectorFromString(@"bundleIdentifier");
    if (POXResponds(item, bidSel)) {
        id bid = POXCall(item, bidSel);
        if ([bid isKindOfClass:NSString.class]) return bid;
    }
    // displayIdentifier 兜底
    SEL dispSel = NSSelectorFromString(@"displayIdentifier");
    if (POXResponds(item, dispSel)) {
        id bid = POXCall(item, dispSel);
        if ([bid isKindOfClass:NSString.class]) return bid;
    }
    return nil;
}

#pragma mark - QuickSwitch 数据源

- (NSArray<NSString *> *)quickSwitchSources {
    POXPreferences *prefs = [POXPreferences shared];
    NSMutableArray<NSString *> *ids = [NSMutableArray array];

    if ([prefs.qsStyle isEqualToString:@"Favorite Apps"]) {
        [ids addObjectsFromArray:prefs.favorites];
    } else {
        [ids addObjectsFromArray:[self recentBundleIDs]];
        NSInteger limit = prefs.recentAppsCount;
        if (limit > 0 && ids.count > limit) {
            [ids removeObjectsInRange:NSMakeRange(limit, ids.count - limit)];
        }
    }

    // 过滤当前前台主应用（不删除已保存的收藏）
    NSString *front = [self frontmostBundleID];
    if (front.length) {
        [ids removeObject:front];
    }
    return ids;
}

- (NSString *)frontmostBundleID {
    Class sbCls = POXGetClass(@"SpringBoard");
    id sb = POXClassResponds(sbCls, NSSelectorFromString(@"sharedApplication"))
        ? POXCall(sbCls, NSSelectorFromString(@"sharedApplication")) : nil;
    SEL frontSel = NSSelectorFromString(@"_accessibilityFrontMostApplication");
    id app = POXResponds(sb, frontSel) ? POXCall(sb, frontSel) : nil;
    SEL bidSel = NSSelectorFromString(@"bundleIdentifier");
    if (POXResponds(app, bidSel)) return POXCall(app, bidSel);
    return nil;
}

#pragma mark - 图标 / 名称

- (UIImage *)iconForBundleID:(NSString *)bundleID {
    if (!bundleID.length) return nil;

    // 方案 A：SBApplicationIcon generateIconImage:
    Class appCtrlCls = POXGetClass(@"SBApplicationController");
    id ctrl = POXClassResponds(appCtrlCls, NSSelectorFromString(@"sharedInstance"))
        ? POXCall(appCtrlCls, NSSelectorFromString(@"sharedInstance")) : nil;
    SEL appForBid = NSSelectorFromString(@"applicationWithBundleIdentifier:");
    id sbApp = POXResponds(ctrl, appForBid) ? POXCall1(ctrl, appForBid, bundleID) : nil;

    Class iconCls = POXGetClass(@"SBApplicationIcon");
    SEL initWithApp = NSSelectorFromString(@"initWithApplication:");
    SEL genIcon = NSSelectorFromString(@"generateIconImage:");
    if (sbApp && POXClassResponds(iconCls, initWithApp)) {
        id icon = [[iconCls alloc] init];
        icon = POXResponds(icon, initWithApp) ? POXCall1(icon, initWithApp, sbApp) : nil;
        if (POXResponds(icon, genIcon)) {
            UIImage *img = POXCall1Int(icon, genIcon, 2); // 2 = icon format
            if ([img isKindOfClass:UIImage.class]) return img;
        }
    }

    // 方案 B：从 LSApplicationProxy 的说明文件读 CFBundleIconFiles
    for (NSDictionary *app in [self allApplications]) {
        if ([app[@"id"] isEqualToString:bundleID]) {
            return nil; // 名称可用但图标交给调用方用占位
        }
    }
    return nil;
}

- (NSString *)nameForBundleID:(NSString *)bundleID {
    for (NSDictionary *app in [self allApplications]) {
        if ([app[@"id"] isEqualToString:bundleID]) return app[@"name"];
    }
    return bundleID;
}

#pragma mark - 启动

- (BOOL)launchApplication:(NSString *)bundleID {
    if (!bundleID.length) return NO;
    id ws = [self workspace];
    SEL openSel = NSSelectorFromString(@"openApplicationWithBundleID:");
    if (POXResponds(ws, openSel)) {
        POXCall1(ws, openSel, bundleID);
        return YES;
    }
    // 兜底：用 UIApplication openURL
    NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"%@://", bundleID]];
    if (url && [[UIApplication sharedApplication] canOpenURL:url]) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
        return YES;
    }
    return NO;
}

- (BOOL)isSystemApplication:(NSString *)bundleID {
    if (!bundleID.length) return NO;
    NSArray *systemPrefixes = @[@"com.apple.", @"com.apple.springboard"];
    for (NSString *p in systemPrefixes) {
        if ([bundleID hasPrefix:p]) return YES;
    }
    return NO;
}

@end
