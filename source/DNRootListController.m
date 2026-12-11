#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>
#import <CoreFoundation/CoreFoundation.h>

@interface PSListController : UIViewController
- (NSArray *)specifiers;
@end

@interface DNRootListController : PSListController <PHPickerViewControllerDelegate>
@property(nonatomic, strong) UIImageView *previewView;
@property(nonatomic, strong) UILabel *photoStatusLabel;
@end

static NSString *const DNPreferencesDomain = @"com.pushpadevie5.dynamicnotch";
static NSString *const DNPhotoPreferenceKey = @"StandbyPhotoData";
static NSString *const DNPreferencesChangedNotification =
    @"com.pushpadevie5.dynamicnotch/preferences-changed";

@implementation DNRootListController

- (NSArray *)specifiers {
    return @[];
}

- (void)loadView {
    self.view = [[UIView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"StandBy";
    self.navigationItem.title = @"StandBy";

    UILabel *descriptionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    descriptionLabel.translatesAutoresizingMaskIntoConstraints = NO;
    descriptionLabel.text = @"Choose a photo to display with the clock while your iPhone is charging in landscape.";
    descriptionLabel.numberOfLines = 0;
    descriptionLabel.textColor = UIColor.secondaryLabelColor;
    descriptionLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    [self.view addSubview:descriptionLabel];

    self.previewView = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.previewView.translatesAutoresizingMaskIntoConstraints = NO;
    self.previewView.contentMode = UIViewContentModeScaleAspectFill;
    self.previewView.clipsToBounds = YES;
    self.previewView.layer.cornerRadius = 12;
    self.previewView.backgroundColor = [UIColor secondarySystemGroupedBackgroundColor];
    [self.view addSubview:self.previewView];

    self.photoStatusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.photoStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.photoStatusLabel.textAlignment = NSTextAlignmentCenter;
    self.photoStatusLabel.textColor = UIColor.secondaryLabelColor;
    self.photoStatusLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    [self.view addSubview:self.photoStatusLabel];

    UIButton *chooseButton = [UIButton buttonWithType:UIButtonTypeSystem];
    chooseButton.translatesAutoresizingMaskIntoConstraints = NO;
    [chooseButton setTitle:@"Choose Photo" forState:UIControlStateNormal];
    [chooseButton addTarget:self
                     action:@selector(choosePhoto)
           forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:chooseButton];

    UIButton *removeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    removeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [removeButton setTitle:@"Remove Photo" forState:UIControlStateNormal];
    [removeButton setTitleColor:UIColor.systemRedColor forState:UIControlStateNormal];
    [removeButton addTarget:self
                     action:@selector(removePhoto)
           forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:removeButton];

    UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [descriptionLabel.topAnchor constraintEqualToAnchor:safeArea.topAnchor constant:24],
        [descriptionLabel.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:20],
        [descriptionLabel.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-20],
        [self.previewView.topAnchor constraintEqualToAnchor:descriptionLabel.bottomAnchor constant:20],
        [self.previewView.centerXAnchor constraintEqualToAnchor:safeArea.centerXAnchor],
        [self.previewView.widthAnchor constraintEqualToConstant:260],
        [self.previewView.heightAnchor constraintEqualToConstant:170],
        [self.photoStatusLabel.topAnchor constraintEqualToAnchor:self.previewView.bottomAnchor constant:8],
        [self.photoStatusLabel.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:20],
        [self.photoStatusLabel.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-20],
        [chooseButton.topAnchor constraintEqualToAnchor:self.photoStatusLabel.bottomAnchor constant:20],
        [chooseButton.centerXAnchor constraintEqualToAnchor:safeArea.centerXAnchor],
        [removeButton.topAnchor constraintEqualToAnchor:chooseButton.bottomAnchor constant:8],
        [removeButton.centerXAnchor constraintEqualToAnchor:safeArea.centerXAnchor],
    ]];

    [self refreshPhotoPreview];
}

- (void)choosePhoto {
    PHPickerConfiguration *configuration = [[PHPickerConfiguration alloc] init];
    configuration.selectionLimit = 1;
    configuration.filter = [PHPickerFilter imagesFilter];

    PHPickerViewController *picker =
        [[PHPickerViewController alloc] initWithConfiguration:configuration];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker
    didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *provider = results.firstObject.itemProvider;
    if (!provider || ![provider canLoadObjectOfClass:UIImage.class]) {
        return;
    }

    __weak typeof(self) weakSelf = self;
    [provider loadObjectOfClass:UIImage.class
              completionHandler:^(UIImage *image, NSError *error) {
                  if (error) {
                      [weakSelf showPhotoError:error.localizedDescription];
                      return;
                  }
                  if (!image) {
                      [weakSelf showPhotoError:@"The selected photo could not be loaded."];
                      return;
                  }

                  DNRootListController *controller = weakSelf;
                  if (!controller) {
                      return;
                  }
                  NSData *photoData = [controller JPEGDataForImage:image];
                  if (!photoData) {
                      [controller showPhotoError:@"The selected photo could not be prepared."];
                      return;
                  }

                  dispatch_async(dispatch_get_main_queue(), ^{
                      DNRootListController *strongSelf = weakSelf;
                      if (!strongSelf) {
                          return;
                      }
                      CFPreferencesSetAppValue((__bridge CFStringRef)DNPhotoPreferenceKey,
                                               (__bridge CFDataRef)photoData,
                                               (__bridge CFStringRef)DNPreferencesDomain);
                      if (!CFPreferencesAppSynchronize(
                              (__bridge CFStringRef)DNPreferencesDomain)) {
                          [strongSelf showPhotoError:@"The photo settings could not be saved."];
                          return;
                      }
                      CFNotificationCenterPostNotification(
                          CFNotificationCenterGetDarwinNotifyCenter(),
                          (__bridge CFStringRef)DNPreferencesChangedNotification,
                          NULL,
                          NULL,
                          true);
                      [strongSelf refreshPhotoPreview];
                  });
              }];
}

- (NSData *)JPEGDataForImage:(UIImage *)image {
    CGFloat maxDimension = 1200.0;
    CGSize originalSize = image.size;
    CGFloat scale = MIN(1.0, maxDimension / MAX(originalSize.width, originalSize.height));
    CGSize targetSize = CGSizeMake(round(originalSize.width * scale),
                                   round(originalSize.height * scale));
    UIGraphicsBeginImageContextWithOptions(targetSize, YES, 1.0);
    [image drawInRect:CGRectMake(0, 0, targetSize.width, targetSize.height)];
    UIImage *resizedImage = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return UIImageJPEGRepresentation(resizedImage ?: image, 0.82);
}

- (void)removePhoto {
    CFPreferencesSetAppValue((__bridge CFStringRef)DNPhotoPreferenceKey,
                             NULL,
                             (__bridge CFStringRef)DNPreferencesDomain);
    if (!CFPreferencesAppSynchronize((__bridge CFStringRef)DNPreferencesDomain)) {
        [self showPhotoError:@"The photo setting could not be cleared."];
        return;
    }
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)DNPreferencesChangedNotification,
                                         NULL,
                                         NULL,
                                         true);
    [self refreshPhotoPreview];
}

- (void)refreshPhotoPreview {
    NSData *photoData = CFBridgingRelease(CFPreferencesCopyAppValue(
        (__bridge CFStringRef)DNPhotoPreferenceKey,
        (__bridge CFStringRef)DNPreferencesDomain));
    self.previewView.image = photoData ? [UIImage imageWithData:photoData] : nil;
    self.photoStatusLabel.text = photoData ? @"Selected photo" : @"No photo selected";
}

- (void)showPhotoError:(NSString *)message {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIAlertController *alert =
            [UIAlertController alertControllerWithTitle:@"StandBy Photo"
                                                message:message
                                         preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK"
                                                  style:UIAlertActionStyleDefault
                                                handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    });
}

@end
