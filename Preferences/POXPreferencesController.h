//
//  POXPreferencesController.h
//

#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>

@interface POXPreferencesRootController : PSListController
@end

// 收藏应用 / 排除应用 多选列表
@interface POXAppPickerController : PSListController
@property (nonatomic, strong) NSString *prefKey;   // favorites / excludedApps
@end
