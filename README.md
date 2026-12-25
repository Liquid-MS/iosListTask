# 锁屏任务 · LockScreenTasks

把 iPhone「提醒事项」中的今日待办放到锁屏上。通过实时活动（Live Activities）直接完成、置顶或跳过任务，不需要更换壁纸。任务读写使用系统提醒事项，不需要部署后端或配置 API Key。

## 功能

- **今日清单**：从选中的列表汇总今天到期、逾期一天、已置顶，以及今天在 App 中快速记录的无日期任务。更早逾期的任务仍保留在提醒事项中，置顶后可重新显示。
- **锁屏操作**：点圆圈完成任务，30 秒内可撤销；点图钉切换置顶。跳过仅对当天生效，可在卡片中恢复。任务较多时点「还有 N 项」翻页。
- **添加与编辑**：从锁屏点加号进入 App，选择今天、明天或指定日期；在 App 中点标题改名，也可以重新打开已完成的任务。
- **隐私与显示**：可按列表或全局只显示数量。实时活动不可用时，可添加「今日待办」锁屏小组件。
- **快捷指令**：支持快速记录、完成当前任务和生成锁屏壁纸图片。生成图片不等于自动更换系统壁纸。

## 本地运行

需要 Mac、Xcode 和 iOS 18.0 或更高版本的模拟器运行时。项目使用 SwiftUI、EventKit、WidgetKit、ActivityKit 和 App Intents。以下命令以 Xcode 27.3 为例。

```bash
git clone https://github.com/Liquid-MS/iosListTask.git
cd iosListTask
open LockScreenTasks.xcodeproj
```

1. 在 Xcode 选择 `LockScreenTasks` Scheme 和一台 iPhone 模拟器。如果没有可用设备，在 **Xcode → Settings → Components** 下载 iOS Simulator。
2. 按 `⌘R` 运行。首次打开时点「允许访问」，授予提醒事项完整访问权限。完成和改名会修改系统中的原始任务，建议先用测试列表体验。
3. 在系统「提醒事项」里创建一个列表和一条今天到期的任务。回到 App 的「列表」页选中该列表，在「今日」页点「刷新」，确认任务出现。

## 部署到自己的 iPhone

1. 在 **Xcode → Settings → Accounts** 登录 Apple 账号，使用支持 App Groups 的开发团队。连接并信任 iPhone，按系统提示启用开发者模式。
2. 在项目的 **Signing & Capabilities** 下，为 `LockScreenTasks` 和 `LockScreenTasksControls` 两个 Target 选择同一个 Team，启用自动签名。将 Bundle Identifier 改成团队可用的唯一值，例如主应用 `com.example.LockScreenTasks`、扩展 `com.example.LockScreenTasks.Controls`。
3. 在两个 Target 的 **App Groups** 中勾选同一个已注册的组。如果替换默认的 `group.com.liquid.LockScreenTasks`，请确认以下三处使用完全相同的新值，否则锁屏扩展无法读取主应用的共享数据：
   - `LockScreenTasks/LockScreenTasks.entitlements`
   - `LockScreenTasks/Controls/Controls.entitlements`
   - `LockScreenTasks/Shared/AppConfig.swift` 中的 `suiteName`
4. 选择连接的 iPhone，按 `⌘R` 安装并运行。按上面的步骤授权、选好列表，再锁屏查看卡片。

如果卡片没有出现，在 iPhone 的「设置 → App → 锁屏任务」中检查实时活动权限，重新打开 App 刷新。卡片位置和展示时长由 iOS 管理。也可以长按锁屏 → 自定义 → 锁定屏幕 → 时钟下方的小组件区域，添加「今日待办」。

## 运行测试

在仓库根目录执行以下命令。将 `name` 和 `OS` 替换为第一条命令列出的可用模拟器名称和系统版本。

```bash
xcrun simctl list devices available
xcodebuild test -project LockScreenTasks.xcodeproj \
  -scheme LockScreenTasks \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.3' \
  -only-testing:LockScreenTasksTests
```

单元测试覆盖日期筛选、任务排序、隐私显示和壁纸渲染等规则。去掉最后的 `-only-testing:LockScreenTasksTests` 参数即可一并运行 UI 测试。
