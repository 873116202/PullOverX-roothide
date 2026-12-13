//
//  POXHandle.m
//

#import "POXHandle.h"
#import "POXRuntime.h"
#import "POXPreferences.h"

static void * const kPOXHandleKey = (void *)&kPOXHandleKey;

@interface POXHandle () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UITapGestureRecognizer *singleTap;
@property (nonatomic, strong) UITapGestureRecognizer *doubleTap;
@property (nonatomic, strong) UILongPressGestureRecognizer *longPress;
@property (nonatomic, strong) UIPanGestureRecognizer *pan;
@property (nonatomic, assign) CGPoint panStart;
@property (nonatomic, assign) CGFloat savedCenterY;   // 键盘避让前的位置
@property (nonatomic, assign) BOOL didMoveForKeyboard;
@property (nonatomic, assign) BOOL guardArmed;
@end

@implementation POXHandle
POXSingletonImpl(POXHandle)

- (instancetype)init {
    if (self = [super initWithFrame:CGRectZero]) {
        self.backgroundColor = UIColor.clearColor;
        self.layer.cornerRadius = 8;
        self.clipsToBounds = YES;

        _iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.userInteractionEnabled = NO;
        [self addSubview:_iconView];

        _singleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onSingleTap:)];
        _singleTap.numberOfTapsRequired = 1;
        [_singleTap requireGestureRecognizerToFail:_doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onDoubleTap:)]];
        _doubleTap.numberOfTapsRequired = 2;
        [self addGestureRecognizer:_singleTap];
        [self addGestureRecognizer:_doubleTap];

        _longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onLongPress:)];
        _longPress.minimumPressDuration = 0.3;
        [_longPress requireGestureRecognizerToFail:_pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(onPan:)]];
        [self addGestureRecognizer:_longPress];
        [self addGestureRecognizer:_pan];

        _singleTap.delegate = self;
        _doubleTap.delegate = self;
        _longPress.delegate = self;
        _pan.delegate = self;

        _trackCenterY = [UIScreen mainScreen].bounds.size.height / 2;
        [self refreshAppearance];
    }
    return self;
}

#pragma mark - 外观

- (void)refreshAppearance {
    POXPreferences *prefs = [POXPreferences shared];
    CGFloat size = prefs.handleSize;         // 34 - 50 pt
    self.bounds = CGRectMake(0, 0, size * 0.45, size);
    self.layer.cornerRadius = size * 0.22;

    // 位置：默认右侧，左手模式换左侧
    CGRect screen = [UIScreen mainScreen].bounds;
    CGFloat x = prefs.leftHanded ? 0 : CGRectGetWidth(screen) - CGRectGetWidth(self.bounds);
    self.center = CGPointMake(x + CGRectGetWidth(self.bounds) / 2, self.trackCenterY);

    // 半隐藏：靠边后只露出 (1 - nubHidden) 比例
    if (self.nubbed) {
        CGFloat visibleW = CGRectGetWidth(self.bounds) * (1 - prefs.nubHidden / 100.0);
        self.layer.affineTransform = CGAffineTransformMakeTranslation(
            prefs.leftHanded ? -(CGRectGetWidth(self.bounds) - visibleW)
                             : (CGRectGetWidth(self.bounds) - visibleW), 0);
    } else {
        self.layer.affineTransform = CGAffineTransformIdentity;
    }

    self.iconView.frame = CGRectInset(self.bounds, 2, 4);
}

- (void)setIcon:(UIImage *)icon {
    self.iconView.image = icon ?: [self defaultIcon];
}

- (UIImage *)defaultIcon {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(24, 24)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [[UIColor labelColor] setFill];
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(9, 3, 6, 18) cornerRadius:3];
        [p fill];
    }];
}

- (void)setActivationGuardArmed:(BOOL)armed {
    self.guardArmed = armed;
}

#pragma mark - 手势

- (void)onSingleTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateRecognized) return;
    // 防误触：收起且半隐藏时，第一击只露出把手
    if (self.guardArmed && [POXPreferences shared].activationGuard && self.nubbed) {
        self.guardArmed = NO;
        self.nubbed = NO;
        [self refreshAppearance];
        [self feedback];
        return;
    }
    [self feedback];
    [self.delegate handle:self didTriggerAction:POXHandleActionToggle];
}

- (void)onDoubleTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateRecognized) return;
    [self feedback];
    [self.delegate handle:self didTriggerAction:POXHandleActionDoubleTap];
}

- (void)onLongPress:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:self.superview ?: self.window];
    switch (g.state) {
        case UIGestureRecognizerStateBegan:
            [self feedback];
            [self.delegate handle:self didTriggerAction:POXHandleActionQuickSwitch];
            break;
        case UIGestureRecognizerStateChanged:
            [self.delegate handle:self quickSwitchMovedToPoint:p];
            break;
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled:
            [self.delegate handle:self quickSwitchEndedAtPoint:p];
            break;
        default:
            break;
    }
}

- (void)onPan:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.superview];
    switch (g.state) {
        case UIGestureRecognizerStateBegan:
            self.panStart = self.center;
            [self cancelAutoNub];
            break;
        case UIGestureRecognizerStateChanged: {
            CGFloat newY = self.panStart.y + t.y;
            CGRect s = [UIScreen mainScreen].bounds;
            newY = MAX(60, MIN(newY, CGRectGetHeight(s) - 60));
            self.center = CGPointMake(self.center.x, newY);
            self.trackCenterY = newY;
            break;
        }
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled:
            if (![POXPreferences shared].fixedHandle) {
                [self scheduleAutoNub];
            }
            break;
        default:
            break;
    }
    [self.delegate handle:self didTriggerAction:POXHandleActionPan];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return NO;
}

#pragma mark - 键盘避让

- (void)avoidKeyboardWithFrame:(CGRect)keyboardFrame {
    if (![POXPreferences shared].keyboardAvoiding || [POXPreferences shared].fixedHandle) return;
    CGRect k = [self.window convertRect:keyboardFrame toView:nil];
    CGRect h = self.frame;
    BOOL overlap = CGRectIntersectsRect(h, k);
    if (overlap && !self.didMoveForKeyboard) {
        self.savedCenterY = self.center.y;
        CGFloat newY = CGRectGetMinY(k) - CGRectGetHeight(h) / 2 - 12;
        [UIView animateWithDuration:0.2 animations:^{ self.center = CGPointMake(self.center.x, newY); }];
        self.didMoveForKeyboard = YES;
    }
}

- (void)restoreFromKeyboardAvoidance {
    if (self.didMoveForKeyboard) {
        [UIView animateWithDuration:0.2 animations:^{
            self.center = CGPointMake(self.center.x, self.savedCenterY);
        }];
        self.didMoveForKeyboard = NO;
    }
}

#pragma mark - 自动收起

- (void)scheduleAutoNub {
    [self cancelAutoNub];
    POXPreferences *prefs = [POXPreferences shared];
    if (!prefs.autoNub) return;
    POXSetAssoc(self, kPOXHandleKey, @"autoNubScheduled");
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(prefs.nubAfter * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NSString *s = POXGetAssoc(weakSelf, kPOXHandleKey);
        if ([s isEqualToString:@"autoNubScheduled"]) {
            weakSelf.nubbed = YES;
            weakSelf.guardArmed = YES;
            [weakSelf refreshAppearance];
        }
    });
}

- (void)cancelAutoNub {
    if (POXGetAssoc(self, kPOXHandleKey)) {
        POXSetAssoc(self, kPOXHandleKey, nil);
    }
}

#pragma mark - 反馈

- (void)feedback {
    POXPreferences *prefs = [POXPreferences shared];
    if (prefs.haptic) {
        UIDevice *dev = [UIDevice currentDevice];
        SEL taptic = NSSelectorFromString(@"_tapticEngine");
        if (POXResponds(dev, taptic)) {
            id engine = POXCall(dev, taptic);
            SEL actuate = NSSelectorFromString(@"actuateFeedback:");
            if (POXResponds(engine, actuate)) POXCallVoidInt(engine, actuate, 1001);
        }
    }
}

@end
