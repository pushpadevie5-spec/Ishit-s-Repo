#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>

@interface PSListController : UIViewController
- (NSArray *)specifiers;
@end

@interface NSRootListController : PSListController
@property(nonatomic, strong) UISwitch *summarySwitch;
@property(nonatomic, strong) UISegmentedControl *providerControl;
@property(nonatomic, strong) UILabel *statusLabel;
@end

static NSString *const NSPrefDomain = @"com.pushpadevie5.notificationsummary";
static NSString *const NSEnabledKey = @"Enabled";
static NSString *const NSProviderKey = @"Provider";
static NSString *const NSChangedNotification =
    @"com.pushpadevie5.notificationsummary/preferences-changed";
static NSString *const NSForgetKeyNotification =
    @"com.pushpadevie5.notificationsummary/forget-key";

@implementation NSRootListController

- (NSArray *)specifiers {
    return @[];
}

- (void)loadView {
    self.view = [[UIView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Notification Summary";

    UILabel *description = [[UILabel alloc] initWithFrame:CGRectZero];
    description.translatesAutoresizingMaskIntoConstraints = NO;
    description.numberOfLines = 0;
    description.textColor = UIColor.secondaryLabelColor;
    description.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    description.text = @"AI summaries are created for notification groups with multiple messages. When enabled, up to 8 recent titles and message bodies from the same app/thread are sent to the selected provider. Do not enable this for sensitive notifications.";
    [self.view addSubview:description];

    UILabel *enableLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    enableLabel.translatesAutoresizingMaskIntoConstraints = NO;
    enableLabel.text = @"Allow AI summaries";
    enableLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    [self.view addSubview:enableLabel];

    self.summarySwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    self.summarySwitch.translatesAutoresizingMaskIntoConstraints = NO;
    [self.summarySwitch addTarget:self
                           action:@selector(toggleSummaries:)
                 forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:self.summarySwitch];

    UILabel *providerLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    providerLabel.translatesAutoresizingMaskIntoConstraints = NO;
    providerLabel.text = @"AI provider";
    providerLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    [self.view addSubview:providerLabel];

    self.providerControl = [[UISegmentedControl alloc] initWithItems:@[@"Gemini", @"Groq"]];
    self.providerControl.translatesAutoresizingMaskIntoConstraints = NO;
    [self.providerControl addTarget:self
                             action:@selector(changeProvider:)
                   forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:self.providerControl];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.textColor = UIColor.secondaryLabelColor;
    self.statusLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    [self.view addSubview:self.statusLabel];

    UIButton *forgetButton = [UIButton buttonWithType:UIButtonTypeSystem];
    forgetButton.translatesAutoresizingMaskIntoConstraints = NO;
    [forgetButton setTitle:@"Forget API key" forState:UIControlStateNormal];
    [forgetButton setTitleColor:UIColor.systemRedColor forState:UIControlStateNormal];
    [forgetButton addTarget:self
                     action:@selector(forgetAPIKey)
           forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:forgetButton];

    UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [description.topAnchor constraintEqualToAnchor:safeArea.topAnchor constant:24],
        [description.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:20],
        [description.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-20],
        [enableLabel.topAnchor constraintEqualToAnchor:description.bottomAnchor constant:24],
        [enableLabel.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:20],
        [self.summarySwitch.centerYAnchor constraintEqualToAnchor:enableLabel.centerYAnchor],
        [self.summarySwitch.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-20],
        [providerLabel.topAnchor constraintEqualToAnchor:enableLabel.bottomAnchor constant:28],
        [providerLabel.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:20],
        [self.providerControl.topAnchor constraintEqualToAnchor:providerLabel.bottomAnchor constant:10],
        [self.providerControl.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:20],
        [self.providerControl.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-20],
        [self.statusLabel.topAnchor constraintEqualToAnchor:self.providerControl.bottomAnchor constant:20],
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:20],
        [self.statusLabel.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-20],
        [forgetButton.topAnchor constraintEqualToAnchor:self.statusLabel.bottomAnchor constant:18],
        [forgetButton.centerXAnchor constraintEqualToAnchor:safeArea.centerXAnchor],
    ]];

    [self refreshControls];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshControls];
}

- (void)refreshControls {
    BOOL enabled = [self preferenceValueForKey:NSEnabledKey] != nil
        ? [[self preferenceValueForKey:NSEnabledKey] boolValue]
        : NO;
    NSString *provider = [self preferenceValueForKey:NSProviderKey] ?: @"gemini";
    self.summarySwitch.on = enabled;
    self.providerControl.selectedSegmentIndex = [provider isEqualToString:@"groq"] ? 1 : 0;
    self.statusLabel.text = enabled
        ? @"The API key is requested securely in SpringBoard when needed and stored in its device keychain."
        : @"Summaries are off. Notification content will not be sent while this switch is off.";
}

- (id)preferenceValueForKey:(NSString *)key {
    return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,
                                                       (__bridge CFStringRef)NSPrefDomain));
}

- (void)toggleSummaries:(UISwitch *)sender {
    CFPreferencesSetAppValue((__bridge CFStringRef)NSEnabledKey,
                             sender.isOn ? kCFBooleanTrue : kCFBooleanFalse,
                             (__bridge CFStringRef)NSPrefDomain);
    [self saveAndNotify];
    [self refreshControls];
}

- (void)changeProvider:(UISegmentedControl *)sender {
    NSString *provider = sender.selectedSegmentIndex == 1 ? @"groq" : @"gemini";
    CFPreferencesSetAppValue((__bridge CFStringRef)NSProviderKey,
                             (__bridge CFStringRef)provider,
                             (__bridge CFStringRef)NSPrefDomain);
    [self saveAndNotify];
}

- (void)forgetAPIKey {
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"Forget API key?"
                                            message:@"The saved key will be deleted from SpringBoard’s keychain."
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Forget"
                                              style:UIAlertActionStyleDestructive
                                            handler:^(__unused UIAlertAction *action) {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             (__bridge CFStringRef)NSForgetKeyNotification,
                                             NULL,
                                             NULL,
                                             true);
        self.statusLabel.text = @"The key will be removed by SpringBoard.";
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)saveAndNotify {
    if (!CFPreferencesAppSynchronize((__bridge CFStringRef)NSPrefDomain)) {
        self.statusLabel.text = @"Could not save this setting.";
        return;
    }
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)NSChangedNotification,
                                         NULL,
                                         NULL,
                                         true);
}

@end
