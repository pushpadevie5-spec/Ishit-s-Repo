# NotificationSummary

NotificationSummary is a separate, experimental rootless tweak for arm64
iPhones running iOS 15 or later. It watches grouped SpringBoard notifications
and, after at least two messages in the same app/thread, asks Gemini or Groq
for one concise summary. If SpringBoard can find the notification body label,
the summary replaces that body with a single line.

Summaries are **off by default**. Enable **Settings → Notification Summary →
Allow AI summaries** to opt in. When enabled, the tweak asks for the selected
provider's API key in SpringBoard, stores it in SpringBoard's device keychain,
and sends up to eight recent notification titles and message bodies for each
group to the selected provider. The API key is stored using
`WhenUnlockedThisDeviceOnly`; it is not written to the preference plist. Use
**Forget API key** to remove it. Turning summaries off stops future requests.

Notification text leaves the device when a summary is requested. Do not enable
the feature for sensitive messages. Network/API errors are logged and do not
replace notification content. Provider-side retention and billing are governed
by the provider's own terms.

This is a best-effort prototype. iOS notification layouts vary by app and
version; custom notification views may not expose a replaceable body label.
The package compiles for the target but has not been tested on an iPhone 7 Plus
running iOS 15.8.8. Keep summaries disabled if the setup alert does not appear
or if notification rendering is unstable.
