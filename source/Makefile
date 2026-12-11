ARCHS = arm64
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DynamicNotch
DynamicNotch_FILES = Tweak.xm
DynamicNotch_FRAMEWORKS = UIKit
DynamicNotch_CFLAGS = -fobjc-arc

BUNDLE_NAME = DynamicNotchPrefs
DynamicNotchPrefs_FILES = DNRootListController.m
DynamicNotchPrefs_FRAMEWORKS = UIKit PhotosUI
DynamicNotchPrefs_PRIVATE_FRAMEWORKS = Preferences
DynamicNotchPrefs_INSTALL_PATH = /Library/PreferenceBundles
DynamicNotchPrefs_CFLAGS = -fobjc-arc

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/bundle.mk
