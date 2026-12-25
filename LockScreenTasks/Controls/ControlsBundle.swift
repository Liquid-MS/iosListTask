import AppIntents
import SwiftUI
import WidgetKit

@main
struct ControlsBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        TodayLiveActivity()
        CompleteControl()
        RecordControl()
    }
}

struct CompleteControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.liquid.LockScreenTasks.complete") {
            ControlWidgetButton(action: CompleteCurrentTaskIntent()) {
                Label("完成当前任务", systemImage: "checkmark")
            }
        }
        .displayName("完成当前任务")
        .description("完成锁屏快照里的当前任务。")
    }
}

struct RecordControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.liquid.LockScreenTasks.record") {
            ControlWidgetButton(action: AddReminderIntent()) {
                Label("快速记录", systemImage: "plus")
            }
        }
        .displayName("快速记录")
        .description("把一句话写入指定收件箱。")
    }
}
