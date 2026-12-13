//
//  POXRuntime.m
//

#import "POXRuntime.h"

CGFloat POXIOSVersion(void) {
    static CGFloat v = 0;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        v = [[[UIDevice currentDevice] systemVersion] floatValue];
    });
    return v;
}

BOOL POXIsIOS15OrLater(void) { return POXIOSVersion() >= 15.0; }
BOOL POXIsIOS16OrLater(void) { return POXIOSVersion() >= 16.0; }
BOOL POXIsIOS17OrLater(void) { return POXIOSVersion() >= 17.0; }
BOOL POXIsIOS18OrLater(void) { return POXIOSVersion() >= 18.0; }

Class POXGetClass(NSString *name) {
    return name.length ? NSClassFromString(name) : Nil;
}

BOOL POXResponds(id obj, SEL sel) {
    return obj && sel && [obj respondsToSelector:sel];
}

BOOL POXClassResponds(Class cls, SEL sel) {
    return cls && sel && [cls respondsToSelector:sel];
}

// 说明：私有 API 的参数可能为 nil，这里直接以函数指针调用并原样透传 nil，
//       不使用 NSArray/NSNull 占位，避免把 NSNull 误传给原生方法。
id POXCall(id target, SEL sel) {
    if (!POXResponds(target, sel)) return nil;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return nil;
    id (*fn)(id, SEL) = (id (*)(id, SEL))imp;
    return fn(target, sel);
}

id POXCall1(id target, SEL sel, id a1) {
    if (!POXResponds(target, sel)) return nil;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return nil;
    id (*fn)(id, SEL, id) = (id (*)(id, SEL, id))imp;
    return fn(target, sel, a1);
}

id POXCall2(id target, SEL sel, id a1, id a2) {
    if (!POXResponds(target, sel)) return nil;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return nil;
    id (*fn)(id, SEL, id, id) = (id (*)(id, SEL, id, id))imp;
    return fn(target, sel, a1, a2);
}

id POXCall3(id target, SEL sel, id a1, id a2, id a3) {
    if (!POXResponds(target, sel)) return nil;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return nil;
    id (*fn)(id, SEL, id, id, id) = (id (*)(id, SEL, id, id, id))imp;
    return fn(target, sel, a1, a2, a3);
}

// ---------- 标量参数调用 ----------
id POXCall1Int(id target, SEL sel, NSInteger i1) {
    if (!POXResponds(target, sel)) return nil;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return nil;
    id (*fn)(id, SEL, NSInteger) = (id (*)(id, SEL, NSInteger))imp;
    return fn(target, sel, i1);
}
id POXCall1Bool(id target, SEL sel, BOOL b1) {
    if (!POXResponds(target, sel)) return nil;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return nil;
    id (*fn)(id, SEL, BOOL) = (id (*)(id, SEL, BOOL))imp;
    return fn(target, sel, b1);
}
id POXCall2ObjBool(id target, SEL sel, id a1, BOOL b2) {
    if (!POXResponds(target, sel)) return nil;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return nil;
    id (*fn)(id, SEL, id, BOOL) = (id (*)(id, SEL, id, BOOL))imp;
    return fn(target, sel, a1, b2);
}
id POXCall2ObjInt(id target, SEL sel, id a1, int i2) {
    if (!POXResponds(target, sel)) return nil;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return nil;
    id (*fn)(id, SEL, id, int) = (id (*)(id, SEL, id, int))imp;
    return fn(target, sel, a1, i2);
}
void POXCallVoidInt(id target, SEL sel, int i1) {
    if (!POXResponds(target, sel)) return;
    IMP imp = [target methodForSelector:sel];
    if (!imp) return;
    void (*fn)(id, SEL, int) = (void (*)(id, SEL, int))imp;
    fn(target, sel, i1);
}

void POXSetAssoc(id obj, const void *key, id value) {
    if (obj) objc_setAssociatedObject(obj, key, value, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
id POXGetAssoc(id obj, const void *key) {
    return obj ? objc_getAssociatedObject(obj, key) : nil;
}
