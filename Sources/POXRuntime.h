//
//  POXRuntime.h
//  PullOver X (roothide rebuild)
//
//  运行时适配层：用 NSClassFromString / respondsToSelector / IMP 调用私有 API，
//  避免编译期强依赖某个 iOS 版本的私有头文件，从而兼容 iOS 15 - 18。
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

// ---------- 系统版本 ----------
FOUNDATION_EXPORT CGFloat  POXIOSVersion(void);
FOUNDATION_EXPORT BOOL     POXIsIOS15OrLater(void);
FOUNDATION_EXPORT BOOL     POXIsIOS16OrLater(void);
FOUNDATION_EXPORT BOOL     POXIsIOS17OrLater(void);
FOUNDATION_EXPORT BOOL     POXIsIOS18OrLater(void);

// ---------- 安全的类/方法访问 ----------
FOUNDATION_EXPORT Class POXGetClass(NSString *name);       // NSClassFromString 封装
FOUNDATION_EXPORT BOOL  POXResponds(id obj, SEL sel);      // respondsToSelector + nil 保护
FOUNDATION_EXPORT BOOL  POXClassResponds(Class cls, SEL sel);

// 用 IMP 直接调用，规避 objc_msgSend 在 ARC / 不同架构下的强转警告
FOUNDATION_EXPORT id POXCall(id target, SEL sel);
FOUNDATION_EXPORT id POXCall1(id target, SEL sel, id a1);
FOUNDATION_EXPORT id POXCall2(id target, SEL sel, id a1, id a2);
FOUNDATION_EXPORT id POXCall3(id target, SEL sel, id a1, id a2, id a3);

// 带标量参数的调用（私有 API 里 BOOL/int/NSInteger 很常见，不能用 NSNumber 代替）
FOUNDATION_EXPORT id   POXCall1Int(id target, SEL sel, NSInteger i1);
FOUNDATION_EXPORT id   POXCall1Bool(id target, SEL sel, BOOL b1);
FOUNDATION_EXPORT id   POXCall2ObjBool(id target, SEL sel, id a1, BOOL b2);
FOUNDATION_EXPORT id   POXCall2ObjInt(id target, SEL sel, id a1, int i2);
FOUNDATION_EXPORT void POXCallVoidInt(id target, SEL sel, int i1);

// 给对象设置关联值（用于把手携带 bundleID 等）
FOUNDATION_EXPORT void POXSetAssoc(id obj, const void *key, id value);
FOUNDATION_EXPORT id   POXGetAssoc(id obj, const void *key);

// ---------- 单例宏 ----------
#define POXSingletonDecl(cls) + (instancetype)shared;
#define POXSingletonImpl(cls) \
+ (instancetype)shared { \
    static cls *inst = nil; static dispatch_once_t once; \
    dispatch_once(&once, ^{ inst = [[cls alloc] init]; }); \
    return inst; \
}

// ---------- 日志 ----------
#ifdef DEBUG
#define POXLog(fmt, ...) NSLog(@"[PullOverX] " fmt, ##__VA_ARGS__)
#else
#define POXLog(fmt, ...) /* no-op in release */
#endif

// ---------- roothide 路径 ----------
// roothide/theos 提供 <roothide/roothide.h>（jbroot）。官方 theos 没有。
// 用 __has_include 探测：roothide 环境下把路径经 jbroot 转换，其余环境原样返回。
#if defined(__has_include)
#  if __has_include(<roothide/roothide.h>)
#    import <roothide/roothide.h>
#    define POX_HAS_ROOTHIDE 1
#  endif
#endif

#ifdef POX_HAS_ROOTHIDE
// jbroot 接受 NSString*，参数整体加括号避免逗号被宏拆分
#  define POXJBRoot(p) jbroot((p))
#else
#  define POXJBRoot(p) (p)
#endif
