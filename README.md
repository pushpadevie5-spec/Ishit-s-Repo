# DynamicNotch Sileo repository

DynamicNotch adds a software Dynamic Island-style pill and a StandBy-style
clock/photo view for arm64 iPhones running iOS 15 or later. StandBy appears
while the device is charging in landscape. Choose a picture in **Settings →
StandBy**. The iPhone 7 Plus has no physical notch; the pill is an overlay.

## Add to Sileo

This repository is signed. Install its keyring package once before adding the
source:

1. [Download the keyring package](https://raw.githubusercontent.com/pushpadevie5-spec/DynamicNotch-download/c5fcfdd4a05041ac3156f3b2032704ee896f2bd7/debs/DynamicNotch-keyring.deb)
   and install it with Filza or Sileo.
2. Open **Sileo**, go to **Sources**, tap **+**, and add:

   `https://raw.githubusercontent.com/pushpadevie5-spec/DynamicNotch-download/REPO_REVISION/`

3. Search for **DynamicNotch**, install it, then respring.

The package requires a rootless jailbreak and PreferenceLoader. It is built for
arm64 and targets iOS 15.0 or later. It keeps the screen awake only while
StandBy is active; the display turns back off when unplugged or returned to
portrait orientation.

The archive signing key fingerprint is
`FF2B 07C8 3880 C7DA E54E DF97 4A92 8E65 5940 5014`.
