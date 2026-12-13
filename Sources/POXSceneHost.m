//
//  POXSceneHost.m
//

#import "POXSceneHost.h"
#import "POXRuntime.h"

@implementation POXSceneHost
POXSingletonImpl(POXSceneHost)

#pragma mark - 找 scene

- (id)sceneForBundleID:(NSString *)bundleID {
    if (!bundleID.length) return nil;

    // 路径 1：SBSceneManager -sceneIdentityForApplication: -> FBSceneManager -sceneWithIdentity:
    Class sbSceneMgrCls = POXGetClass(@"SBSceneManager");
    id sbSceneMgr = POXClassResponds(sbSceneMgrCls, NSSelectorFromString(@"sharedInstance"))
        ? POXCall(sbSceneMgrCls, NSSelectorFromString(@"sharedInstance")) : nil;

    Class appCtrlCls = POXGetClass(@"SBApplicationController");
    id appCtrl = POXClassResponds(appCtrlCls, NSSelectorFromString(@"sharedInstance"))
        ? POXCall(appCtrlCls, NSSelectorFromString(@"sharedInstance")) : nil;
    SEL appForBid = NSSelectorFromString(@"applicationWithBundleIdentifier:");
    id sbApp = POXResponds(appCtrl, appForBid) ? POXCall1(appCtrl, appForBid, bundleID) : nil;

    SEL identitySel = NSSelectorFromString(@"sceneIdentityForApplication:");
    id identity = POXResponds(sbSceneMgr, identitySel) ? POXCall1(sbSceneMgr, identitySel, sbApp) : nil;

    Class fbSceneMgrCls = POXGetClass(@"FBSceneManager");
    id fbSceneMgr = POXClassResponds(fbSceneMgrCls, NSSelectorFromString(@"sharedInstance"))
        ? POXCall(fbSceneMgrCls, NSSelectorFromString(@"sharedInstance")) : nil;

    if (identity) {
        SEL sceneWithIdentity = NSSelectorFromString(@"sceneWithIdentity:");
        if (POXResponds(fbSceneMgr, sceneWithIdentity)) {
            id scene = POXCall1(fbSceneMgr, sceneWithIdentity, identity);
            if (scene) return scene;
        }
    }

    // 路径 2：FBSceneManager -sceneWithIdentifier:（identifier 常为 "<bid>-<sceneID>"）
    SEL sceneWithId = NSSelectorFromString(@"sceneWithIdentifier:");
    if (POXResponds(fbSceneMgr, sceneWithId)) {
        NSArray *candidates = @[
            bundleID,
            [NSString stringWithFormat:@"%@-1", bundleID],
            [NSString stringWithFormat:@"scene:%@-1", bundleID]
        ];
        for (NSString *cid in candidates) {
            id scene = POXCall1(fbSceneMgr, sceneWithId, cid);
            if (scene) return scene;
        }
    }

    // 路径 3：SBSceneManager -sceneIdentity... -> FBSceneManager -fbsSceneWithIdentifier:
    SEL fbsScene = NSSelectorFromString(@"fbsSceneWithIdentifier:");
    if (identity && POXResponds(fbSceneMgr, fbsScene)) {
        id scene = POXCall1(fbSceneMgr, fbsScene, identity);
        if (scene) return scene;
    }

    POXLog(@"未找到 scene: %@", bundleID);
    return nil;
}

#pragma mark - hostManager

- (id)hostManagerForScene:(id)scene {
    if (!scene) return nil;
    SEL hmSel = NSSelectorFromString(@"hostManager");
    if (POXResponds(scene, hmSel)) {
        id hm = POXCall(scene, hmSel);
        if (hm) return hm;
    }
    // 某些版本叫 _hostManager
    SEL _hmSel = NSSelectorFromString(@"_hostManager");
    if (POXResponds(scene, _hmSel)) return POXCall(scene, _hmSel);
    return nil;
}

#pragma mark - 开始托管

- (UIView *)startHostingBundleID:(NSString *)bundleID requester:(NSString *)requester {
    id scene = [self sceneForBundleID:bundleID];
    if (!scene) return nil;
    id hm = [self hostManagerForScene:scene];
    if (!hm) return nil;

    // 1) 启用托管（多种签名，按优先级）
    SEL enableOrderFront = NSSelectorFromString(@"enableHostingForRequester:orderFront:");
    SEL enablePriority   = NSSelectorFromString(@"enableHostingForRequester:priority:");
    if (POXResponds(hm, enableOrderFront)) {
        POXCall2ObjBool(hm, enableOrderFront, requester, YES);
    } else if (POXResponds(hm, enablePriority)) {
        POXCall2ObjInt(hm, enablePriority, requester, 0);
    }

    // 2) 拿到可嵌入的 host view
    UIView *hostView = nil;
    SEL hostViewSel = NSSelectorFromString(@"hostViewForRequester:enableAndOrderFront:");
    if (POXResponds(hm, hostViewSel)) {
        hostView = POXCall2ObjBool(hm, hostViewSel, requester, YES);
    } else {
        SEL hostViewSel2 = NSSelectorFromString(@"hostViewForRequester:");
        if (POXResponds(hm, hostViewSel2)) {
            hostView = POXCall1(hm, hostViewSel2, requester);
        }
    }

    if ([hostView isKindOfClass:UIView.class]) {
        // 防止重复添加导致布局异常
        hostView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        POXLog(@"托管成功: %@ -> %@", bundleID, hostView);
        return hostView;
    }

    POXLog(@"拿到 host view 失败: %@", bundleID);
    return nil;
}

#pragma mark - 停止托管

- (void)stopHostingBundleID:(NSString *)bundleID requester:(NSString *)requester {
    id scene = [self sceneForBundleID:bundleID];
    id hm = [self hostManagerForScene:scene];
    if (!hm) return;
    SEL disable = NSSelectorFromString(@"disableHostingForRequester:");
    if (POXResponds(hm, disable)) {
        POXCall1(hm, disable, requester);
    }
}

#pragma mark - 后台保活

- (void)setBackgrounded:(BOOL)backgrounded forBundleID:(NSString *)bundleID {
    id scene = [self sceneForBundleID:bundleID];
    if (!scene) return;

    // 优先级 1：FBScene -mutableSettings，改 foreground/backgrounded 再 updateSettings
    SEL mutableSel = NSSelectorFromString(@"mutableSettings");
    id settings = POXResponds(scene, mutableSel) ? POXCall(scene, mutableSel) : nil;
    if (settings) {
        SEL setBg = NSSelectorFromString(@"setBackgrounded:");
        if (POXResponds(settings, setBg)) {
            // 用原始 IMP 调用 BOOL 参数
            IMP imp = [settings methodForSelector:setBg];
            if (imp) {
                void (*fn)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))imp;
                fn(settings, setBg, backgrounded);
            }
        }
        SEL setFg = NSSelectorFromString(@"setForeground:");
        if (POXResponds(settings, setFg)) {
            IMP imp = [settings methodForSelector:setFg];
            if (imp) {
                void (*fn)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))imp;
                fn(settings, setFg, !backgrounded);
            }
        }
        SEL update1 = NSSelectorFromString(@"updateSettings:withTransitionContext:completion:");
        SEL update2 = NSSelectorFromString(@"updateSettings:withTransitionContext:");
        if (POXResponds(scene, update1)) {
            POXCall3(scene, update1, settings, [NSNull null], [NSNull null]);
        } else if (POXResponds(scene, update2)) {
            POXCall2(scene, update2, settings, [NSNull null]);
        }
    }

    // 优先级 2：直接调 scene 的 _setBackgrounded:
    if (!settings) {
        SEL setBg2 = NSSelectorFromString(@"_setBackgrounded:");
        if (POXResponds(scene, setBg2)) {
            IMP imp = [scene methodForSelector:setBg2];
            void (*fn)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))imp;
            fn(scene, setBg2, backgrounded);
        }
    }
}

@end
