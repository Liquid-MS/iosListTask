import AppIntents

struct LockScreenShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RenderWallpaperIntent(),
            phrases: ["生成\(.applicationName)锁屏壁纸"],
            shortTitle: "生成锁屏壁纸",
            systemImageName: "photo"
        )
        AppShortcut(
            intent: ConfirmWallpaperAppliedIntent(),
            phrases: ["确认\(.applicationName)壁纸已应用"],
            shortTitle: "确认壁纸已应用",
            systemImageName: "checkmark.circle"
        )
        AppShortcut(
            intent: CompleteCurrentTaskIntent(),
            phrases: ["完成\(.applicationName)的当前任务"],
            shortTitle: "完成当前任务",
            systemImageName: "checkmark"
        )
        AppShortcut(
            intent: AddReminderIntent(),
            phrases: ["用\(.applicationName)记一条待办"],
            shortTitle: "快速记录",
            systemImageName: "plus"
        )
    }
}
