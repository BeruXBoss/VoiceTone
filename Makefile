TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = roothide

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = VoiceTone
VoiceTone_FILES = \
    Tweak/Tweak.x \
    Live/VCAAudioInputAdapter.xm \
    Live/VCARVCAdapter.mm \
    VoiceTone/ModelManager/VCAModelMetadata.mm \
    VoiceTone/ModelManager/VCAPathHelper.mm \
    VoiceTone/ModelManager/VCAModelManager.mm \
    VoiceTone/Audio/VCARingBuffer.mm \
    VoiceTone/Audio/VCARVCWorker.mm \
    VoiceTone/Audio/VCAAudioPipeline.mm
VoiceTone_CFLAGS = -fobjc-arc
VoiceTone_CFLAGS += -I$(THEOS_PROJECT_DIR)/Engine/RVCNative/include
VoiceTone_CFLAGS += -I$(THEOS_PROJECT_DIR)
VoiceTone_CCFLAGS += -std=c++20
VoiceTone_LDFLAGS += $(THEOS_PROJECT_DIR)/Engine/RVCNative/lib/librvcn.a
VoiceTone_FRAMEWORKS = Foundation AVFoundation AudioToolbox CoreAudio
VoiceTone_LIBRARIES = substrate
VoiceTone_INSTALL_PATH = /Library/MobileSubstrate/DynamicLibraries
VoiceTone_PLIST_FILES = VoiceTone.plist

BUNDLE_NAME = VoiceTonePrefs
VoiceTonePrefs_BUNDLE_EXTENSION = bundle
VoiceTonePrefs_FILES = \
    Preferences/VoiceTonePrefs.bundle/VCASettings.m \
    Preferences/VoiceTonePrefs.bundle/VCAHomeController.m \
    Preferences/VoiceTonePrefs.bundle/VCAVoiceController.m \
    VoiceTone/ModelManager/VCAModelMetadata.mm \
    VoiceTone/ModelManager/VCAPathHelper.mm \
    VoiceTone/ModelManager/VCAModelManager.mm \
    Live/VCARVCAdapter.mm
VoiceTonePrefs_CFLAGS = -fobjc-arc
VoiceTonePrefs_CFLAGS += -I$(THEOS_PROJECT_DIR)/Engine/RVCNative/include
VoiceTonePrefs_CFLAGS += -I$(THEOS_PROJECT_DIR)
VoiceTonePrefs_FRAMEWORKS = Foundation UIKit AVFoundation QuartzCore
VoiceTonePrefs_PRIVATE_FRAMEWORKS = Preferences
VoiceTonePrefs_LDFLAGS = -F$(THEOS)/sdks/iPhoneOS16.5.sdk/System/Library/PrivateFrameworks
VoiceTonePrefs_LDFLAGS += $(THEOS_PROJECT_DIR)/Engine/RVCNative/lib/librvcn.a
VoiceTonePrefs_INSTALL_PATH = /Library/PreferenceBundles
VoiceTonePrefs_RESOURCE_FILES = \
    Preferences/VoiceTonePrefs.bundle/Info.plist \
    Preferences/VoiceTonePrefs.bundle/Root.plist

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/bundle.mk
