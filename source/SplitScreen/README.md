# SplitScreen (experimental)

An experimental rootless tweak for arm64 iPhones running iOS 15. It lets you
choose two installed apps, launches them, and attempts to host their live
FrontBoard scenes side-by-side. Long-press the Home button in SpringBoard to
open the app picker.

**Warning:** This is a proof of concept using private iOS scene APIs. It may
not work on iOS 15.8.8, may fail to show one or both apps, and individual apps
may crash, pause, or render incorrectly. It has not been tested on an iPhone 7
Plus. Long-pressing Home is used to open the picker instead of Siri.

Install/remove the tweak from Sileo. If the launcher or SpringBoard becomes
unstable, remove the package from the jailbreak package manager and respring.
