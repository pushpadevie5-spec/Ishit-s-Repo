#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>

@interface NCNotificationContent : NSObject
@property(nonatomic, copy, readonly) NSString *title;
@property(nonatomic, copy, readonly) NSString *subtitle;
@property(nonatomic, copy, readonly) NSString *message;
@end

@interface NCNotificationRequest : NSObject
@property(nonatomic, copy, readonly) NSString *sectionIdentifier;
@property(nonatomic, copy, readonly) NSString *threadIdentifier;
@property(nonatomic, copy, readonly) NSString *notificationIdentifier;
@property(nonatomic, readonly) NCNotificationContent *content;
@end

@interface NCNotificationViewController : UIViewController
@property(nonatomic, retain) NCNotificationRequest *notificationRequest;
@end

static NSString *const NSPrefDomain = @"com.pushpadevie5.notificationsummary";
static NSString *const NSEnabledKey = @"Enabled";
static NSString *const NSProviderKey = @"Provider";
static NSString *const NSChangedNotification =
    @"com.pushpadevie5.notificationsummary/preferences-changed";
static NSString *const NSForgetKeyNotification =
    @"com.pushpadevie5.notificationsummary/forget-key";
static NSString *const NSKeychainService =
    @"com.pushpadevie5.notificationsummary.api-key";

static NSMutableDictionary<NSString *, NSMutableArray<NSDictionary *> *> *NSRequestsByGroup;
static NSMutableDictionary<NSString *, NSString *> *NSSummariesByGroup;
static NSMutableDictionary<NSString *, NSNumber *> *NSGroupGeneration;
static NSMutableDictionary<NSString *, NSString *> *NSLastSubmittedFingerprint;
static NSMutableDictionary<NSString *, NSNumber *> *NSGroupLastActivity;
static NSMutableSet<NSString *> *NSSeenRequestIdentifiers;
static NSHashTable<NCNotificationViewController *> *NSVisibleControllers;
static BOOL NSDidPromptThisSession;
static void *NSNotificationsUIKitHandle;

static id NSPreference(NSString *key) {
    return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,
                                                       (__bridge CFStringRef)NSPrefDomain));
}

static BOOL NSIsEnabled(void) {
    return [NSPreference(NSEnabledKey) boolValue];
}

static NSString *NSProvider(void) {
    NSString *provider = NSPreference(NSProviderKey);
    return [provider isEqualToString:@"groq"] ? @"groq" : @"gemini";
}

static NSString *NSGroupKey(NCNotificationRequest *request) {
    NSString *section = request.sectionIdentifier ?: @"";
    NSString *thread = request.threadIdentifier.length ? request.threadIdentifier : section;
    return [NSString stringWithFormat:@"%@\n%@", section, thread];
}

static NSString *NSReadAPIKey(NSString *provider) {
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: NSKeychainService,
        (__bridge id)kSecAttrAccount: provider,
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne,
    };
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status != errSecSuccess) {
        return nil;
    }
    NSData *data = CFBridgingRelease(result);
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

static BOOL NSStoreAPIKey(NSString *key, NSString *provider, NSError **error) {
    NSData *data = [key dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: NSKeychainService,
        (__bridge id)kSecAttrAccount: provider,
    };
    NSDictionary *attributes = @{
        (__bridge id)kSecValueData: data,
        (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
    };
    OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)query,
                                    (__bridge CFDictionaryRef)attributes);
    if (status == errSecItemNotFound) {
        NSMutableDictionary *addQuery = [query mutableCopy];
        [addQuery addEntriesFromDictionary:attributes];
        status = SecItemAdd((__bridge CFDictionaryRef)addQuery, NULL);
    }
    if (status != errSecSuccess) {
        if (error) {
            *error = [NSError errorWithDomain:NSOSStatusErrorDomain
                                         code:status
                                     userInfo:nil];
        }
        return NO;
    }
    return YES;
}

static void NSDeleteAPIKey(void) {
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: NSKeychainService,
    };
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)query);
    if (status != errSecSuccess && status != errSecItemNotFound) {
        NSLog(@"[NotificationSummary] Could not delete API key from keychain (%d).",
              (int)status);
    }
}

static NSString *NSCleanSummary(NSString *text) {
    NSString *cleaned = [[text componentsSeparatedByCharactersInSet:
                          [NSCharacterSet newlineCharacterSet]] componentsJoinedByString:@" "];
    cleaned = [cleaned stringByTrimmingCharactersInSet:
               [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([cleaned containsString:@"  "]) {
        cleaned = [cleaned stringByReplacingOccurrencesOfString:@"  " withString:@" "];
    }
    if ([cleaned hasPrefix:@"\""] && [cleaned hasSuffix:@"\""] && cleaned.length > 1) {
        cleaned = [cleaned substringWithRange:NSMakeRange(1, cleaned.length - 2)];
    }
    if (cleaned.length > 180) {
        cleaned = [[cleaned substringToIndex:177] stringByAppendingString:@"…"];
    }
    return cleaned;
}

static void NSRefreshVisibleControllers(void) {
    for (NCNotificationViewController *controller in NSVisibleControllers.allObjects) {
        [controller.view setNeedsLayout];
    }
}

static void NSApplySummaryToLabels(UIView *view,
                                  NSString *message,
                                  NSString *summary) {
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        if ([label.text isEqualToString:message]) {
            label.text = summary;
            label.numberOfLines = 1;
            label.lineBreakMode = NSLineBreakByTruncatingTail;
        }
    }
    for (UIView *subview in view.subviews) {
        NSApplySummaryToLabels(subview, message, summary);
    }
}

static void NSRestoreNotificationBody(UIView *view,
                                     NSString *message,
                                     NSString *summary) {
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        if ([label.text isEqualToString:summary]) {
            label.text = message;
            label.numberOfLines = 0;
            label.lineBreakMode = NSLineBreakByTruncatingTail;
        }
    }
    for (UIView *subview in view.subviews) {
        NSRestoreNotificationBody(subview, message, summary);
    }
}

static void NSClearTransientData(void) {
    for (NCNotificationViewController *controller in NSVisibleControllers.allObjects) {
        NCNotificationRequest *request = controller.notificationRequest;
        NSString *summary = NSSummariesByGroup[NSGroupKey(request)];
        NSString *message = request.content.message;
        if (summary.length && message.length) {
            NSRestoreNotificationBody(controller.view, message, summary);
        }
    }
    [NSRequestsByGroup removeAllObjects];
    [NSSummariesByGroup removeAllObjects];
    [NSGroupGeneration removeAllObjects];
    [NSLastSubmittedFingerprint removeAllObjects];
    [NSGroupLastActivity removeAllObjects];
    [NSSeenRequestIdentifiers removeAllObjects];
}

static void NSRemoveGroup(NSString *group) {
    [NSRequestsByGroup removeObjectForKey:group];
    [NSSummariesByGroup removeObjectForKey:group];
    [NSGroupGeneration removeObjectForKey:group];
    [NSLastSubmittedFingerprint removeObjectForKey:group];
    [NSGroupLastActivity removeObjectForKey:group];
}

static void NSPruneOldGroups(NSTimeInterval now) {
    NSArray<NSString *> *keys = NSGroupLastActivity.allKeys;
    for (NSString *key in keys) {
        if (now - NSGroupLastActivity[key].doubleValue > 3600) {
            NSRemoveGroup(key);
        }
    }
    keys = NSGroupLastActivity.allKeys;
    if (keys.count > 50) {
        NSArray<NSString *> *oldestFirst =
            [keys sortedArrayUsingComparator:^NSComparisonResult(NSString *left, NSString *right) {
                return [NSGroupLastActivity[left] compare:NSGroupLastActivity[right]];
            }];
        NSUInteger removeCount = oldestFirst.count - 50;
        for (NSUInteger index = 0; index < removeCount; index++) {
            NSRemoveGroup(oldestFirst[index]);
        }
    }
}

static void NSShowKeychainError(NCNotificationViewController *controller,
                                NSError *error,
                                NSUInteger attempts) {
    if (!controller.view.window) {
        return;
    }
    if (controller.presentedViewController && attempts < 3) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NSShowKeychainError(controller, error, attempts + 1);
        });
        return;
    }
    if (controller.presentedViewController) {
        NSLog(@"[NotificationSummary] Could not display keychain error alert: another view is presented.");
        return;
    }
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"API Key Not Saved"
                                            message:error.localizedDescription ?: @"SpringBoard could not save the key to the device keychain."
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK"
                                              style:UIAlertActionStyleDefault
                                            handler:nil]];
    [controller presentViewController:alert animated:YES completion:nil];
}

static void NSShowSetupPrompt(NCNotificationViewController *controller) {
    if (NSDidPromptThisSession || controller.presentedViewController) {
        return;
    }
    NSDidPromptThisSession = YES;
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"AI Notification Summaries"
                                            message:@"With summaries enabled, up to 8 recent notification titles and message bodies from the same app/thread are sent to your selected AI provider. Avoid sensitive notifications. Your API key is stored in SpringBoard’s device keychain."
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = [NSProvider() isEqualToString:@"groq"]
            ? @"Groq API key"
            : @"Gemini API key";
        field.secureTextEntry = YES;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Not Now"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Allow & Save Key"
                                              style:UIAlertActionStyleDefault
                                            handler:^(__unused UIAlertAction *action) {
        NSString *key = [alert.textFields.firstObject.text
                         stringByTrimmingCharactersInSet:
                         [NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (key.length == 0) {
            NSLog(@"[NotificationSummary] Setup cancelled because the API key was empty.");
            return;
        }
        NSError *error = nil;
        if (!NSStoreAPIKey(key, NSProvider(), &error)) {
            NSLog(@"[NotificationSummary] Could not save API key to keychain: %@",
                  error.localizedDescription);
            NSShowKeychainError(controller, error, 0);
            NSDidPromptThisSession = NO;
            return;
        }
        CFPreferencesSetAppValue((__bridge CFStringRef)NSEnabledKey,
                                 kCFBooleanTrue,
                                 (__bridge CFStringRef)NSPrefDomain);
        if (!CFPreferencesAppSynchronize((__bridge CFStringRef)NSPrefDomain)) {
            NSLog(@"[NotificationSummary] Could not save the consent setting.");
            NSDeleteAPIKey();
            NSDidPromptThisSession = NO;
            NSShowKeychainError(controller,
                                [NSError errorWithDomain:@"NotificationSummary"
                                                    code:1
                                                userInfo:@{NSLocalizedDescriptionKey:
                                                               @"The consent setting could not be saved. No notification text will be sent."}],
                                0);
            return;
        }
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             (__bridge CFStringRef)NSChangedNotification,
                                             NULL,
                                             NULL,
                                             true);
    }]];
    [controller presentViewController:alert animated:YES completion:nil];
}

static void NSSendSummaryRequest(NSString *group,
                                NSArray<NSDictionary *> *messages,
                                NSString *fingerprint) {
    if (!NSIsEnabled()) {
        return;
    }
    NSString *provider = NSProvider();
    NSString *apiKey = NSReadAPIKey(provider);
    if (apiKey.length == 0) {
        NSLog(@"[NotificationSummary] No API key is configured; no notification data was sent.");
        return;
    }

    NSMutableArray<NSString *> *messageLines = [NSMutableArray array];
    for (NSDictionary *item in messages) {
        NSString *title = item[@"title"] ?: @"";
        NSString *body = item[@"body"] ?: @"";
        [messageLines addObject:[NSString stringWithFormat:@"- %@: %@",
                                 title,
                                 body]];
    }
    NSString *prompt = [NSString stringWithFormat:
                        @"Summarize this notification thread in one concise, neutral sentence of at most 18 words. Do not invent facts. Return only the sentence.\n\n%@",
                        [messageLines componentsJoinedByString:@"\n"]];

    NSURL *url = nil;
    NSMutableURLRequest *request = nil;
    NSDictionary *json = nil;
    if ([provider isEqualToString:@"groq"]) {
        url = [NSURL URLWithString:@"https://api.groq.com/openai/v1/chat/completions"];
        json = @{
            @"model": @"llama-3.3-70b-versatile",
            @"messages": @[@{@"role": @"user", @"content": prompt}],
            @"max_tokens": @80,
            @"temperature": @0.2,
        };
        request = [NSMutableURLRequest requestWithURL:url
                                          cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                      timeoutInterval:30];
        [request setValue:[@"Bearer " stringByAppendingString:apiKey]
       forHTTPHeaderField:@"Authorization"];
    } else {
        url = [NSURL URLWithString:
               @"https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"];
        json = @{
            @"contents": @[@{@"parts": @[@{@"text": prompt}]}],
            @"generationConfig": @{@"maxOutputTokens": @80, @"temperature": @0.2},
        };
        request = [NSMutableURLRequest requestWithURL:url
                                          cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                      timeoutInterval:30];
        [request setValue:apiKey forHTTPHeaderField:@"x-goog-api-key"];
    }
    request.HTTPMethod = @"POST";
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    NSError *serializationError = nil;
    request.HTTPBody = [NSJSONSerialization dataWithJSONObject:json
                                                       options:0
                                                         error:&serializationError];
    if (!request.HTTPBody) {
        NSLog(@"[NotificationSummary] Could not encode provider request: %@",
              serializationError.localizedDescription);
        return;
    }

    NSURLSessionDataTask *task =
        [NSURLSession.sharedSession dataTaskWithRequest:request
                                      completionHandler:^(NSData *data,
                                                          NSURLResponse *response,
                                                          NSError *error) {
        if (error) {
            NSLog(@"[NotificationSummary] Provider request failed: %@",
                  error.localizedDescription);
            return;
        }
        NSHTTPURLResponse *httpResponse = (NSHTTPURLResponse *)response;
        if (httpResponse.statusCode < 200 || httpResponse.statusCode >= 300) {
            NSLog(@"[NotificationSummary] Provider returned HTTP %ld.",
                  (long)httpResponse.statusCode);
            return;
        }
        NSError *parseError = nil;
        id result = [NSJSONSerialization JSONObjectWithData:data options:0 error:&parseError];
        if (![result isKindOfClass:NSDictionary.class]) {
            NSLog(@"[NotificationSummary] Provider returned invalid JSON: %@",
                  parseError.localizedDescription);
            return;
        }
        NSString *summary = nil;
        if ([provider isEqualToString:@"groq"]) {
            summary = result[@"choices"][0][@"message"][@"content"];
        } else {
            summary = result[@"candidates"][0][@"content"][@"parts"][0][@"text"];
        }
        if (![summary isKindOfClass:NSString.class] || summary.length == 0) {
            NSLog(@"[NotificationSummary] Provider response contained no summary.");
            return;
        }
        NSString *cleanSummary = NSCleanSummary(summary);
        if (cleanSummary.length == 0) {
            NSLog(@"[NotificationSummary] Provider returned an empty summary.");
            return;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!NSIsEnabled() ||
                ![NSLastSubmittedFingerprint[group] isEqualToString:fingerprint]) {
                return;
            }
            NSSummariesByGroup[group] = cleanSummary;
            NSRefreshVisibleControllers();
        });
    }];
    [task resume];
}

static void NSCollectRequest(NCNotificationRequest *request) {
    if (!NSIsEnabled() || !request) {
        return;
    }
    NCNotificationContent *content = request.content;
    NSString *body = [content.message stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (body.length == 0) {
        return;
    }

    NSString *requestID = request.notificationIdentifier;
    if (requestID.length && [NSSeenRequestIdentifiers containsObject:requestID]) {
        return;
    }
    if (requestID.length) {
        [NSSeenRequestIdentifiers addObject:requestID];
        if (NSSeenRequestIdentifiers.count > 500) {
            [NSSeenRequestIdentifiers removeAllObjects];
            [NSSeenRequestIdentifiers addObject:requestID];
        }
    }

    NSString *group = NSGroupKey(request);
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    NSPruneOldGroups(now);
    NSGroupLastActivity[group] = @(now);
    NSMutableArray<NSDictionary *> *items = NSRequestsByGroup[group];
    if (!items) {
        items = [NSMutableArray array];
        NSRequestsByGroup[group] = items;
    }
    NSString *title = content.title.length ? content.title : (content.subtitle ?: @"");
    title = [title substringToIndex:MIN(title.length, 200)];
    NSDictionary *item = @{
        @"id": requestID ?: NSUUID.UUID.UUIDString,
        @"title": title,
        @"body": [body substringToIndex:MIN(body.length, 500)],
    };
    [items addObject:item];
    if (items.count > 8) {
        [items removeObjectsInRange:NSMakeRange(0, items.count - 8)];
    }
    if (items.count < 2) {
        return;
    }

    NSError *serializationError = nil;
    NSData *snapshotData = [NSJSONSerialization dataWithJSONObject:items
                                                          options:NSJSONWritingSortedKeys
                                                            error:&serializationError];
    if (!snapshotData) {
        NSLog(@"[NotificationSummary] Could not create request fingerprint: %@",
              serializationError.localizedDescription);
        return;
    }
    NSString *fingerprint = [snapshotData base64EncodedStringWithOptions:0];
    if ([NSLastSubmittedFingerprint[group] isEqualToString:fingerprint]) {
        return;
    }
    NSUInteger generation = [NSGroupGeneration[group] unsignedIntegerValue] + 1;
    NSGroupGeneration[group] = @(generation);
    NSArray *snapshot = [items copy];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (![NSGroupGeneration[group] isEqualToNumber:@(generation)] ||
            !NSIsEnabled()) {
            return;
        }
        NSLastSubmittedFingerprint[group] = fingerprint;
        NSSendSummaryRequest(group, snapshot, fingerprint);
    });
}

static void NSPreferencesChangedCallback(CFNotificationCenterRef center,
                                         void *observer,
                                         CFStringRef name,
                                         const void *object,
                                         CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSDidPromptThisSession = NO;
        if (!NSIsEnabled()) {
            NSClearTransientData();
        }
    });
}

static void NSForgetKeyCallback(CFNotificationCenterRef center,
                                void *observer,
                                CFStringRef name,
                                const void *object,
                                CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSDeleteAPIKey();
        NSClearTransientData();
    });
}

%hook NCNotificationViewController

- (void)setNotificationRequest:(NCNotificationRequest *)request {
    %orig;
    NSCollectRequest(request);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [NSVisibleControllers addObject:self];
    if (NSIsEnabled() && NSReadAPIKey(NSProvider()).length == 0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (self.view.window && NSIsEnabled() &&
                NSReadAPIKey(NSProvider()).length == 0) {
                NSShowSetupPrompt(self);
            }
        });
    }
}

- (void)viewDidLayoutSubviews {
    %orig;
    NCNotificationRequest *request = self.notificationRequest;
    if (!request || !NSIsEnabled()) {
        return;
    }
    NSString *body = request.content.message;
    NSString *summary = NSSummariesByGroup[NSGroupKey(request)];
    if (body.length && summary.length) {
        NSApplySummaryToLabels(self.view, body, summary);
    }
}

%end

%ctor {
    NSRequestsByGroup = [NSMutableDictionary dictionary];
    NSSummariesByGroup = [NSMutableDictionary dictionary];
    NSGroupGeneration = [NSMutableDictionary dictionary];
    NSLastSubmittedFingerprint = [NSMutableDictionary dictionary];
    NSGroupLastActivity = [NSMutableDictionary dictionary];
    NSSeenRequestIdentifiers = [NSMutableSet set];
    NSVisibleControllers = [NSHashTable weakObjectsHashTable];
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL,
                                    NSPreferencesChangedCallback,
                                    (__bridge CFStringRef)NSChangedNotification,
                                    NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL,
                                    NSForgetKeyCallback,
                                    (__bridge CFStringRef)NSForgetKeyNotification,
                                    NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
    NSNotificationsUIKitHandle =
        dlopen("/System/Library/PrivateFrameworks/UserNotificationsUIKit.framework/UserNotificationsUIKit",
              RTLD_LAZY | RTLD_LOCAL);
    if (!NSNotificationsUIKitHandle || !objc_getClass("NCNotificationViewController")) {
        NSLog(@"[NotificationSummary] Could not load the iOS notification view classes: %s",
              dlerror() ?: "class not found");
        return;
    }
    %init;
}
