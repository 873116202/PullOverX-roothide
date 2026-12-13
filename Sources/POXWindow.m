//
//  POXWindow.m
//

#import "POXWindow.h"
#import "POXRuntime.h"
#import "POXPreferences.h"

@interface POXWindow ()
@property (nonatomic, strong) UIView *contentView;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, assign) BOOL visible;
@end

@implementation POXWindow
POXSingletonImpl(POXWindow)

- (instancetype)init {
    if (self = [super initWithFrame:[UIScreen mainScreen].bounds]) {
        self.windowLevel = UIWindowLevelAlert + 100;
        self.backgroundColor = UIColor.clearColor;
        self.hidden = NO;
        self.userInteractionEnabled = YES;

        // 卡片容器
        _cardView = [[UIView alloc] initWithFrame:CGRectZero];
        _cardView.backgroundColor = UIColor.blackColor;
        _cardView.clipsToBounds = YES;
        _cardView.layer.shadowColor = UIColor.blackColor.CGColor;
        _cardView.layer.shadowOpacity = 0.4;
        _cardView.layer.shadowRadius = 12;
        _cardView.layer.shadowOffset = CGSizeMake(0, 4);
        _cardView.layer.masksToBounds = NO;

        // 内容区（host view 会被加到这里）
        _contentView = [[UIView alloc] initWithFrame:CGRectZero];
        _contentView.clipsToBounds = YES;
        [_cardView addSubview:_contentView];
        [self addSubview:_cardView];

        _visible = NO;
        self.alpha = 0;
        [self layoutCardForCurrentOrientation];
    }
    return self;
}

#pragma mark - 布局

// 卡片占据屏幕的非安全区域外的一块区域；把手由 POXHandle 独立叠加。
- (CGRect)cardFrameForOrientation:(UIInterfaceOrientation)orientation {
    CGRect screen = [UIScreen mainScreen].bounds;
    BOOL landscape = UIInterfaceOrientationIsLandscape(orientation);
    CGFloat inset = landscape ? 16 : 12;
    CGRect f = CGRectInset(screen, inset, inset);
    // 顶部留出状态栏，底部留出 Home 指示条
    f.origin.y += (landscape ? 24 : 44);
    f.size.height -= (landscape ? 24 : 44) + (landscape ? 16 : 34);
    return f;
}

- (void)layoutCardForCurrentOrientation {
    UIInterfaceOrientation o = [UIApplication sharedApplication].statusBarOrientation;
    CGRect f = [self cardFrameForOrientation:o];
    self.cardView.frame = f;
    self.contentView.frame = self.cardView.bounds;

    // 竖屏迷你窗口：宽高缩到 80%，以右侧远边 + 纵向中心为基准
    if ([POXPreferences shared].portraitMini && !UIInterfaceOrientationIsLandscape(o)) {
        CGSize mini = CGSizeMake(f.size.width * 0.8, f.size.height * 0.8);
        CGFloat x = CGRectGetMaxX(f) - mini.width;
        CGFloat y = CGRectGetMidY(f) - mini.height / 2;
        self.cardView.frame = CGRectMake(x, y, mini.width, mini.height);
        self.contentView.frame = self.cardView.bounds;
    }
    [self applyCornerRadiusForOrientation:o];
}

- (void)applyCornerRadiusForOrientation:(UIInterfaceOrientation)orientation {
    POXPreferences *prefs = [POXPreferences shared];
    CGFloat r = UIInterfaceOrientationIsLandscape(orientation)
        ? prefs.landscapeRadius : prefs.portraitRadius;
    self.cardView.layer.cornerRadius = r;
    self.contentView.layer.cornerRadius = r - 2 > 0 ? r - 2 : 0;
}

#pragma mark - 显隐

- (void)showAnimated:(BOOL)animated {
    [self layoutCardForCurrentOrientation];
    self.visible = YES;
    if (animated) {
        self.transform = CGAffineTransformMakeScale(0.92, 0.92);
        [UIView animateWithDuration:0.25 delay:0 usingSpringWithDamping:0.85
            initialSpringVelocity:0.6 options:UIViewAnimationOptionCurveEaseOut animations:^{
            self.alpha = 1;
            self.transform = CGAffineTransformIdentity;
        } completion:nil];
    } else {
        self.alpha = 1;
    }
}

- (void)hideAnimated:(BOOL)animated {
    self.visible = NO;
    if (animated) {
        [UIView animateWithDuration:0.2 animations:^{
            self.alpha = 0;
            self.transform = CGAffineTransformMakeScale(0.96, 0.96);
        } completion:^(BOOL finished) {
            if (finished) self.transform = CGAffineTransformIdentity;
        }];
    } else {
        self.alpha = 0;
    }
}

- (BOOL)isVisible { return self.visible; }

@end
