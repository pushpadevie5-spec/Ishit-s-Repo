ARCHS = arm64
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = StandBy
StandBy_FILES = StandBy.xm
StandBy_FRAMEWORKS = UIKit
StandBy_CFLAGS = -fobjc-arc

BUNDLE_NAME = StandByPrefs
StandByPrefs_FILES = SBRootListController.m
StandByPrefs_FRAMEWORKS = UIKit PhotosUI
StandByPrefs_PRIVATE_FRAMEWORKS = Preferences
StandByPrefs_INSTALL_PATH = /Library/PreferenceBundles
StandByPrefs_CFLAGS = -fobjc-arc

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/bundle.mk
