
TARGET = iphone:clang:9.3:6.0
ARCHS = armv7

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = FakeCall6

FakeCall6_FILES = Tweak.xm
FakeCall6_FRAMEWORKS = UIKit Foundation AVFoundation AudioToolbox
FakeCall6_CFLAGS = -fobjc-arc
FakeCall6_LDFLAGS = -undefined dynamic_lookup

include $(THEOS_MAKE_PATH)/tweak.mk
