import SwiftUI
import UIKit

struct TodayCardView: View {
    var board: TodayBoard
    var rowLimit: Int
    var interactive = false
    var isAdding = false
    var editingID: String?
    var onBeginAdd: (() -> Void)?
    var onCommitAdd: ((String, Date?, Bool) -> Void)?
    var onBeginEdit: ((ReminderItem) -> Void)?
    var onCommitEdit: ((String) -> Void)?
    var onComplete: ((String) -> Void)?
    var onTogglePin: ((String) -> Void)?
    var onSkipToday: ((String) -> Void)?
    var onOpenCompleted: (() -> Void)?
    var pinnedIDs: Set<String> = []
    var countOnlyListIDs: Set<String> = []

    private var shown: [TodayEntry] {
        interactive ? board.entries : Array(board.entries.prefix(rowLimit))
    }
    private var overflow: Int {
        interactive ? board.hiddenCount : max(0, board.entries.count - shown.count) + board.hiddenCount
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("今日")
                    .font(.headline)
                Spacer()
                Text(board.hiddenCount > 0 && board.entries.isEmpty ? "\(board.hiddenCount) 项" : "剩余 \(board.entries.count + board.hiddenCount) 项")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if board.entries.isEmpty && board.hiddenCount == 0 {
                Text("今天没有要显示的待办")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("今天到期、逾期一天、置顶，以及今天记下的无日期待办会出现在这里。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if board.entries.isEmpty {
                Text("未完成 \(board.hiddenCount) 项")
                    .font(.subheadline)
            } else {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, entry in
                    row(entry, current: index == 0)
                }
                if overflow > 0 {
                    Text("还有 \(overflow) 项")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if interactive {
                if isAdding {
                    AddReminderForm { title, due, hasTime in
                        onCommitAdd?(title, due, hasTime)
                    }
                } else {
                    Button {
                        onBeginAdd?()
                    } label: {
                        Label("添加待办", systemImage: "plus")
                            .font(.subheadline)
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()
            completedSection
        }
        .padding(14)
        .background(.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        )
        .foregroundStyle(.white)
    }

    private var visibleCompleted: [ReminderItem] {
        board.completedItems.filter { !countOnlyListIDs.contains($0.listID) }
    }

    private var completedSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if interactive {
                    Button {
                        onOpenCompleted?()
                    } label: {
                        Text("已办 \(visibleCompleted.count)")
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("已办 \(visibleCompleted.count)")
                }
                Spacer()
                Text("快照 \(Self.time.string(from: board.generatedAt))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            ForEach(visibleCompleted.prefix(2)) { item in
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                    Text(item.title)
                        .font(.caption)
                        .strikethrough()
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(TodayRules.completedLabel(done: item.completionDate, now: board.generatedAt))
                        .font(.caption2)
                }
                .foregroundStyle(.white.opacity(0.75))
            }
        }
    }

    private func row(_ entry: TodayEntry, current: Bool) -> some View {
        HStack(alignment: current ? .top : .center, spacing: 8) {
            if interactive {
                Button {
                    onComplete?(entry.item.id)
                } label: {
                    Image(systemName: current ? "largecircle.fill.circle" : "circle")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("完成\(entry.item.title)")
            } else {
                Image(systemName: current ? "largecircle.fill.circle" : "circle")
                    .font(.caption)
            }
            VStack(alignment: .leading, spacing: 2) {
                if current {
                    Text("当前任务")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.7))
                }
                if interactive, editingID == entry.item.id {
                    CardTitleRow(
                        placeholder: "待办",
                        confirmTitle: "保存",
                        initial: entry.item.title
                    ) { title in
                        onCommitEdit?(title)
                    }
                    .id(entry.item.id)
                } else {
                    Text(entry.item.title)
                        .font(.subheadline)
                        .lineLimit(current ? 2 : 1)
                        .onTapGesture {
                            if interactive { onBeginEdit?(entry.item) }
                        }
                        .accessibilityAddTraits(interactive ? .isButton : [])
                        .accessibilityHint(interactive ? "轻点修改标题" : "")
                }
            }
            Spacer()
            Text(TodayRules.timeLabel(for: entry, now: board.generatedAt))
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
            if interactive {
                Button {
                    onTogglePin?(entry.item.id)
                } label: {
                    Image(systemName: pinnedIDs.contains(entry.item.id) ? "pin.fill" : "pin")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(pinnedIDs.contains(entry.item.id) ? "取消置顶\(entry.item.title)" : "置顶\(entry.item.title)")
                Button {
                    onSkipToday?(entry.item.id)
                } label: {
                    Text("跳过")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("今天先跳过\(entry.item.title)")
            }
        }
        .padding(.vertical, current ? 6 : 2)
        .padding(.horizontal, 6)
        .background(current ? Color.white.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contextMenu {
            if interactive {
                Button(pinnedIDs.contains(entry.item.id) ? "取消置顶" : "置顶") {
                    onTogglePin?(entry.item.id)
                }
                Button("今天先跳过") {
                    onSkipToday?(entry.item.id)
                }
            }
        }
    }

    private static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}

private enum AddDayChoice: String, CaseIterable {
    case today = "今天"
    case tomorrow = "明天"
    case custom = "日期"
    case undated = "无日期"
}

private struct AddReminderForm: View {
    var onCommit: (String, Date?, Bool) -> Void
    @State private var dayChoice: AddDayChoice = .today
    @State private var customDate = Date()
    @State private var hasTime = false
    @State private var time = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.caption)
                CardTitleRow(placeholder: "写一条待办", confirmTitle: "添加") { title in
                    let resolved = resolvedDue()
                    onCommit(title, resolved.due, resolved.hasTime)
                }
            }
            HStack(spacing: 6) {
                ForEach(AddDayChoice.allCases, id: \.self) { choice in
                    Button(choice.rawValue) {
                        dayChoice = choice
                    }
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(dayChoice == choice ? Color.white.opacity(0.22) : Color.white.opacity(0.08), in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityLabel(choice.rawValue)
                    .accessibilityAddTraits(dayChoice == choice ? .isSelected : [])
                }
            }
            if dayChoice == .custom {
                DatePicker("日期", selection: $customDate, displayedComponents: .date)
                    .font(.caption)
                    .labelsHidden()
                    .accessibilityLabel("日期")
            }
            if dayChoice != .undated {
                Toggle("具体时间", isOn: $hasTime)
                    .font(.caption)
                if hasTime {
                    DatePicker("时间", selection: $time, displayedComponents: .hourAndMinute)
                        .font(.caption)
                        .labelsHidden()
                        .accessibilityLabel("时间")
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func resolvedDue() -> (due: Date?, hasTime: Bool) {
        let calendar = Calendar.current
        let day: Date?
        switch dayChoice {
        case .today:
            day = calendar.startOfDay(for: Date())
        case .tomorrow:
            day = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))
        case .custom:
            day = calendar.startOfDay(for: customDate)
        case .undated:
            day = nil
        }
        guard let day else { return (nil, false) }
        guard hasTime else { return (day, false) }
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        let dated = calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: day)
        return (dated ?? day, true)
    }
}

private struct CardTitleRow: View {
    var placeholder: String
    var confirmTitle: String
    var initial = ""
    var onCommit: (String) -> Void
    @State private var text: String
    @State private var controller = CardFieldController()

    init(
        placeholder: String,
        confirmTitle: String,
        initial: String = "",
        onCommit: @escaping (String) -> Void
    ) {
        self.placeholder = placeholder
        self.confirmTitle = confirmTitle
        self.initial = initial
        self.onCommit = onCommit
        _text = State(initialValue: initial)
    }

    var body: some View {
        HStack(spacing: 8) {
            CardIMEField(
                placeholder: placeholder,
                text: $text,
                controller: controller,
                onSubmit: commit
            )
            .frame(maxWidth: .infinity, minHeight: 22)
            Button(confirmTitle, action: commit)
                .font(.caption)
        }
    }

    private func commit() {
        onCommit(controller.committedText(fallback: text))
    }
}

private final class CardFieldController {
    weak var field: UITextField?
    var latestText = ""

    func committedText(fallback: String) -> String {
        guard let field else { return latestText.isEmpty ? fallback : latestText }
        if field.markedTextRange != nil {
            field.unmarkText()
        }
        let value = field.text ?? ""
        if !value.isEmpty { return value }
        if !latestText.isEmpty { return latestText }
        return fallback
    }
}

private struct CardIMEField: UIViewRepresentable {
    var placeholder: String
    @Binding var text: String
    var controller: CardFieldController
    var onSubmit: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onSubmit: onSubmit)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.placeholder = placeholder
        field.accessibilityLabel = placeholder
        field.text = text
        field.textColor = .white
        field.tintColor = .white
        field.font = .preferredFont(forTextStyle: .subheadline)
        field.returnKeyType = .done
        field.borderStyle = .none
        field.backgroundColor = .clear
        field.keyboardType = .default
        field.autocapitalizationType = .none
        field.autocorrectionType = .yes
        field.spellCheckingType = .no
        field.textContentType = nil
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.white.withAlphaComponent(0.45)]
        )
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged), for: .editingChanged)
        controller.field = field
        controller.latestText = text
        context.coordinator.controller = controller
        context.coordinator.needsFocus = true
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.text = $text
        context.coordinator.onSubmit = onSubmit
        context.coordinator.controller = controller
        controller.field = field
        if !field.isFirstResponder, field.markedTextRange == nil, (field.text ?? "") != text {
            field.text = text
        }
        if context.coordinator.needsFocus {
            context.coordinator.needsFocus = false
            DispatchQueue.main.async {
                field.becomeFirstResponder()
            }
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>
        var onSubmit: () -> Void
        var controller: CardFieldController?
        var needsFocus = false

        init(text: Binding<String>, onSubmit: @escaping () -> Void) {
            self.text = text
            self.onSubmit = onSubmit
        }

        @objc func editingChanged(_ field: UITextField) {
            controller?.latestText = field.text ?? ""
            guard field.markedTextRange == nil else { return }
            text.wrappedValue = field.text ?? ""
        }

        func textFieldShouldEndEditing(_ textField: UITextField) -> Bool {
            if textField.markedTextRange != nil {
                textField.unmarkText()
            }
            controller?.latestText = textField.text ?? ""
            text.wrappedValue = textField.text ?? ""
            return true
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            if textField.markedTextRange != nil {
                textField.unmarkText()
            }
            controller?.latestText = textField.text ?? ""
            text.wrappedValue = textField.text ?? ""
            onSubmit()
            return true
        }
    }
}

struct WallpaperCanvas: View {
    var board: TodayBoard
    var rowLimit: Int
    var offset: Double
    var size: CGSize
    var countOnlyListIDs: Set<String> = []

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.07, green: 0.16, blue: 0.15)
            TodayCardView(
                board: board,
                rowLimit: rowLimit,
                countOnlyListIDs: countOnlyListIDs
            )
            .padding(.horizontal, 22)
            .padding(.top, 236 + offset)
        }
        .frame(width: size.width, height: size.height)
    }
}

enum WallpaperRenderer {
    @MainActor
    static func render(
        board: TodayBoard,
        rowLimit: Int,
        offset: Double,
        countOnlyListIDs: Set<String> = []
    ) throws -> Data {
        let size = UIScreen.main.bounds.size
        let view = WallpaperCanvas(
            board: board,
            rowLimit: rowLimit,
            offset: offset,
            size: size,
            countOnlyListIDs: countOnlyListIDs
        )
        let renderer = ImageRenderer(content: view)
        renderer.scale = UIScreen.main.scale
        guard let image = renderer.uiImage, let data = image.pngData() else {
            throw StoreError.missingList
        }
        return data
    }
}
