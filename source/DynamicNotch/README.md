# DynamicNotch

A rootless jailbreak tweak for iPhone 7 Plus on iOS 15 that adds a
software-rendered Dynamic Island-style overlay. When audio is playing, the
compact pill shows the track and artwork. Tap it to expand the island and use
previous, play/pause, and next controls. Without a current track, the expanded
pill shows the time and battery level. It reads playback information through
iOS's private MediaRemote framework; Spotify and other apps that publish their
playback to iOS should appear. StandBy is distributed as a separate tweak.

This is a best-effort recreation, not Apple's Dynamic Island. It has not been
tested on an iPhone 7 Plus running iOS 15.8.8. MediaRemote is a private API and
may change between iOS versions; controls may not work with every player or
audio route.

## Build

Build with Theos and an iOS SDK that includes iOS 15 deployment support:

```sh
make package
```

The package will be written to `packages/`. Install the resulting `.deb` with
Sileo or another package manager on the jailbroken device, then respring.

A prebuilt arm64 rootless `.deb` is published in the Sileo repository.
