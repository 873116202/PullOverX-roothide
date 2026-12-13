//
//  POXQuickSwitch.m
//

#import "POXQuickSwitch.h"
#import "POXRuntime.h"
#import "POXPreferences.h"
#import "POXAppList.h"

static NSString * const kCellID = @"POXQSCell";

@interface POXQuickSwitch () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UIPageControl *pageControl;
@property (nonatomic, strong) UIView *fullScreenZone;
@property (nonatomic, strong) UILabel *fullScreenLabel;
@property (nonatomic, assign) NSInteger currentPage;
@property (nonatomic, assign) NSInteger selectedIndex;
@property (nonatomic, assign) NSInteger lastValidIndex;
@property (nonatomic, assign) NSInteger columns;
@property (nonatomic, assign) NSInteger rowsPerPage;
@property (nonatomic, assign) BOOL fullScreenHighlighted;
@end

@implementation POXQuickSwitch
POXSingletonImpl(POXQuickSwitch)

- (instancetype)init {
    if (self = [super initWithFrame:CGRectZero]) {
        self.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.72];
        self.layer.cornerRadius = 16;
        self.clipsToBounds = YES;

        UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
        layout.scrollDirection = UICollectionViewScrollDirectionHorizontal;
        layout.minimumLineSpacing = 12;
        layout.minimumInteritemSpacing = 12;

        _collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
        _collectionView.backgroundColor = UIColor.clearColor;
        _collectionView.pagingEnabled = YES;
        _collectionView.dataSource = self;
        _collectionView.delegate = self;
        _collectionView.scrollEnabled = NO;   // 由长按手势驱动
        [_collectionView registerClass:UICollectionViewCell.class forCellWithReuseIdentifier:kCellID];
        [self addSubview:_collectionView];

        _pageControl = [[UIPageControl alloc] initWithFrame:CGRectZero];
        _pageControl.hidesForSinglePage = YES;
        [self addSubview:_pageControl];

        // 全屏打开区（拖出图标到这里松手）
        _fullScreenZone = [[UIView alloc] initWithFrame:CGRectZero];
        _fullScreenZone.layer.borderWidth = 2;
        _fullScreenZone.layer.borderColor = UIColor.systemTealColor.CGColor;
        _fullScreenZone.layer.cornerRadius = 14;
        _fullScreenLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _fullScreenLabel.text = @"全屏打开";
        _fullScreenLabel.textColor = UIColor.systemTealColor;
        _fullScreenLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        _fullScreenLabel.textAlignment = NSTextAlignmentCenter;
        [_fullScreenZone addSubview:_fullScreenLabel];
        [self addSubview:_fullScreenZone];

        _selectedIndex = NSNotFound;
        _lastValidIndex = NSNotFound;
    }
    return self;
}

#pragma mark - 显示

- (void)showInView:(UIView *)view {
    POXPreferences *prefs = [POXPreferences shared];
    self.items = [[POXAppList shared] quickSwitchSources];

    UIInterfaceOrientation o = [UIApplication sharedApplication].statusBarOrientation;
    BOOL landscape = UIInterfaceOrientationIsLandscape(o);
    self.rowsPerPage = landscape ? prefs.landscapePerPage : prefs.portraitPerPage;
    self.columns = landscape ? 2 : 1;   // 横屏双列布局

    CGRect screen = view.bounds;
    CGFloat w = landscape ? screen.size.width * 0.7 : screen.size.width * 0.86;
    CGFloat h = landscape ? screen.size.height * 0.8 : screen.size.height * 0.5;
    self.frame = CGRectMake((screen.size.width - w) / 2, (screen.size.height - h) / 2, w, h);

    self.collectionView.frame = CGRectMake(8, 8, w - 16, h - 96);
    self.pageControl.frame = CGRectMake(0, h - 84, w, 18);
    self.pageControl.numberOfPages = [self pageCount];
    self.pageControl.currentPage = 0;
    self.currentPage = 0;

    // 全屏打开区放在面板底部内侧（避免被 clipsToBounds 裁掉）
    self.fullScreenZone.frame = CGRectMake(w * 0.25, h - 58, w * 0.5, 40);
    self.fullScreenLabel.frame = self.fullScreenZone.bounds;

    [view addSubview:self];
    [self.collectionView reloadData];
    self.alpha = 0;
    self.transform = CGAffineTransformMakeScale(0.9, 0.9);
    [UIView animateWithDuration:0.18 animations:^{
        self.alpha = 1;
        self.transform = CGAffineTransformIdentity;
    }];
}

- (void)dismiss {
    [UIView animateWithDuration:0.15 animations:^{
        self.alpha = 0;
        self.transform = CGAffineTransformMakeScale(0.94, 0.94);
    } completion:^(BOOL finished) {
        [self removeFromSuperview];
        [self.delegate quickSwitchDidDismiss:self];
    }];
}

#pragma mark - 分页计算

- (NSInteger)pageCount {
    NSInteger perPage = self.rowsPerPage * self.columns;
    if (perPage <= 0) return 1;
    return MAX(1, (NSInteger)ceil((double)self.items.count / perPage));
}

- (NSInteger)perPage { return self.rowsPerPage * self.columns; }

#pragma mark - CollectionView 数据源

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)cv {
    return [self pageCount];
}

- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)section {
    NSInteger per = [self perPage];
    NSInteger start = section * per;
    if (start >= self.items.count) return 0;
    return MIN(per, self.items.count - start);
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    UICollectionViewCell *cell = [cv dequeueReusableCellWithReuseIdentifier:kCellID forIndexPath:indexPath];
    for (UIView *v in cell.contentView.subviews) [v removeFromSuperview];

    NSInteger idx = indexPath.section * [self perPage] + indexPath.item;
    if (idx >= self.items.count) return cell;
    NSString *bid = self.items[idx];

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(6, 4, cell.bounds.size.width - 12, cell.bounds.size.height - 24)];
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.image = [[POXAppList shared] iconForBundleID:bid];
    if (!icon.image) {
        icon.backgroundColor = [[UIColor systemGrayColor] colorWithAlphaComponent:0.3];
        icon.layer.cornerRadius = 12;
        icon.clipsToBounds = YES;
    }
    [cell.contentView addSubview:icon];

    if (![POXPreferences shared].hideQSLabels) {
        UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(0, cell.bounds.size.height - 20, cell.bounds.size.width, 16)];
        label.text = [[POXAppList shared] nameForBundleID:bid];
        label.font = [UIFont systemFontOfSize:10];
        label.textColor = UIColor.labelColor;
        label.textAlignment = NSTextAlignmentCenter;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        [cell.contentView addSubview:label];
    }

    cell.contentView.layer.cornerRadius = 12;
    cell.contentView.layer.borderWidth = (idx == self.selectedIndex) ? 3 : 0;
    cell.contentView.layer.borderColor = UIColor.systemTealColor.CGColor;
    cell.tag = idx;
    return cell;
}

- (CGSize)collectionView:(UICollectionView *)cv layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat perRowW = (cv.bounds.size.width - 16 - 12 * (self.columns - 1)) / self.columns;
    CGFloat itemH = (cv.bounds.size.height - 12 * (self.rowsPerPage - 1)) / self.rowsPerPage;
    return CGSizeMake(perRowW, itemH);
}

#pragma mark - 长按驱动

- (void)updateSelectionAtPoint:(CGPoint)point {
    CGPoint local = [self convertPoint:point fromView:self.superview];

    // 全屏区命中检测（用转换到 self 坐标系的 local 点）
    BOOL inFull = CGRectContainsPoint(self.fullScreenZone.frame, local);
    if (inFull != self.fullScreenHighlighted) {
        self.fullScreenHighlighted = inFull;
        self.fullScreenZone.backgroundColor = inFull
            ? [[UIColor systemTealColor] colorWithAlphaComponent:0.25] : UIColor.clearColor;
    }
    if (inFull) {
        if (self.selectedIndex != NSNotFound) {
            self.selectedIndex = NSNotFound;
            [self.collectionView reloadData];
        }
        return;
    }

    // 翻页：停在面板左/右边缘
    CGFloat edge = 36;
    if (local.x < edge && self.currentPage > 0) {
        self.currentPage--;
        [self scrollToPage:self.currentPage];
    } else if (local.x > self.bounds.size.width - edge && self.currentPage < [self pageCount] - 1) {
        self.currentPage++;
        [self scrollToPage:self.currentPage];
    }

    // 图标命中
    NSIndexPath *ip = [self.collectionView indexPathForItemAtPoint:[self.collectionView convertPoint:local fromView:self]];
    NSInteger newIdx = ip ? ip.section * [self perPage] + ip.item : NSNotFound;
    if (newIdx != self.selectedIndex) {
        self.selectedIndex = newIdx;
        if (newIdx != NSNotFound) self.lastValidIndex = newIdx;
        [self.collectionView reloadData];
    }
}

- (void)scrollToPage:(NSInteger)page {
    CGRect r = CGRectMake(self.collectionView.bounds.size.width * page, 0,
                          self.collectionView.bounds.size.width, self.collectionView.bounds.size.height);
    [self.collectionView scrollRectToVisible:r animated:YES];
    self.pageControl.currentPage = page;
}

- (void)finishAtPoint:(CGPoint)point {
    if (self.fullScreenHighlighted && self.items.count) {
        NSInteger idx = self.lastValidIndex == NSNotFound ? 0 : self.lastValidIndex;
        if (idx >= self.items.count) idx = 0;
        NSString *bid = self.items[idx];
        if (bid) [self.delegate quickSwitch:self didRequestFullScreenForBundleID:bid];
        [self dismiss];
        return;
    }
    if (self.selectedIndex != NSNotFound && self.selectedIndex < self.items.count) {
        NSString *bid = self.items[self.selectedIndex];
        [self.delegate quickSwitch:self didSelectBundleID:bid];
    }
    [self dismiss];
}

@end
