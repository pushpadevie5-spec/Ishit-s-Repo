ARCHS = arm64
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SplitScreen
SplitScreen_FILES = SplitScreen.xm
SplitScreen_FRAMEWORKS = UIKit
SplitScreen_PRIVATE_FRAMEWORKS = FrontBoard
SplitScreen_CFLAGS = -fobjc-arc

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS_MAKE_PATH)/tweak.mk
