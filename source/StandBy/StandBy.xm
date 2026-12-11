#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>

static NSString *const SBPreferencesDomain = @"com.pushpadevie5.standby";
static NSString *const SBPhotoPreferenceKey = @"StandbyPhotoData";
static NSString *const SBPreferencesChangedNotification =
    @"com.pushpadevie5.standby/preferences-changed";

static void SBPreferencesChangedCallback(CFNotificationCenterRef center,
                                         void *observer,
                                         CFStringRef name,
                                         const void *object,
                                         CFDictionaryRef userInfo);

@interface SBStandbyController : UIViewController
@end

@interface SBStandbyWindow : UIWindow
@end

static SBStandbyWindow *SBWindow;

@implementation SBStandbyWindow

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hitView = [super hitTest:point withEvent:event];
    if (hitView == self.rootViewController.view) {
        return nil;
    }
    return hitView;
}

@end

@interface SBStandbyController ()
@property(nonatomic, strong) UIView *standbyView;
@property(nonatomic, strong) UILabel *clockLabel;
@property(nonatomic, strong) UILabel *dateLabel;
@property(nonatomic, strong) UILabel *chargingLabel;
@property(nonatomic, strong) UIImageView *photoView;
@property(nonatomic, strong) NSTimer *refreshTimer;
@property(nonatomic, strong) NSData *displayedPhotoData;
@property(nonatomic, assign) BOOL standbyVisible;
@property(nonatomic, assign) BOOL priorIdleTimerDisabled;
@property(nonatomic, assign) BOOL idleTimerAdjusted;
- (void)refreshDisplay;
@end

@implementation SBStandbyController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;
    self.view.userInteractionEnabled = YES;
    [self createStandbyView];
    [UIDevice.currentDevice setBatteryMonitoringEnabled:YES];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(refreshDisplay)
                                                 name:UIDeviceOrientationDidChangeNotification
                                               object:nil];
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    (__bridge const void *)(self),
                                    SBPreferencesChangedCallback,
                                    (__bridge CFStringRef)SBPreferencesChangedNotification,
                                    NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);

    [self refreshDisplay];
    self.refreshTimer = [NSTimer scheduledTimerWithTimeInterval:1
                                                         target:self
                                                       selector:@selector(refreshDisplay)
                                                       userInfo:nil
                                                        repeats:YES];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    CFNotificationCenterRemoveObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                       (__bridge const void *)(self),
                                       (__bridge CFStringRef)SBPreferencesChangedNotification,
                                       NULL);
    [self.refreshTimer invalidate];
    if (self.idleTimerAdjusted) {
        UIApplication.sharedApplication.idleTimerDisabled = self.priorIdleTimerDisabled;
    }
}

- (void)createStandbyView {
    self.standbyView = [[UIView alloc] initWithFrame:self.view.bounds];
    self.standbyView.backgroundColor = [UIColor colorWithRed:0.015
                                                      green:0.02
                                                       blue:0.035
                                                      alpha:1.0];
    self.standbyView.hidden = YES;
    self.standbyView.userInteractionEnabled = NO;
    [self.view addSubview:self.standbyView];

    self.clockLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.clockLabel.textColor = [UIColor colorWithRed:1.0 green:0.28 blue:0.32 alpha:1.0];
    self.clockLabel.font = [UIFont monospacedDigitSystemFontOfSize:82
                                                           weight:UIFontWeightLight];
    self.clockLabel.textAlignment = NSTextAlignmentCenter;
    self.clockLabel.adjustsFontSizeToFitWidth = YES;
    self.clockLabel.minimumScaleFactor = 0.6;
    [self.standbyView addSubview:self.clockLabel];

    self.dateLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.dateLabel.textColor = [UIColor colorWithWhite:0.9 alpha:0.9];
    self.dateLabel.font = [UIFont systemFontOfSize:24 weight:UIFontWeightRegular];
    self.dateLabel.textAlignment = NSTextAlignmentCenter;
    [self.standbyView addSubview:self.dateLabel];

    self.chargingLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.chargingLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
    self.chargingLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    self.chargingLabel.textAlignment = NSTextAlignmentCenter;
    [self.standbyView addSubview:self.chargingLabel];

    self.photoView = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.photoView.contentMode = UIViewContentModeScaleAspectFill;
    self.photoView.clipsToBounds = YES;
    self.photoView.layer.cornerRadius = 14;
    self.photoView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.06];
    self.photoView.hidden = YES;
    [self.standbyView addSubview:self.photoView];
}

- (BOOL)isChargingInLandscape {
    UIDeviceBatteryState state = UIDevice.currentDevice.batteryState;
    BOOL charging = state == UIDeviceBatteryStateCharging || state == UIDeviceBatteryStateFull;
    BOOL landscape = CGRectGetWidth(self.view.bounds) > CGRectGetHeight(self.view.bounds);
    return charging && landscape;
}

- (void)refreshDisplay {
    if (!self.standbyView) {
        return;
    }

    BOOL shouldShow = [self isChargingInLandscape];
    if (self.standbyVisible != shouldShow) {
        if (shouldShow) {
            self.priorIdleTimerDisabled = UIApplication.sharedApplication.idleTimerDisabled;
            UIApplication.sharedApplication.idleTimerDisabled = YES;
            self.idleTimerAdjusted = YES;
        } else if (self.idleTimerAdjusted) {
            UIApplication.sharedApplication.idleTimerDisabled = self.priorIdleTimerDisabled;
            self.idleTimerAdjusted = NO;
        }
        self.standbyVisible = shouldShow;
        self.standbyView.hidden = !shouldShow;
        self.view.backgroundColor = shouldShow ? UIColor.blackColor : UIColor.clearColor;
        [self.view setNeedsLayout];
    }

    if (self.standbyVisible) {
        [self updateStandbyContent];
    }
}

- (void)updateStandbyContent {
    NSDateFormatter *timeFormatter = [[NSDateFormatter alloc] init];
    timeFormatter.dateFormat = [NSDateFormatter dateFormatFromTemplate:@"j:mm"
                                                               options:0
                                                                locale:NSLocale.currentLocale];
    self.clockLabel.text = [timeFormatter stringFromDate:NSDate.date];

    NSDateFormatter *dateFormatter = [[NSDateFormatter alloc] init];
    dateFormatter.dateFormat = @"EEEE, MMMM d";
    self.dateLabel.text = [dateFormatter stringFromDate:NSDate.date];

    UIDevice *device = UIDevice.currentDevice;
    self.chargingLabel.text = device.batteryLevel >= 0
        ? [NSString stringWithFormat:@"Charging  •  %.0f%%", device.batteryLevel * 100]
        : @"Charging";

    NSData *photoData = CFBridgingRelease(CFPreferencesCopyAppValue(
        (__bridge CFStringRef)SBPhotoPreferenceKey,
        (__bridge CFStringRef)SBPreferencesDomain));
    if (![photoData isEqualToData:self.displayedPhotoData]) {
        self.displayedPhotoData = photoData;
        self.photoView.image = photoData ? [UIImage imageWithData:photoData] : nil;
        [self.view setNeedsLayout];
    }
    self.photoView.hidden = (self.photoView.image == nil);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = CGRectGetWidth(self.view.bounds);
    CGFloat height = CGRectGetHeight(self.view.bounds);
    self.standbyView.frame = self.view.bounds;

    CGFloat sidePadding = MAX(28, width * 0.055);
    CGFloat contentHeight = MIN(height - 36, 330);
    CGFloat contentTop = (height - contentHeight) / 2.0;
    if (self.photoView.image) {
        CGFloat photoWidth = MIN(width * 0.39, contentHeight * 0.92);
        CGFloat photoHeight = MIN(contentHeight * 0.86, height - 48);
        CGFloat photoX = width - sidePadding - photoWidth;
        self.photoView.frame = CGRectMake(photoX,
                                          (height - photoHeight) / 2.0,
                                          photoWidth,
                                          photoHeight);
        CGFloat clockWidth = MAX(220, photoX - sidePadding * 1.4);
        self.clockLabel.frame = CGRectMake(sidePadding,
                                           contentTop + contentHeight * 0.18,
                                           clockWidth,
                                           contentHeight * 0.42);
        self.dateLabel.frame = CGRectMake(sidePadding,
                                          CGRectGetMaxY(self.clockLabel.frame) + 2,
                                          clockWidth,
                                          42);
        self.chargingLabel.frame = CGRectMake(sidePadding,
                                              CGRectGetMaxY(self.dateLabel.frame) + 4,
                                              clockWidth,
                                              30);
    } else {
        self.photoView.frame = CGRectZero;
        self.clockLabel.frame = CGRectMake(sidePadding,
                                           height * 0.24,
                                           width - sidePadding * 2,
                                           height * 0.32);
        self.dateLabel.frame = CGRectMake(sidePadding,
                                          CGRectGetMaxY(self.clockLabel.frame),
                                          width - sidePadding * 2,
                                          42);
        self.chargingLabel.frame = CGRectMake(sidePadding,
                                              CGRectGetMaxY(self.dateLabel.frame) + 6,
                                              width - sidePadding * 2,
                                              30);
    }
}

@end

static void SBPreferencesChangedCallback(CFNotificationCenterRef center,
                                         void *observer,
                                         CFStringRef name,
                                         const void *object,
                                         CFDictionaryRef userInfo) {
    SBStandbyController *controller = (__bridge SBStandbyController *)observer;
    dispatch_async(dispatch_get_main_queue(), ^{
        [controller refreshDisplay];
    });
}

%ctor {
    if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                if (SBWindow != nil) {
                    return;
                }
                SBStandbyWindow *window =
                    [[SBStandbyWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
                window.rootViewController = [[SBStandbyController alloc] init];
                window.windowLevel = UIWindowLevelStatusBar + 1;
                window.backgroundColor = UIColor.clearColor;
                window.userInteractionEnabled = YES;
                SBWindow = window;
                window.hidden = NO;
            });
        });
    }
}
