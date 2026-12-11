# DynamicNotch Sileo repository

This repository contains two separate tweaks for rootless arm64 iPhones on
iOS 15 or later:

- **DynamicNotch** adds a tappable software Dynamic Island-style pill.
- **StandBy** independently displays a clock while charging in landscape.
  Choose its optional photo in **Settings → StandBy**.

Install either tweak or both. The iPhone 7 Plus has no physical notch; the
DynamicNotch pill is a software overlay.

## Add to Sileo

This repository is signed. Install its keyring package once before adding the
source:

1. [Download the keyring package](https://raw.githubusercontent.com/pushpadevie5-spec/Ishit-s-Repo/905749ff90c47e7244d09722cb8f70219ad1cd12/debs/DynamicNotch-keyring.deb)
   and install it with Filza or Sileo.
2. If you already added the earlier repository source, remove it. Open
   **Sileo → Sources → +** and add the updated source:

   `https://raw.githubusercontent.com/pushpadevie5-spec/Ishit-s-Repo/905749ff90c47e7244d09722cb8f70219ad1cd12/`

3. Search for **DynamicNotch** and/or **StandBy**, install the tweak(s), then
   respring.

StandBy requires PreferenceLoader. Its display stays awake only while
charging in landscape, and turns off when unplugged or returned to portrait.

The archive signing key fingerprint is
`FF2B 07C8 3880 C7DA E54E DF97 4A92 8E65 5940 5014`.
