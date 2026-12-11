ARCHS = arm64
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = NotificationSummary
NotificationSummary_FILES = NotificationSummary.xm
NotificationSummary_FRAMEWORKS = UIKit Foundation Security
NotificationSummary_CFLAGS = -fobjc-arc

BUNDLE_NAME = NotificationSummaryPrefs
NotificationSummaryPrefs_FILES = NSRootListController.m
NotificationSummaryPrefs_FRAMEWORKS = UIKit CoreFoundation
NotificationSummaryPrefs_PRIVATE_FRAMEWORKS = Preferences
NotificationSummaryPrefs_INSTALL_PATH = /Library/PreferenceBundles
NotificationSummaryPrefs_CFLAGS = -fobjc-arc

NotificationSummary_INSTALL_PATH = /Library/MobileSubstrate/DynamicLibraries
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/bundle.mk
