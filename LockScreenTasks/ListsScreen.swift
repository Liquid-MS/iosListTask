import SwiftUI

struct ListsScreen: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationStack {
            List {
                Section("展示哪些列表") {
                    Text("今天到期、逾期一天、置顶，以及今天记下的无日期待办，会出现在今日列表和锁屏卡片上。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if model.lists.isEmpty {
                        Text(model.needsPermission ? "先允许访问提醒事项。" : "没有可用的提醒事项列表。")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(model.lists) { list in
                        Toggle(list.title, isOn: Binding(
                            get: { model.selectedListIDs.contains(list.id) },
                            set: { _ in model.toggleList(list.id) }
                        ))
                    }
                }
                Section("只显示条数") {
                    Toggle("全部只显示条数", isOn: $model.countOnlyAll)
                        .onChange(of: model.countOnlyAll) { _, enabled in
                            AppConfig.shared.countOnlyAll = enabled
                            Task { await model.reload() }
                        }
                    Text("打开后，锁屏卡片和小组件只显示数量，不显示标题。App 里仍可查看和完成。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("也可以只隐藏某一张列表的标题。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ForEach(model.lists.filter { model.selectedListIDs.contains($0.id) }) { list in
                        Toggle(list.title, isOn: Binding(
                            get: { model.countOnlyListIDs.contains(list.id) },
                            set: { _ in model.toggleCountOnly(list.id) }
                        ))
                    }
                }
                Section("快速记录写入") {
                    Picker("收件箱", selection: $model.inboxListID) {
                        Text("未选择").tag(Optional<String>.none)
                        ForEach(model.lists) { list in
                            Text(list.title).tag(Optional(list.id))
                        }
                    }
                    .onChange(of: model.inboxListID) { _, _ in model.saveLayout() }
                }
            }
            .navigationTitle("列表")
            .task {
                if model.lists.isEmpty {
                    await model.reload()
                }
            }
        }
    }
}
