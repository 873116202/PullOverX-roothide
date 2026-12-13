# ============================================================================
# PullOver X (roothide rebuild) — Theos Makefile
# 目标: iOS 15.0 - 18.x, roothide / rootless / rootful 通用编译
# 编译: make package THEOS_PACKAGE_SCHEME=roothide
# ============================================================================

export THEOS_DEVICE_IP ?= localhost
export THEOS_DEVICE_PORT ?= 22

# 最低目标系统 iOS 15.0，SDK 用你本地安装的（建议 iPhoneOS16.5.sdk 及以上）
TARGET := iphone:clang:latest:15.0
INSTALL_TARGET_PROCESSES = SpringBoard

# 同时产出 arm64（A11 及以下）与 arm64e（A12+）两种架构的 fat binary
# arm64 放前面使包名用通用的 iphoneos-arm64，兼容全部 roothide 设备
ARCHS = arm64 arm64e

# roothide 分支 theos 路径（按你本机实际位置修改）
# export THEOS ?= $(HOME)/theos

# 包名前缀。roothide scheme 下 Theos 会自动处理路径前缀（jbroot）
# 若使用官方 theos 而非 roothide/theos，请改用 github.com/roothide/theos
THEOS_PACKAGE_SCHEME ?= roothide

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = PullOverX
PullOverX_FILES = Tweak.xm Sources/POXRuntime.m Sources/POXPreferences.m Sources/POXAppList.m Sources/POXSceneHost.m Sources/POXWindow.m Sources/POXHandle.m Sources/POXQuickSwitch.m Sources/POXController.m
PullOverX_CFLAGS = -fobjc-arc -Wno-unused-parameter -Wno-deprecated-declarations
PullOverX_CXXFLAGS = -fobjc-arc -std=c++17
PullOverX_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore
# 私有框架仅用于编译期符号；运行时全部走 duck-typing，见 Sources/POXRuntime.*
PullOverX_PRIVATE_FRAMEWORKS = FrontBoardServices SpringBoardServices BackBoardServices
# 仅注入 SpringBoard 进程，避免全局 openURL hook 影响普通 App
PullOverX_FILTERS = com.apple.springboard

# 偏好设置 Bundle（独立 target，安装到 PreferenceBundles）
SUBPROJECTS += Preferences
include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk

# 打包前清理
after-package::
	@rm -rf $(THEOS_STAGING_DIR)/Library/Application\ Support/PullOverX/.gitkeep

# 安装后由安装脚本 respring
after-install::
	install.exec "killall -9 SpringBoard"
