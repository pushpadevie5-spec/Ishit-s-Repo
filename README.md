# DynamicNotch Sileo repository

This repository hosts the rootless DynamicNotch tweak for arm64 iPhones running
iOS 15 or later. It is a software-rendered pill overlay; it does not add a
physical display notch.

## Add to Sileo

This repository is signed. Install its keyring package once before adding the
source:

1. [Download the keyring package](https://raw.githubusercontent.com/pushpadevie5-spec/DynamicNotch-download/c5fcfdd4a05041ac3156f3b2032704ee896f2bd7/debs/DynamicNotch-keyring.deb)
   and install it with Filza or Sileo.
2. Open **Sileo**, go to **Sources**, tap **+**, and add:

   `https://raw.githubusercontent.com/pushpadevie5-spec/DynamicNotch-download/c5fcfdd4a05041ac3156f3b2032704ee896f2bd7/`

3. Search for **DynamicNotch**, install it, then respring.

The package is intended for the Dopamine rootless jailbreak. It has been built
for arm64 and targets iOS 15.0 or later.

The archive signing key fingerprint is
`FF2B 07C8 3880 C7DA E54E DF97 4A92 8E65 5940 5014`.
