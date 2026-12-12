# DynamicNotch Sileo repository

This repository contains separate tweaks for rootless arm64 iPhones on
iOS 15 or later:

- **DynamicNotch** displays Now Playing track info and artwork, with playback
  controls in its expanded pill. It also shows time and battery when no track
  is active.
- **StandBy** independently displays a clock while charging in landscape.
  Choose its optional photo in **Settings → StandBy**.
- **SplitScreen** is an experimental attempt to host two live apps side by
  side in landscape. Long-press Home to open its app picker.
- **NotificationSummary** can summarize notification groups with Gemini or
  Groq after you explicitly enable it and provide an API key in SpringBoard.

Install any combination. The iPhone 7 Plus has no physical notch; DynamicNotch
is a software overlay. Its media display uses private iOS MediaRemote APIs and
has not been tested on an iPhone 7 Plus running iOS 15.8.8. Playback display
and controls may vary by app, audio route, or iOS version.

> **SplitScreen warning:** It uses private iOS scene APIs and is not guaranteed
> to work. One or both apps may fail to appear, pause, crash, or render
> incorrectly. It has not been tested on an iPhone 7 Plus running iOS 15.8.8.
> Its Home-button long-press replaces the usual Siri long-press action.
>
> **NotificationSummary privacy warning:** When enabled, up to 8 recent
> notification titles and message bodies from the same app/thread are sent to
> your selected AI provider. Do not enable it for sensitive notifications.
> iOS layouts vary; the summary may not replace all apps' notification text.

## Add to Sileo

This repository is signed. Install its keyring package once before adding the
source:

1. [Download and install the updated keyring package](https://raw.githubusercontent.com/pushpadevie5-spec/Ishit-s-Repo/346596f0bb7dd3d8847d3daf7a543db0a5ed605a/debs/DynamicNotch-keyring.deb)
   with Filza or Sileo. It contains the current archive key and retains the
   previous key for compatibility.
2. If you already added the earlier repository source, remove it. Open
   **Sileo → Sources → +** and add this updated, pinned source:

   `https://raw.githubusercontent.com/pushpadevie5-spec/Ishit-s-Repo/5488cf1017e1e79f3e56b7723a0f8a0c70953328/`

3. Search for **DynamicNotch**, **StandBy**, **SplitScreen**, and/or
   **NotificationSummary**, install the tweak(s), then respring.

StandBy requires PreferenceLoader. Its display stays awake only while
charging in landscape, and turns off when unplugged or returned to portrait.
SplitScreen is best-effort and requires landscape orientation.
NotificationSummary is off by default. Configure it under
**Settings → Notification Summary**. Summaries require a Gemini or Groq API key
and an internet connection.

The current archive signing key fingerprint is
`8950 2557 3626 BD89 7EE9 CA29 56C8 A2C3 3591 5772`. The upgraded keyring
also retains the previous key fingerprint:
`FF2B 07C8 3880 C7DA E54E DF97 4A92 8E65 5940 5014`.
