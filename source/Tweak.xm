#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>

static NSString *const DNPreferencesDomain = @"com.pushpadevie5.dynamicnotch";
static NSString *const DNPhotoPreferenceKey = @"StandbyPhotoData";
static NSString *const DNPreferencesChangedNotification =
    @"com.pushpadevie5.dynamicnotch/preferences-changed";

static void DNPreferencesChangedCallback(CFNotificationCenterRef center,
                                         void *observer,
                                         CFStringRef name,
                                         const void *object,
                                         CFDictionaryRef userInfo);

@interface DNOverlayController : UIViewController
@end

@interface DNOverlayWindow : UIWindow
@end

static DNOverlayWindow *DNWindow;

@implementation DNOverlayWindow

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hitView = [super hitTest:point withEvent:event];
    if (hitView == self.rootViewController.view) {
        return nil;
    }
    return hitView;
}

@end

@interface DNOverlayController ()
@property(nonatomic, strong) UIView *island;
@property(nonatomic, strong) UILabel *detailsLabel;
@property(nonatomic, strong) UIView *standbyView;
@property(nonatomic, strong) UILabel *clockLabel;
@property(nonatomic, strong) UILabel *dateLabel;
@property(nonatomic, strong) UILabel *chargingLabel;
@property(nonatomic, strong) UIImageView *photoView;
@property(nonatomic, strong) NSTimer *refreshTimer;
@property(nonatomic, assign) BOOL expanded;
@property(nonatomic, assign) BOOL standbyVisible;
@property(nonatomic, assign) BOOL priorIdleTimerDisabled;
@property(nonatomic, assign) BOOL idleTimerAdjusted;
@property(nonatomic, strong) NSData *displayedPhotoData;
- (void)refreshDisplay;
@end

@implementation DNOverlayController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;
    self.view.userInteractionEnabled = YES;

    self.island = [[UIView alloc] initWithFrame:CGRectMake(0, 5, 132, 30)];
    self.island.backgroundColor = UIColor.blackColor;
    self.island.layer.cornerRadius = 15;
    self.island.layer.masksToBounds = YES;
    self.island.isAccessibilityElement = YES;
    self.island.accessibilityLabel = @"DynamicNotch";
    [self.view addSubview:self.island];

    self.detailsLabel = [[UILabel alloc] initWithFrame:self.island.bounds];
    self.detailsLabel.textColor = UIColor.whiteColor;
    self.detailsLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    self.detailsLabel.textAlignment = NSTextAlignmentCenter;
    [self.island addSubview:self.detailsLabel];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc]
        initWithTarget:self
                action:@selector(toggleIsland)];
    [self.island addGestureRecognizer:tap];

    [self createStandbyView];
    [UIDevice.currentDevice setBatteryMonitoringEnabled:YES];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(refreshDisplay)
                                                 name:UIDeviceOrientationDidChangeNotification
                                               object:nil];
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    (__bridge const void *)(self),
                                    DNPreferencesChangedCallback,
                                    (__bridge CFStringRef)DNPreferencesChangedNotification,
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
                                       (__bridge CFStringRef)DNPreferencesChangedNotification,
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
    UIDeviceBatteryState batteryState = UIDevice.currentDevice.batteryState;
    BOOL charging = batteryState == UIDeviceBatteryStateCharging ||
                    batteryState == UIDeviceBatteryStateFull;
    BOOL landscape = CGRectGetWidth(self.view.bounds) > CGRectGetHeight(self.view.bounds);
    return charging && landscape;
}

- (void)refreshDisplay {
    if (!self.island) {
        return;
    }

    BOOL shouldShowStandby = [self isChargingInLandscape];
    if (self.standbyVisible != shouldShowStandby) {
        if (shouldShowStandby) {
            self.priorIdleTimerDisabled = UIApplication.sharedApplication.idleTimerDisabled;
            UIApplication.sharedApplication.idleTimerDisabled = YES;
            self.idleTimerAdjusted = YES;
        } else if (self.idleTimerAdjusted) {
            UIApplication.sharedApplication.idleTimerDisabled = self.priorIdleTimerDisabled;
            self.idleTimerAdjusted = NO;
        }
        self.standbyVisible = shouldShowStandby;
        self.standbyView.hidden = !shouldShowStandby;
        self.island.hidden = shouldShowStandby;
        self.view.backgroundColor = shouldShowStandby ? UIColor.blackColor : UIColor.clearColor;
        [self.view setNeedsLayout];
    }

    if (self.standbyVisible) {
        [self updateStandbyContent];
    } else {
        [self updateIslandDetails];
    }
}

- (void)updateStandbyContent {
    NSDateFormatter *timeFormatter = [[NSDateFormatter alloc] init];
    timeFormatter.dateFormat = @"h:mm";
    self.clockLabel.text = [timeFormatter stringFromDate:NSDate.date];

    NSDateFormatter *dateFormatter = [[NSDateFormatter alloc] init];
    dateFormatter.dateFormat = @"EEEE, MMMM d";
    self.dateLabel.text = [dateFormatter stringFromDate:NSDate.date];

    UIDevice *device = UIDevice.currentDevice;
    NSString *chargeStatus = device.batteryLevel >= 0
        ? [NSString stringWithFormat:@"Charging  •  %.0f%%",
                                     device.batteryLevel * 100]
        : @"Charging";
    self.chargingLabel.text = chargeStatus;

    NSData *photoData = CFBridgingRelease(CFPreferencesCopyAppValue(
        (__bridge CFStringRef)DNPhotoPreferenceKey,
        (__bridge CFStringRef)DNPreferencesDomain));
    if (![photoData isEqualToData:self.displayedPhotoData]) {
        self.displayedPhotoData = photoData;
        self.photoView.image = photoData ? [UIImage imageWithData:photoData] : nil;
    }
    self.photoView.hidden = (self.photoView.image == nil);
}

- (void)toggleIsland {
    self.expanded = !self.expanded;
    [UIView animateWithDuration:0.25
                     animations:^{
                         [self.view setNeedsLayout];
                         [self.view layoutIfNeeded];
                         [self updateIslandDetails];
                     }];
}

- (void)updateIslandDetails {
    if (!self.island) {
        return;
    }

    if (!self.expanded) {
        self.detailsLabel.text = @"●  DynamicNotch";
        return;
    }

    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.dateFormat = @"h:mm a";
    NSString *time = [formatter stringFromDate:NSDate.date];
    float batteryLevel = UIDevice.currentDevice.batteryLevel;
    NSString *battery = batteryLevel >= 0
        ? [NSString stringWithFormat:@"Battery %.0f%%", batteryLevel * 100]
        : @"Battery status unavailable";
    self.detailsLabel.text = [NSString stringWithFormat:@"%@   •   %@", time, battery];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat viewWidth = CGRectGetWidth(self.view.bounds);
    CGFloat viewHeight = CGRectGetHeight(self.view.bounds);
    CGFloat islandWidth = self.expanded ? 250 : 132;
    CGFloat islandHeight = self.expanded ? 62 : 30;
    self.island.frame = CGRectMake((viewWidth - islandWidth) / 2.0,
                                   5,
                                   islandWidth,
                                   islandHeight);
    self.island.layer.cornerRadius = islandHeight / 2.0;
    self.detailsLabel.frame = self.island.bounds;

    self.standbyView.frame = self.view.bounds;
    CGFloat sidePadding = MAX(28, viewWidth * 0.055);
    CGFloat contentHeight = MIN(viewHeight - 36, 330);
    CGFloat contentTop = (viewHeight - contentHeight) / 2.0;

    if (self.photoView.image) {
        CGFloat photoWidth = MIN(viewWidth * 0.39, contentHeight * 0.92);
        CGFloat photoHeight = MIN(contentHeight * 0.86, viewHeight - 48);
        CGFloat photoX = viewWidth - sidePadding - photoWidth;
        self.photoView.frame = CGRectMake(photoX,
                                          (viewHeight - photoHeight) / 2.0,
                                          photoWidth,
                                          photoHeight);
        CGFloat clockAreaWidth = MAX(220, photoX - sidePadding * 1.4);
        self.clockLabel.frame = CGRectMake(sidePadding,
                                           contentTop + contentHeight * 0.18,
                                           clockAreaWidth,
                                           contentHeight * 0.42);
        self.dateLabel.frame = CGRectMake(sidePadding,
                                          CGRectGetMaxY(self.clockLabel.frame) + 2,
                                          clockAreaWidth,
                                          42);
        self.chargingLabel.frame = CGRectMake(sidePadding,
                                              CGRectGetMaxY(self.dateLabel.frame) + 4,
                                              clockAreaWidth,
                                              30);
    } else {
        self.photoView.frame = CGRectZero;
        self.clockLabel.frame = CGRectMake(sidePadding,
                                           viewHeight * 0.24,
                                           viewWidth - sidePadding * 2,
                                           viewHeight * 0.32);
        self.dateLabel.frame = CGRectMake(sidePadding,
                                          CGRectGetMaxY(self.clockLabel.frame),
                                          viewWidth - sidePadding * 2,
                                          42);
        self.chargingLabel.frame = CGRectMake(sidePadding,
                                              CGRectGetMaxY(self.dateLabel.frame) + 6,
                                              viewWidth - sidePadding * 2,
                                              30);
    }
}

@end

static void DNPreferencesChangedCallback(CFNotificationCenterRef center,
                                         void *observer,
                                         CFStringRef name,
                                         const void *object,
                                         CFDictionaryRef userInfo) {
    DNOverlayController *controller = (__bridge DNOverlayController *)observer;
    dispatch_async(dispatch_get_main_queue(), ^{
        [controller refreshDisplay];
    });
}

%ctor {
    if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                if (DNWindow != nil) {
                    return;
                }
                DNOverlayWindow *window =
                    [[DNOverlayWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
                window.rootViewController = [[DNOverlayController alloc] init];
                window.windowLevel = UIWindowLevelStatusBar + 1;
                window.backgroundColor = UIColor.clearColor;
                window.userInteractionEnabled = YES;
                DNWindow = window;
                window.hidden = NO;
            });
        });
    }
}
