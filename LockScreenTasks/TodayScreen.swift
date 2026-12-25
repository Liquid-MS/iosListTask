import SwiftUI
import UIKit

struct TodayScreen: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationStack {
            Group {
                if model.needsPermission {
                    permission
                } else {
                    content
                }
            }
            .navigationTitle("今日")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("刷新") { Task { await model.reload() } }
                }
            }
        }
    }

    private var permission: some View {
        ContentUnavailableView {
            Label("需要提醒事项", systemImage: "checklist")
        } description: {
            Text("任务只保存在系统提醒事项里。允许访问后才能生成今日主卡。")
        } actions: {
            Button("允许访问") { Task { await model.requestAccess() } }
            Button("打开系统设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let notice = model.notice {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let message = model.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let title = model.undoCompleteTitle, model.undoCompleteID != nil, AppConfig.shared.isUndoAvailable() {
                    HStack {
                        Text("已完成 \(title)")
                        Spacer()
                        Button("撤销") { model.undoComplete() }
                    }
                    .font(.subheadline)
                }

                if let board = model.board {
                    TodayCardView(
                        board: board,
                        rowLimit: model.rowLimit,
                        interactive: true,
                        isAdding: model.isAdding,
                        editingID: model.editingID,
                        onBeginAdd: { model.beginAdd() },
                        onCommitAdd: { title, due, hasTime in
                            Task { await model.addDraft(title, due: due, hasTime: hasTime) }
                        },
                        onBeginEdit: { model.beginEdit($0) },
                        onCommitEdit: { title in model.commitEdit(title) },
                        onComplete: { model.complete($0) },
                        onTogglePin: { model.togglePin($0) },
                        onSkipToday: { model.skipToday($0) },
                        onOpenCompleted: { model.showCompleted = true },
                        pinnedIDs: Set(model.pinnedIDs),
                        countOnlyListIDs: Set(model.countOnlyListIDs)
                    )
                }

                widgetPreview

                skippedSection

                Text("今天到期、逾期一天、置顶，以及今天记下的无日期待办会出现在这里。点标题可以改字，点圆圈完成，点图钉置顶，点跳过可今天先移出。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $model.showCompleted) {
            completedSheet
        }
    }

    private var completedSheet: some View {
        NavigationStack {
            List {
                if let items = model.board?.completedItems, !items.isEmpty {
                    ForEach(items) { item in
                        HStack {
                            Text(item.title)
                                .strikethrough()
                            Spacer()
                            if let done = item.completionDate {
                                Text(TodayRules.completedLabel(done: done, now: Date()))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Button("重新打开") { model.reopen(item.id) }
                        }
                    }
                } else {
                    Text("今天还没有完成的待办")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("今日已完成")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { model.showCompleted = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var widgetPreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("锁屏小组件")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            TodayWidgetCard(
                payload: WidgetPayload.make(
                    board: model.board,
                    error: model.message,
                    countOnlyListIDs: Set(model.countOnlyListIDs),
                    countOnlyAll: model.countOnlyAll
                )
            )
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(width: 172, height: 76, alignment: .leading)
            .background(Color.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    @ViewBuilder
    private var skippedSection: some View {
        if let items = model.board?.skippedItems, !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("今天先跳过 \(items.count)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ForEach(items) { item in
                    HStack {
                        Text(item.title)
                        Spacer()
                        Button("恢复") { model.unskip(item.id) }
                    }
                    .font(.subheadline)
                }
            }
        }
    }

}
