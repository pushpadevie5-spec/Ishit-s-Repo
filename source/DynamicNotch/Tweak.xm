#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <dlfcn.h>

typedef void (*DNGetNowPlayingInfo)(dispatch_queue_t queue,
                                    void (^completion)(CFDictionaryRef));
typedef Boolean (*DNSendMediaCommand)(NSInteger command, NSDictionary *userInfo);

static void *DNMediaRemoteHandle;
static DNGetNowPlayingInfo DNGetNowPlayingInfoFunction;
static DNSendMediaCommand DNSendMediaCommandFunction;
static CFStringRef DNTitleKey;
static CFStringRef DNArtistKey;
static CFStringRef DNArtworkKey;
static CFStringRef DNPlaybackRateKey;

@interface DNOverlayController : UIViewController <UIGestureRecognizerDelegate>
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
@property(nonatomic, strong) UIImageView *compactArtworkView;
@property(nonatomic, strong) UILabel *compactTitleLabel;
@property(nonatomic, strong) UILabel *compactFallbackLabel;
@property(nonatomic, strong) UIImageView *expandedArtworkView;
@property(nonatomic, strong) UILabel *titleLabel;
@property(nonatomic, strong) UILabel *artistLabel;
@property(nonatomic, strong) UILabel *detailsLabel;
@property(nonatomic, strong) UIButton *previousButton;
@property(nonatomic, strong) UIButton *playPauseButton;
@property(nonatomic, strong) UIButton *nextButton;
@property(nonatomic, strong) UITapGestureRecognizer *tapGesture;
@property(nonatomic, strong) NSTimer *refreshTimer;
@property(nonatomic, copy) NSString *trackTitle;
@property(nonatomic, copy) NSString *trackArtist;
@property(nonatomic, strong) UIImage *artwork;
@property(nonatomic, assign) BOOL hasTrack;
@property(nonatomic, assign) BOOL playing;
@property(nonatomic, assign) BOOL expanded;
- (void)refreshNowPlayingInfo;
@end

@implementation DNOverlayController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;
    self.view.userInteractionEnabled = YES;
    [self createIsland];
    [UIDevice.currentDevice setBatteryMonitoringEnabled:YES];
    [self refreshNowPlayingInfo];
    [self updateDetails];
    self.refreshTimer = [NSTimer scheduledTimerWithTimeInterval:3.0
                                                         target:self
                                                       selector:@selector(refreshNowPlayingInfo)
                                                       userInfo:nil
                                                        repeats:YES];
}

- (void)dealloc {
    [self.refreshTimer invalidate];
}

- (UIButton *)buttonWithTitle:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    button.layer.cornerRadius = 19;
    button.tintColor = UIColor.whiteColor;
    button.titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightMedium];
    [button setTitle:title forState:UIControlStateNormal];
    [button addTarget:self
               action:action
     forControlEvents:UIControlEventTouchUpInside];
    [self.island addSubview:button];
    return button;
}

- (void)createIsland {
    self.island = [[UIView alloc] initWithFrame:CGRectZero];
    self.island.backgroundColor = UIColor.blackColor;
    self.island.layer.masksToBounds = YES;
    self.island.layer.cornerRadius = 19;
    [self.view addSubview:self.island];

    self.compactArtworkView = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.compactArtworkView.contentMode = UIViewContentModeScaleAspectFill;
    self.compactArtworkView.clipsToBounds = YES;
    self.compactArtworkView.layer.cornerRadius = 13;
    self.compactArtworkView.hidden = YES;
    [self.island addSubview:self.compactArtworkView];

    self.compactTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.compactTitleLabel.textColor = UIColor.whiteColor;
    self.compactTitleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    self.compactTitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.compactTitleLabel.hidden = YES;
    [self.island addSubview:self.compactTitleLabel];

    self.compactFallbackLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.compactFallbackLabel.text = @"●  DynamicNotch";
    self.compactFallbackLabel.textColor = UIColor.whiteColor;
    self.compactFallbackLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    self.compactFallbackLabel.textAlignment = NSTextAlignmentCenter;
    [self.island addSubview:self.compactFallbackLabel];

    self.expandedArtworkView = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.expandedArtworkView.contentMode = UIViewContentModeScaleAspectFill;
    self.expandedArtworkView.clipsToBounds = YES;
    self.expandedArtworkView.layer.cornerRadius = 10;
    self.expandedArtworkView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.1];
    [self.island addSubview:self.expandedArtworkView];

    self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.titleLabel.textColor = UIColor.whiteColor;
    self.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.island addSubview:self.titleLabel];

    self.artistLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.artistLabel.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
    self.artistLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    self.artistLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self.island addSubview:self.artistLabel];

    self.detailsLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.detailsLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
    self.detailsLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    self.detailsLabel.textAlignment = NSTextAlignmentRight;
    [self.island addSubview:self.detailsLabel];

    self.previousButton = [self buttonWithTitle:@"|◀" action:@selector(previousTrack)];
    self.playPauseButton = [self buttonWithTitle:@"▶" action:@selector(togglePlayback)];
    self.nextButton = [self buttonWithTitle:@"▶|" action:@selector(nextTrack)];

    self.tapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                              action:@selector(toggleIsland)];
    self.tapGesture.delegate = self;
    [self.island addGestureRecognizer:self.tapGesture];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
       shouldReceiveTouch:(UITouch *)touch {
    UIView *view = touch.view;
    while (view && view != self.island) {
        if ([view isKindOfClass:UIButton.class]) {
            return NO;
        }
        view = view.superview;
    }
    return YES;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat screenWidth = CGRectGetWidth(self.view.bounds);
    CGFloat expandedWidth = self.hasTrack ? 340 : 260;
    CGFloat width = self.expanded ? MIN(screenWidth - 24, expandedWidth) : 164;
    CGFloat height = self.expanded ? (self.hasTrack ? 126 : 64) : 38;
    self.island.frame = CGRectMake((screenWidth - width) / 2.0, 5, width, height);
    self.island.layer.cornerRadius = height / 2.0;

    if (!self.expanded) {
        self.expandedArtworkView.hidden = YES;
        self.titleLabel.hidden = YES;
        self.artistLabel.hidden = YES;
        self.detailsLabel.hidden = YES;
        self.previousButton.hidden = YES;
        self.playPauseButton.hidden = YES;
        self.nextButton.hidden = YES;
        CGFloat side = 28;
        self.compactArtworkView.frame = CGRectMake(6, 5, side, side);
        self.compactTitleLabel.frame = CGRectMake(40, 0, width - 48, height);
        self.compactFallbackLabel.frame = self.island.bounds;
        return;
    }

    if (!self.hasTrack) {
        self.expandedArtworkView.hidden = YES;
        self.titleLabel.hidden = YES;
        self.artistLabel.hidden = YES;
        self.detailsLabel.hidden = NO;
        self.previousButton.hidden = YES;
        self.playPauseButton.hidden = YES;
        self.nextButton.hidden = YES;
        self.detailsLabel.frame = CGRectMake(12, 0, width - 24, height);
        return;
    }

    self.expandedArtworkView.hidden = NO;
    self.titleLabel.hidden = NO;
    self.artistLabel.hidden = NO;
    self.detailsLabel.hidden = NO;
    self.previousButton.hidden = NO;
    self.playPauseButton.hidden = NO;
    self.nextButton.hidden = NO;

    CGFloat artworkSide = 48;
    self.expandedArtworkView.frame = CGRectMake(12, 12, artworkSide, artworkSide);
    self.titleLabel.frame = CGRectMake(70, 13, width - 82, 21);
    self.artistLabel.frame = CGRectMake(70, 36, width - 82, 19);
    self.detailsLabel.frame = CGRectMake(width - 62, height - 23, 50, 16);
    CGFloat buttonY = height - 48;
    self.previousButton.frame = CGRectMake(width / 2.0 - 91, buttonY, 38, 38);
    self.playPauseButton.frame = CGRectMake(width / 2.0 - 19, buttonY, 38, 38);
    self.nextButton.frame = CGRectMake(width / 2.0 + 53, buttonY, 38, 38);
}

- (void)toggleIsland {
    self.expanded = !self.expanded;
    [self updateDetails];
    [UIView animateWithDuration:0.22
                     animations:^{
                         [self.view setNeedsLayout];
                         [self.view layoutIfNeeded];
                     }];
}

- (void)refreshNowPlayingInfo {
    if (!DNGetNowPlayingInfoFunction) {
        return;
    }
    DNGetNowPlayingInfoFunction(dispatch_get_main_queue(), ^(CFDictionaryRef information) {
        NSDictionary *info = (__bridge NSDictionary *)information;
        NSString *title = info[(__bridge id)DNTitleKey];
        NSString *artist = info[(__bridge id)DNArtistKey];
        NSData *artworkData = info[(__bridge id)DNArtworkKey];
        NSNumber *playbackRate = info[(__bridge id)DNPlaybackRateKey];
        BOOL hasTrack = [title isKindOfClass:NSString.class] && title.length > 0;
        UIImage *artwork = [artworkData isKindOfClass:NSData.class]
            ? [UIImage imageWithData:artworkData]
            : nil;

        self.hasTrack = hasTrack;
        self.trackTitle = hasTrack ? title : nil;
        self.trackArtist = [artist isKindOfClass:NSString.class] ? artist : @"";
        self.artwork = artwork;
        self.playing = playbackRate ? playbackRate.doubleValue > 0 : NO;
        [self updateDetails];
        [self.view setNeedsLayout];
    });
}

- (void)updateDetails {
    if (!self.island) {
        return;
    }
    self.compactArtworkView.image = self.artwork;
    self.compactArtworkView.hidden = !self.hasTrack || !self.artwork;
    self.compactTitleLabel.text = self.trackTitle ?: @"";
    self.compactTitleLabel.hidden = !self.hasTrack;
    self.compactFallbackLabel.hidden = self.hasTrack;

    self.expandedArtworkView.image = self.artwork;
    self.titleLabel.text = self.trackTitle ?: @"";
    self.artistLabel.text = self.trackArtist.length ? self.trackArtist : @"Now Playing";
    self.playPauseButton.titleLabel.font = [UIFont systemFontOfSize:18
                                                             weight:UIFontWeightSemibold];
    [self.playPauseButton setTitle:self.playing ? @"Ⅱ" : @"▶"
                          forState:UIControlStateNormal];

    if (self.hasTrack) {
        self.detailsLabel.text = @"";
    } else {
        NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
        formatter.dateFormat = @"h:mm a";
        NSString *time = [formatter stringFromDate:NSDate.date];
        float batteryLevel = UIDevice.currentDevice.batteryLevel;
        NSString *battery = batteryLevel >= 0
            ? [NSString stringWithFormat:@"Battery %.0f%%", batteryLevel * 100]
            : @"Battery status unavailable";
        self.detailsLabel.text = [NSString stringWithFormat:@"%@   •   %@", time, battery];
    }
}

- (void)sendMediaCommand:(NSInteger)command {
    if (DNSendMediaCommandFunction) {
        DNSendMediaCommandFunction(command, nil);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [self refreshNowPlayingInfo];
        });
    }
}

- (void)previousTrack {
    [self sendMediaCommand:5];
}

- (void)togglePlayback {
    [self sendMediaCommand:2];
}

- (void)nextTrack {
    [self sendMediaCommand:4];
}

@end

static CFStringRef DNResolveMediaKey(const char *symbolName) {
    CFStringRef *key = (CFStringRef *)dlsym(DNMediaRemoteHandle, symbolName);
    return key ? *key : NULL;
}

%ctor {
    if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) {
        return;
    }
    DNMediaRemoteHandle =
        dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",
              RTLD_LAZY | RTLD_LOCAL);
    if (DNMediaRemoteHandle) {
        DNGetNowPlayingInfoFunction =
            (DNGetNowPlayingInfo)dlsym(DNMediaRemoteHandle, "MRMediaRemoteGetNowPlayingInfo");
        DNSendMediaCommandFunction =
            (DNSendMediaCommand)dlsym(DNMediaRemoteHandle, "MRMediaRemoteSendCommand");
        DNTitleKey = DNResolveMediaKey("kMRMediaRemoteNowPlayingInfoTitle");
        DNArtistKey = DNResolveMediaKey("kMRMediaRemoteNowPlayingInfoArtist");
        DNArtworkKey = DNResolveMediaKey("kMRMediaRemoteNowPlayingInfoArtworkData");
        DNPlaybackRateKey = DNResolveMediaKey("kMRMediaRemoteNowPlayingInfoPlaybackRate");
        if (!DNGetNowPlayingInfoFunction || !DNSendMediaCommandFunction ||
            !DNTitleKey || !DNArtistKey || !DNArtworkKey || !DNPlaybackRateKey) {
            NSLog(@"[DynamicNotch] MediaRemote is missing one or more now-playing APIs.");
            DNGetNowPlayingInfoFunction = NULL;
            DNSendMediaCommandFunction = NULL;
        }
    } else {
        NSLog(@"[DynamicNotch] Could not load MediaRemote: %s", dlerror());
    }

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
