TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = Preferences

include $(THEOS)/makefiles/common.mk

LIBRARY_NAME = libprefs
libprefs_FILES = prefs.xm
libprefs_FRAMEWORKS = UIKit
libprefs_LIBRARIES = substrate
libprefs_PRIVATE_FRAMEWORKS = Preferences
libprefs_CFLAGS = -DROOTLESS=1
libprefs_LDFLAGS = -compatibility_version 2.2.0 -current_version $(firstword $(subst ~, ,$(THEOS_PACKAGE_BASE_VERSION)))
# Stage locally instead of replacing the user's Theos libprefs.
libprefs_INSTALL = 0

TWEAK_NAME = PreferenceLoader
PreferenceLoader_FILES = Tweak.xm Sidebar.x
PreferenceLoader_FRAMEWORKS = UIKit
PreferenceLoader_PRIVATE_FRAMEWORKS = Preferences
PreferenceLoader_CFLAGS = -fobjc-arc
PreferenceLoader_LDFLAGS = $(THEOS_OBJ_DIR)/libprefs.dylib

include $(THEOS_MAKE_PATH)/library.mk
include $(THEOS_MAKE_PATH)/tweak.mk

PreferenceLoader.all.tweak.variables: libprefs.all.library.variables

after-stage::
	@mkdir -p $(THEOS_STAGING_DIR)/usr/lib $(THEOS_STAGING_DIR)/usr/include/libprefs \
		$(THEOS_STAGING_DIR)/Library/PreferenceBundles $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences \
		$(THEOS_STAGING_DIR)/usr/share/doc/preferenceloader
	@cp $(THEOS_OBJ_DIR)/libprefs.dylib $(THEOS_STAGING_DIR)/usr/lib/
	@cp prefs.h $(THEOS_STAGING_DIR)/usr/include/libprefs/
	@cp LICENSE COPYING $(THEOS_STAGING_DIR)/usr/share/doc/preferenceloader/
