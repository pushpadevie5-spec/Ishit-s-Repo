#import <UIKit/UIKit.h>
#import <objc/message.h>

@interface UIApplication (SplitScreenPrivate)
- (void)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end

@interface FBScene : NSObject
@property(nonatomic, readonly) NSString *identifier;
@property(nonatomic, readonly) id clientProcess;
@property(nonatomic, readonly) id mutableSettings;
@end

@interface FBSceneManager : NSObject
+ (instancetype)sharedInstance;
- (void)enumerateScenesWithBlock:(void (^)(FBScene *scene, BOOL *stop))block;
@end

@interface UIScenePresentationContext : NSObject
- (instancetype)_initWithDefaultValues;
@end

@interface UISceneLayerHostView : UIView
- (instancetype)initWithScene:(FBScene *)scene debugDescription:(NSString *)description;
- (void)_setPresentationContext:(UIScenePresentationContext *)context;
@end

@interface SplitScreenWindow : UIWindow
@end

@interface SplitAppPickerController : UIViewController <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@property(nonatomic, strong) NSArray *applications;
@property(nonatomic, strong) NSArray *filteredApplications;
@property(nonatomic, strong) UITableView *tableView;
@property(nonatomic, strong) UISearchBar *searchBar;
@property(nonatomic, strong) UILabel *selectionLabel;
@property(nonatomic, strong) UIButton *firstAppButton;
@property(nonatomic, strong) UIButton *secondAppButton;
@property(nonatomic, strong) UIButton *startButton;
@property(nonatomic, strong) UIButton *stageCloseButton;
@property(nonatomic, strong) UIView *stageView;
@property(nonatomic, strong) NSArray<NSString *> *selectedBundleIdentifiers;
@property(nonatomic, assign) NSUInteger activeSlot;
@property(nonatomic, assign) BOOL showingStage;
- (void)reloadApplications;
- (void)startSplit;
- (void)closePicker;
- (void)showError:(NSString *)message;
@end

static SplitScreenWindow *SPSplitWindow;
static BOOL SPSplitPickerVisible;

@implementation SplitScreenWindow

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    if (hit == self.rootViewController.view) {
        return nil;
    }
    return hit;
}

@end

@implementation SplitAppPickerController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.035 alpha:0.98];
    self.selectedBundleIdentifiers = @[@"", @""];
    [self buildPicker];
    [self reloadApplications];
}

- (void)buildPicker {
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectZero];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"Experimental Split Screen";
    title.textColor = UIColor.whiteColor;
    title.font = [UIFont systemFontOfSize:22 weight:UIFontWeightBold];
    [self.view addSubview:title];

    UILabel *warning = [[UILabel alloc] initWithFrame:CGRectZero];
    warning.translatesAutoresizingMaskIntoConstraints = NO;
    warning.text = @"Private iOS APIs: some apps may fail, pause, or display incorrectly.";
    warning.textColor = [UIColor colorWithRed:1.0 green:0.67 blue:0.28 alpha:1.0];
    warning.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    warning.numberOfLines = 0;
    [self.view addSubview:warning];

    self.firstAppButton = [self slotButtonWithTitle:@"Choose left app"];
    [self.firstAppButton addTarget:self
                            action:@selector(selectFirstApp)
                  forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.firstAppButton];

    self.secondAppButton = [self slotButtonWithTitle:@"Choose right app"];
    [self.secondAppButton addTarget:self
                             action:@selector(selectSecondApp)
                   forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.secondAppButton];

    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectZero];
    self.searchBar.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchBar.delegate = self;
    self.searchBar.placeholder = @"Search installed apps";
    self.searchBar.barStyle = UIBarStyleBlack;
    [self.view addSubview:self.searchBar];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorColor = [UIColor colorWithWhite:1 alpha:0.14];
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"AppCell"];
    [self.view addSubview:self.tableView];

    self.startButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.startButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.startButton setTitle:@"Launch Split View" forState:UIControlStateNormal];
    [self.startButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.startButton.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    self.startButton.backgroundColor = [UIColor colorWithRed:0.18 green:0.45 blue:0.95 alpha:1];
    self.startButton.layer.cornerRadius = 12;
    [self.startButton addTarget:self
                         action:@selector(startSplit)
               forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.startButton];

    UIButton *closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    closeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [closeButton setTitle:@"Close" forState:UIControlStateNormal];
    [closeButton setTitleColor:[UIColor colorWithWhite:0.85 alpha:1] forState:UIControlStateNormal];
    [closeButton addTarget:self
                    action:@selector(closePicker)
          forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:closeButton];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
        [title.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [title.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [warning.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:5],
        [warning.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [warning.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [self.firstAppButton.topAnchor constraintEqualToAnchor:warning.bottomAnchor constant:10],
        [self.firstAppButton.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [self.firstAppButton.widthAnchor constraintEqualToAnchor:safe.widthAnchor multiplier:0.45],
        [self.firstAppButton.heightAnchor constraintEqualToConstant:42],
        [self.secondAppButton.topAnchor constraintEqualToAnchor:self.firstAppButton.topAnchor],
        [self.secondAppButton.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [self.secondAppButton.widthAnchor constraintEqualToAnchor:safe.widthAnchor multiplier:0.45],
        [self.secondAppButton.heightAnchor constraintEqualToConstant:42],
        [self.searchBar.topAnchor constraintEqualToAnchor:self.firstAppButton.bottomAnchor constant:8],
        [self.searchBar.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.searchBar.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.tableView.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.startButton.topAnchor constraintEqualToAnchor:self.tableView.bottomAnchor constant:8],
        [self.startButton.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [self.startButton.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-82],
        [self.startButton.heightAnchor constraintEqualToConstant:46],
        [closeButton.centerYAnchor constraintEqualToAnchor:self.startButton.centerYAnchor],
        [closeButton.leadingAnchor constraintEqualToAnchor:self.startButton.trailingAnchor constant:8],
        [closeButton.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [closeButton.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-8],
        [self.startButton.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-8],
    ]];
}

- (UIButton *)slotButtonWithTitle:(NSString *)title {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.backgroundColor = [UIColor colorWithWhite:1 alpha:0.1];
    button.layer.cornerRadius = 10;
    button.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    return button;
}

- (void)reloadApplications {
    Class controllerClass = NSClassFromString(@"SBApplicationController");
    SEL sharedSelector = NSSelectorFromString(@"sharedInstance");
    id appController = [controllerClass respondsToSelector:sharedSelector]
        ? ((id (*)(id, SEL))objc_msgSend)(controllerClass, sharedSelector)
        : nil;
    SEL allAppsSelector = NSSelectorFromString(@"allInstalledApplications");
    id apps = [appController respondsToSelector:allAppsSelector]
        ? ((id (*)(id, SEL))objc_msgSend)(appController, allAppsSelector)
        : nil;

    NSMutableArray *results = [NSMutableArray array];
    for (id app in [apps isKindOfClass:NSArray.class] ? apps : @[]) {
        NSString *bundleID = [self valueForObject:app selector:@"bundleIdentifier"];
        NSString *name = [self valueForObject:app selector:@"displayName"];
        if (bundleID.length == 0 || name.length == 0 ||
            [bundleID isEqualToString:@"com.apple.springboard"] ||
            [bundleID isEqualToString:@"com.apple.Preferences"]) {
            continue;
        }
        [results addObject:@{@"name": name, @"bundleID": bundleID}];
    }
    [results sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
    }];
    self.applications = results;
    self.filteredApplications = results;
    [self.tableView reloadData];
    if (results.count == 0) {
        [self showError:@"SpringBoard did not return an installed-app list. The picker cannot continue."];
    }
}

- (NSString *)valueForObject:(id)object selector:(NSString *)selectorName {
    SEL selector = NSSelectorFromString(selectorName);
    if (![object respondsToSelector:selector]) {
        return nil;
    }
    id value = ((id (*)(id, SEL))objc_msgSend)(object, selector);
    return [value isKindOfClass:NSString.class] ? value : nil;
}

- (void)selectFirstApp {
    self.activeSlot = 0;
    [self.searchBar becomeFirstResponder];
}

- (void)selectSecondApp {
    self.activeSlot = 1;
    [self.searchBar becomeFirstResponder];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.filteredApplications.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"AppCell"
                                                            forIndexPath:indexPath];
    NSDictionary *app = self.filteredApplications[indexPath.row];
    cell.backgroundColor = UIColor.clearColor;
    cell.textLabel.textColor = UIColor.whiteColor;
    cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.7 alpha:1];
    cell.textLabel.text = [NSString stringWithFormat:@"%@  (%@)",
                           app[@"name"], app[@"bundleID"]];
    cell.textLabel.font = [UIFont systemFontOfSize:13];
    cell.accessoryType = [self.selectedBundleIdentifiers containsObject:app[@"bundleID"]]
        ? UITableViewCellAccessoryCheckmark
        : UITableViewCellAccessoryNone;
    cell.tintColor = UIColor.systemBlueColor;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *app = self.filteredApplications[indexPath.row];
    NSMutableArray<NSString *> *selected = [self.selectedBundleIdentifiers mutableCopy];
    selected[self.activeSlot] = app[@"bundleID"];
    self.selectedBundleIdentifiers = selected;

    [self.firstAppButton setTitle:selected[0].length
                                      ? [NSString stringWithFormat:@"Left: %@", app[@"name"]]
                                      : @"Choose left app"
                           forState:UIControlStateNormal];
    [self.secondAppButton setTitle:selected[1].length
                                       ? [NSString stringWithFormat:@"Right: %@", app[@"name"]]
                                       : @"Choose right app"
                            forState:UIControlStateNormal];

    if (!selected[1 - self.activeSlot].length) {
        self.activeSlot = 1 - self.activeSlot;
    }
    [tableView reloadData];
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    if (searchText.length == 0) {
        self.filteredApplications = self.applications;
    } else {
        NSPredicate *predicate = [NSPredicate predicateWithBlock:^BOOL(NSDictionary *app,
                                                                       NSDictionary *bindings) {
            return [app[@"name"] localizedCaseInsensitiveContainsString:searchText] ||
                   [app[@"bundleID"] localizedCaseInsensitiveContainsString:searchText];
        }];
        self.filteredApplications = [self.applications filteredArrayUsingPredicate:predicate];
    }
    [self.tableView reloadData];
}

- (void)startSplit {
    if (self.selectedBundleIdentifiers.count != 2 ||
        self.selectedBundleIdentifiers[0].length == 0 ||
        self.selectedBundleIdentifiers[1].length == 0 ||
        [self.selectedBundleIdentifiers[0] isEqualToString:self.selectedBundleIdentifiers[1]]) {
        [self showError:@"Choose two different apps before launching split view."];
        return;
    }
    if (CGRectGetWidth(self.view.bounds) <= CGRectGetHeight(self.view.bounds)) {
        [self showError:@"Rotate the iPhone to landscape before launching side-by-side apps."];
        return;
    }

    [self.searchBar resignFirstResponder];
    self.startButton.enabled = NO;
    [self.startButton setTitle:@"Launching apps…" forState:UIControlStateNormal];

    UIApplication *springBoard = UIApplication.sharedApplication;
    [springBoard launchApplicationWithIdentifier:self.selectedBundleIdentifiers[0] suspended:NO];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [springBoard launchApplicationWithIdentifier:self.selectedBundleIdentifiers[1]
                                            suspended:NO];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            self.startButton.enabled = YES;
            [self.startButton setTitle:@"Launch Split View" forState:UIControlStateNormal];
            [self buildSceneHosts];
        });
    });
}

- (void)buildSceneHosts {
    FBSceneManager *manager = [NSClassFromString(@"FBSceneManager") respondsToSelector:@selector(sharedInstance)]
        ? [FBSceneManager sharedInstance]
        : nil;
    if (!manager) {
        [self showError:@"FrontBoard scene manager is unavailable on this iOS build."];
        return;
    }

    NSMutableDictionary<NSString *, FBScene *> *scenesByBundle = [NSMutableDictionary dictionary];
    [manager enumerateScenesWithBlock:^(FBScene *scene, BOOL *stop) {
        NSString *identifier = scene.identifier;
        for (NSString *bundleID in self.selectedBundleIdentifiers) {
            if ([identifier containsString:bundleID]) {
                scenesByBundle[bundleID] = scene;
            }
        }
    }];

    FBScene *leftScene = scenesByBundle[self.selectedBundleIdentifiers[0]];
    FBScene *rightScene = scenesByBundle[self.selectedBundleIdentifiers[1]];
    if (!leftScene || !rightScene) {
        [self showError:@"iOS did not expose both app scenes. At least one app may not support this prototype."];
        return;
    }

    self.showingStage = YES;
    self.searchBar.hidden = YES;
    self.tableView.hidden = YES;
    self.firstAppButton.hidden = YES;
    self.secondAppButton.hidden = YES;
    self.startButton.hidden = YES;

    self.stageView = [[UIView alloc] initWithFrame:CGRectZero];
    self.stageView.translatesAutoresizingMaskIntoConstraints = NO;
    self.stageView.backgroundColor = [UIColor colorWithWhite:0.02 alpha:1];
    [self.view addSubview:self.stageView];
    [NSLayoutConstraint activateConstraints:@[
        [self.stageView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:12],
        [self.stageView.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:8],
        [self.stageView.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-8],
        [self.stageView.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-8],
    ]];

    UISceneLayerHostView *leftHost = [self hostViewForScene:leftScene label:@"left app"];
    UISceneLayerHostView *rightHost = [self hostViewForScene:rightScene label:@"right app"];
    if (!leftHost || !rightHost) {
        [self showError:@"The app scenes were found, but iOS could not create both live scene hosts."];
        return;
    }

    leftHost.translatesAutoresizingMaskIntoConstraints = NO;
    rightHost.translatesAutoresizingMaskIntoConstraints = NO;
    leftHost.clipsToBounds = YES;
    rightHost.clipsToBounds = YES;
    [self.stageView addSubview:leftHost];
    [self.stageView addSubview:rightHost];

    UIView *divider = [[UIView alloc] initWithFrame:CGRectZero];
    divider.translatesAutoresizingMaskIntoConstraints = NO;
    divider.backgroundColor = [UIColor colorWithWhite:1 alpha:0.25];
    [self.stageView addSubview:divider];

    self.stageCloseButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.stageCloseButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.stageCloseButton setTitle:@"Close Split View" forState:UIControlStateNormal];
    [self.stageCloseButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.stageCloseButton.backgroundColor = [UIColor colorWithWhite:0 alpha:0.72];
    self.stageCloseButton.layer.cornerRadius = 9;
    [self.stageCloseButton addTarget:self
                              action:@selector(closePicker)
                    forControlEvents:UIControlEventTouchUpInside];
    [self.stageView addSubview:self.stageCloseButton];

    [NSLayoutConstraint activateConstraints:@[
        [leftHost.leadingAnchor constraintEqualToAnchor:self.stageView.leadingAnchor],
        [leftHost.topAnchor constraintEqualToAnchor:self.stageView.topAnchor],
        [leftHost.bottomAnchor constraintEqualToAnchor:self.stageView.bottomAnchor],
        [leftHost.widthAnchor constraintEqualToAnchor:self.stageView.widthAnchor multiplier:0.5
                                             constant:-1],
        [rightHost.trailingAnchor constraintEqualToAnchor:self.stageView.trailingAnchor],
        [rightHost.topAnchor constraintEqualToAnchor:self.stageView.topAnchor],
        [rightHost.bottomAnchor constraintEqualToAnchor:self.stageView.bottomAnchor],
        [rightHost.widthAnchor constraintEqualToAnchor:self.stageView.widthAnchor multiplier:0.5
                                              constant:-1],
        [divider.centerXAnchor constraintEqualToAnchor:self.stageView.centerXAnchor],
        [divider.topAnchor constraintEqualToAnchor:self.stageView.topAnchor],
        [divider.bottomAnchor constraintEqualToAnchor:self.stageView.bottomAnchor],
        [divider.widthAnchor constraintEqualToConstant:2],
        [self.stageCloseButton.topAnchor constraintEqualToAnchor:self.stageView.topAnchor constant:8],
        [self.stageCloseButton.trailingAnchor constraintEqualToAnchor:self.stageView.trailingAnchor constant:-8],
        [self.stageCloseButton.heightAnchor constraintEqualToConstant:36],
    ]];
}

- (UISceneLayerHostView *)hostViewForScene:(FBScene *)scene label:(NSString *)label {
    Class hostClass = NSClassFromString(@"_UISceneLayerHostContainerView");
    if (!hostClass) {
        return nil;
    }
    UISceneLayerHostView *host = nil;
    SEL sceneInitializer = NSSelectorFromString(@"initWithScene:debugDescription:");
    if ([hostClass instancesRespondToSelector:sceneInitializer]) {
        host = ((id (*)(id, SEL, id, id))objc_msgSend)(
            [hostClass alloc], sceneInitializer, scene, [@"SplitScreen " stringByAppendingString:label]);
    } else {
        SEL fallbackInitializer = NSSelectorFromString(@"initWithScene:");
        if ([hostClass instancesRespondToSelector:fallbackInitializer]) {
            host = ((id (*)(id, SEL, id))objc_msgSend)([hostClass alloc], fallbackInitializer, scene);
        }
    }

    Class contextClass = NSClassFromString(@"UIScenePresentationContext");
    SEL contextInitializer = NSSelectorFromString(@"_initWithDefaultValues");
    SEL setContext = NSSelectorFromString(@"_setPresentationContext:");
    if (host && contextClass && [contextClass instancesRespondToSelector:contextInitializer] &&
        [host respondsToSelector:setContext]) {
        id context = ((id (*)(id, SEL))objc_msgSend)([contextClass alloc], contextInitializer);
        ((void (*)(id, SEL, id))objc_msgSend)(host, setContext, context);
    }
    return host;
}

- (void)showError:(NSString *)message {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIAlertController *alert =
            [UIAlertController alertControllerWithTitle:@"SplitScreen Prototype"
                                                message:message
                                         preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK"
                                                  style:UIAlertActionStyleDefault
                                                handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    });
}

- (void)closePicker {
    SPSplitPickerVisible = NO;
    SPSplitWindow.hidden = YES;
    self.showingStage = NO;
}

@end

static void SPShowPicker(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (SPSplitPickerVisible) {
            return;
        }
        SPSplitPickerVisible = YES;
        if (!SPSplitWindow) {
            SPSplitWindow = [[SplitScreenWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
            SPSplitWindow.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                                             UIViewAutoresizingFlexibleHeight;
            SPSplitWindow.rootViewController = [[SplitAppPickerController alloc] init];
            SPSplitWindow.windowLevel = UIWindowLevelAlert + 10;
            SPSplitWindow.backgroundColor = UIColor.clearColor;
        }
        [SPSplitWindow makeKeyAndVisible];
    });
}

%hook SBHomeHardwareButton

- (void)longPress:(id)gestureRecognizer {
    SPShowPicker();
}

%end

%ctor {
    if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) {
        %init;
    }
}
