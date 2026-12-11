# DynamicNotch

A rootless jailbreak tweak for iPhone 7 Plus on iOS 15 that adds a small,
tappable Dynamic Island-style overlay. Tap the pill to expand it and show the
current time and battery level. When charging in landscape, it switches to a
StandBy-style clock and the photo you selected in **Settings → StandBy**.
The iPhone 7 Plus has no physical notch, so the pill is software-rendered.

## Build

Build with Theos and an iOS SDK that includes iOS 15 deployment support:

```sh
make package
```

The package will be written to `packages/`. Install the resulting `.deb` with
Sileo or another package manager on the jailbroken device, then respring.

A prebuilt arm64 rootless `.deb` is published in the DynamicNotch Sileo
repository.
