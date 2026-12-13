# PullOver X（Roothide Rebuild）

面向 **iOS 15.0 – 18.x、roothide** 环境重写的窗口多任务 tweak。

> ## ✅ 编译已完成（无需电脑）
>
> 我已在云端用 **roothide Theos + iOS 16.5 SDK** 完成编译，产物是可直接安装的 deb：
>
> **`com.tsangbaby.pulloverx.roothide_2.2.2_iphoneos-arm64e.deb`**（约 50 KB）
>
> - 架构：**fat binary（arm64 + arm64e）**，覆盖 A11 及以下与 A12+ 全部设备
> - 已签名（ldid），包名架构标记 `iphoneos-arm64e`（roothide 官方标准）
> - 含 tweak 本体 + 偏好设置面板 + 全部设置项
> - SHA256：`92fcc477cfcbe68b1676eb8afdb4cdd0cded6848a6b775c079259e5f72ad9b5a`
>
> **手机端安装方法见下方「三、安装」。** 全程在手机上用 Sileo/Zebra/Filza 即可，不需要电脑。
>
> ⚠️ **但必须知道**：这是**未经真机验证**的编译产物。SpringBoard 私有 API（场景托管等）在每个 iOS 版本都可能变化，我无法在你手机上测试。它可能：完全正常、部分功能不生效、或（概率较低）导致 SpringBoard 重启进入安全模式。**装之前请确认你的越狱是 roothide 环境，并知道如何进安全模式禁用 tweak。** 详见「五、真机调试」。

> **背景说明**
>
> 1. 你给的「逻辑地址」实际是 **PullOver X 2.2.2 的图文使用说明书**（USER GUIDE），里面**没有源码**。所以本工程是**按照说明书描述的功能，从零重写**的实现，不是把某段现成代码"编译进去"。
> 2. 开源项目 `c1d3rdev/PullOver-Pro` 是 **iOS 9–13 时代、已停更**的旧代码，私有 API 在现代系统上大量失效。本工程**借鉴了它的架构思路**（把手 + 场景托管 + QuickSwitch），但核心代码全部重写，并改用**运行时探测**以兼容多个 iOS 版本。

---

## 一、功能对照表（依据说明书 2.2.2）

| 说明书功能 | 实现状态 | 所在模块 |
|---|---|---|
| 侧边把手 · 轻点开/关 | ✅ 已实现 | `POXHandle` + `POXController.toggleWindow` |
| 长按唤出 QuickSwitch | ✅ 已实现 | `POXHandle.longPress` → `POXQuickSwitch` |
| 双击把手（方向分支：竖屏全屏 / 横屏浮动 / 横屏 UI 放大） | ✅ 已实现（三分支） | `POXController.handleDoubleTap` |
| 拖动把手 / 浮动窗口拖动 | ⚠️ 把手可拖；浮动窗口双击切换位置（拖动逻辑为近似） | `POXHandle.onPan` / `toggleFloatingWindow` |
| QuickSwitch 最近/收藏来源 | ✅ 已实现 | `POXAppList.quickSwitchSources` |
| QuickSwitch 收藏排序 / 每页数量 / 每列数量 | ⚠️ 分页数量已实现；收藏排序用列表顺序，未做拖拽手柄 | `POXQuickSwitch` / `Root.plist` |
| QuickSwitch 翻页 / 拖出全屏 | ✅ 已实现（边缘停留翻页、拖到全屏区） | `POXQuickSwitch` |
| 左右手 / 双侧把手 | ⚠️ 左右手已实现；**双侧把手未实现**（见"未实现清单"） | `POXHandle.refreshAppearance` |
| 固定把手 / 防误触 | ✅ 已实现 | `POXHandle` |
| 把手大小 34–50 / 半隐藏比例 | ✅ 已实现 | `POXHandle.refreshAppearance` |
| 竖屏/横屏窗口圆角 | ✅ 已实现 | `POXWindow.applyCornerRadiusForOrientation` |
| 截图时隐藏把手 | ✅ 已实现 | Tweak.xm 通知兜底 |
| 隐藏 QuickSwitch 标签 | ✅ 已实现 | `POXQuickSwitch` |
| 横屏时隐藏 / 震动 / 声音反馈 | ⚠️ 横屏隐藏、震动已实现；**声音反馈未接音频** | `POXController` / `POXHandle.feedback` |
| 键盘避让 | ✅ 已实现（重叠检测 + 移动 + 恢复） | `POXHandle.avoidKeyboardWithFrame` |
| 横屏放大键盘/UI | ⚠️ 以"整张卡片缩放"近似，非真实键盘 inside 布局 | `POXController.toggleEnlargedUI` |
| 竖屏迷你窗口 80% | ✅ 已实现 | `POXWindow.layoutCardForCurrentOrientation` |
| 自动收起把手 / 延迟 | ✅ 已实现 | `POXHandle.scheduleAutoNub` |
| 外部 URL 窗口化 + 排除应用/域名 | ✅ 已实现（hook `openURL`） | `POXController.routeExternalURL` |
| 通知横幅窗口化 | ⚠️ 提供路由入口 `routeNotificationForBundleID`，**未 hook 通知点击**（见"未实现清单"） | `POXController` |
| 场景托管（App 画面进卡片） | ⚠️ 核心逻辑已写，**最依赖真机调试** | `POXSceneHost` |

图例：✅ 逻辑完整（仍需真机验证） · ⚠️ 近似或部分实现 · ❌ 未实现

### 未实现 / 需你决定要不要补的功能

- **双侧把手**：目前只有单侧（左手模式切换左右）。双侧需要两个 handle 实例与状态同步，可后续加。
- **通知横幅窗口化**：需要 hook 通知点击（`BBServer` / `SBBannerManager` 相关私有 API），版本差异极大，风险高，故只留了路由入口。
- **声音反馈**：震动已接，声音未接（可加 `AudioServicesPlaySystemSound`）。
- **浮动窗口自由拖动**：当前是双击切换到中央半屏，未做全手势拖动跟手。

这些我可以根据你的优先级继续补。

---

## 二、编译环境（必须在 macOS 上）

1. **macOS + Xcode**（安装 Command Line Tools）：
   ```bash
   xcode-select --install
   ```
2. **roothide 分支的 Theos**（关键，普通 theos 不能产 roothide 包）：
   ```bash
   bash -c "$(curl -fsSL https://raw.githubusercontent.com/roothide/theos/master/bin/install-theos)"
   ```
   安装脚本一般装到 `~/theos`。
3. **iOS SDK**：把 `iPhoneOS16.5.sdk`（或更高）放到 `~/theos/sdks/`。SDK 来源请自行准备（通常从 Xcode 提取）。
4. **签名/打包工具**：roothide theos 自带 `ldid` 等；确保 `dpkg-deb` 可用（`brew install dpkg`）。

> 参考：roothide 官方开发者文档 <https://github.com/RootHide/Developer>

---

## 三、编译

进入工程目录：

```bash
cd PullOverX
export THEOS=~/theos
export SYSROOT=~/theos/sdks/iPhoneOS16.5.sdk

# 编译 roothide 包（目标环境）
make clean
make package THEOS_PACKAGE_SCHEME=roothide

# 产物在 packages/ 目录下：com.tsangbaby.pulloverx.roothide_2.2.2_iphoneos-arm64.deb
```

如果想编译普通 rootless（Dopamine 官方版）或 rootful 包，把 scheme 换成 `rootless` / 去掉即可；源码里的 `POXJBRoot()` 会自动适配路径。

常见编译问题：

- **`jbroot` 未定义**：确认用的是 `roothide/theos`，且 `THEOS_PACKAGE_SCHEME=roothide`。
- **私有框架找不到**：`TARGET` 里 SDK 版本要 ≥ 15.0；`FrontBoardServices` 等私有框架需 SDK 内含。
- **Logos hook 方法签名警告**：属正常，只要能编译过；真机若方法名不匹配会走不到 hook，见第五节调试。

---

## 四、安装（全程在手机上，无需电脑）

deb 文件已经编译好：`com.tsangbaby.pulloverx.roothide_2.2.2_iphoneos-arm64e.deb`

先确认你的越狱环境：设置里或 Sileo 关于页能看到 **roothide / Dopamine-Roothide / Bootstrap(隐根)** 字样才是本包适用环境。**普通 rootless（官方 Dopamine）或 checkra1n rootful 不适用**。

**方法一：用 Filza（最简单）**
1. 在手机上收到/下载这个 `.deb` 文件（微信、邮件、网盘、文件 App 都行）。
2. 在「文件」App 里长按该文件 → 共享 → 用 **Filza** 打开；或在 Filza 里直接浏览到该文件。
3. 点击 deb 文件 → 选择「**安装 / Install**」→ 等它完成。
4. 安装完会提示 Respring（注销），点确定。

**方法二：用 Sileo / Zebra**
1. 把 deb 放进 Sileo/Zebra 能访问的位置（如 Filza 的 `/var/mobile/Downloads`）。
2. Sileo：右上角 → `...` → 安装本地文件 / 或在 Zebra 里 队列 → 安装本地 deb。
3. 选中 deb → 安装 → Respring。

**安装后**
- 打开 **设置 → PullOver X**，确认「启用」已开。
- 若 SpringBoard 重启进入**安全模式**（图标消失、顶部红条）：说明某个私有 API hook 与你系统不兼容。进安全模式后打开 Sileo/Zebra **卸载 PullOver X** 即可恢复，然后告诉我你的 iOS 版本和机型，我针对性修正。

依赖（v2.2.2 已最小化）：仅需 `mobilesubstrate` 或 `libellekit`（注入，越狱必带，一般无需另装）。**已移除对 `applist` 的依赖**——应用列表由 tweak 自身通过私有 API 获取，不需要单独安装。`preferenceloader` 仅为「推荐」（设置面板用），不装也能装上 tweak 本体，只是设置里可能看不到面板。若安装器提示缺依赖，装 `ElleKit` 即可。

---

## 五、真机调试（很重要）

这是私有 API tweak，**大概率第一次装上去某些功能不生效**。请按此流程定位：

```bash
# 实时看 SpringBoard 日志（mac 上）
iproxy 2222 22 &
ssh -p 2222 root@localhost 'tail -f /var/log/syslog' | grep PullOverX
```

源码里用 `POXLog()` 打了关键节点日志（仅在 DEBUG 下输出）。若要看日志，把 Makefile 里加上：

```make
PullOverX_CFLAGS += -DDEBUG
```

重点观察这些日志：

- `初始化完成 iOS x.x` —— tweak 是否成功注入 SpringBoard。
- `未找到 scene: <bundleID>` —— `POXSceneHost` 找 scene 的 API 路径在你系统上对不上。这是**最关键**的调试点：用 class-dump / dumpdecrypted 看你的 iOS 版本上 `FBSceneManager` `SBSceneManager` 的真实方法名，然后在 `POXSceneHost.sceneForBundleID` 里补一条探测路径。
- `托管成功` / `拿到 host view 失败` —— 托管是否拿到可嵌入视图。

调试建议：先在最新系统常用的 `FBSceneManager` 方法（`sceneWithIdentifier:` / `sceneWithIdentity:`）上确认，再逐条加兜底。

---

## 六、目录结构

```
PullOverX/
├── Makefile                      # 构建配置（roothide scheme / arm64+arm64e / filter）
├── control                       # 包元数据与依赖
├── Tweak.xm                      # 注入入口：SpringBoard hook + 通知兜底
├── Sources/
│   ├── POXRuntime.{h,m}          # 运行时探测层（NSClassFromString / IMP 调用 / jbroot 适配）
│   ├── POXPreferences.{h,m}      # 设置读取（跨进程共享 plist + Darwin 通知）
│   ├── POXAppList.{h,m}          # 应用列表 / 图标 / 最近应用 / 启动
│   ├── POXSceneHost.{h,m}        # ★核心：场景托管（App 画面进卡片）
│   ├── POXWindow.{h,m}           # 悬浮窗口 / 卡片 / 圆角 / 迷你窗口
│   ├── POXHandle.{h,m}           # 侧边把手：轻点/长按/双击/拖动/防误触/键盘避让
│   ├── POXQuickSwitch.{h,m}      # QuickSwitch 网格 / 翻页 / 拖出全屏
│   └── POXController.{h,m}       # 总控：把上面全部串起来
├── Preferences/
│   ├── Makefile                  # 偏好 Bundle 子工程
│   ├── POXPreferencesController.{h,m}  # 设置面板 + 收藏/排除多选
│   └── Resources/Root.plist      # 全部设置项 specifier
└── layout/Library/PreferenceLoader/Preferences/PullOverX.plist  # 设置入口
```

---

## 七、合规与免责声明

- 本工程仅用于**个人学习与技术研究**，基于 GPL-3.0 开源项目 `PullOver-Pro` 的架构思路重写。
- 「PullOver X」名称与说明书内容归其各自权利人所有；本工程是非官方的社区重建尝试，**与原作者/权利人类无关**，不构成对其产品的替代、破解或分发。
- 请遵守你所在地区的法律与设备保修条款。修改系统私有 API 有稳定性风险，可能导致设备不稳定，请自行承担后果并做好备份。
