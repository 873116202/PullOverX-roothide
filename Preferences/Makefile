# 偏好设置 Bundle 子工程
TARGET := iphone:clang:latest:15.0
ARCHS = arm64e arm64
THEOS_PACKAGE_SCHEME ?= roothide

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = PullOverXPreferences
PullOverXPreferences_FILES = POXPreferencesController.m
PullOverXPreferences_CFLAGS = -fobjc-arc -Wno-unused-parameter -Wno-arc-performSelector-leaks -Wno-deprecated-declarations
PullOverXPreferences_FRAMEWORKS = UIKit Foundation
# jbroot() 来自 libroothide；rootless/rootful 下该 LIBRARIES 为空也无妨
ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
PullOverXPreferences_LIBRARIES = roothide
endif

# 安装到 /Library/PreferenceBundles（roothide 会自动加 vroot 前缀）
PullOverXPreferences_INSTALL_PATH = /Library/PreferenceBundles

include $(THEOS_MAKE_PATH)/bundle.mk
