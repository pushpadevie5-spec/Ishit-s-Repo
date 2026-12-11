#import <UIKit/UIKit.h>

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
@property(nonatomic, assign) BOOL expanded;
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

    [UIDevice.currentDevice setBatteryMonitoringEnabled:YES];
    [self updateDetails];
    [NSTimer scheduledTimerWithTimeInterval:30
                                     target:self
                                   selector:@selector(updateDetails)
                                   userInfo:nil
                                    repeats:YES];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.expanded ? 250 : 132;
    CGFloat height = self.expanded ? 62 : 30;
    self.island.frame = CGRectMake((CGRectGetWidth(self.view.bounds) - width) / 2.0,
                                   5,
                                   width,
                                   height);
    self.island.layer.cornerRadius = height / 2.0;
    self.detailsLabel.frame = self.island.bounds;
}

- (void)toggleIsland {
    self.expanded = !self.expanded;
    [UIView animateWithDuration:0.25
                     animations:^{
                         [self.view setNeedsLayout];
                         [self.view layoutIfNeeded];
                         [self updateDetails];
                     }];
}

- (void)updateDetails {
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

@end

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
