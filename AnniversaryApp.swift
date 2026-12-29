import SwiftUI

@main
struct AnniversaryApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
        }
    }
}

// MARK: - Model

enum AccentTint: String, CaseIterable, Identifiable, Codable {
    case terracotta, sage, slate, plum, amber, rose

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .terracotta: Color(red: 0.78, green: 0.42, blue: 0.31)
        case .sage:       Color(red: 0.37, green: 0.54, blue: 0.45)
        case .slate:      Color(red: 0.34, green: 0.45, blue: 0.58)
        case .plum:       Color(red: 0.53, green: 0.38, blue: 0.52)
        case .amber:      Color(red: 0.76, green: 0.55, blue: 0.24)
        case .rose:       Color(red: 0.72, green: 0.38, blue: 0.45)
        }
    }

    var label: String {
        switch self {
        case .terracotta: "陶土"
        case .sage:       "鼠尾草"
        case .slate:      "灰蓝"
        case .plum:       "梅紫"
        case .amber:      "琥珀"
        case .rose:       "蔷薇"
        }
    }
}

struct Anniversary: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var date: Date
    var emoji: String = "🌿"
    var repeatsYearly: Bool = true
    var isPinned: Bool = false
    var tint: AccentTint = .terracotta

    struct Status {
        let days: Int
        let headline: String      // "还有" / "已过" / "就是今天"
        let subtitle: String      // formatted target/origin date
        let isUpcoming: Bool
        let isToday: Bool
    }

    func status(relativeTo now: Date = .now, calendar: Calendar = .current) -> Status {
        let today = calendar.startOfDay(for: now)
        let origin = calendar.startOfDay(for: date)

        if repeatsYearly {
            let comps = calendar.dateComponents([.month, .day], from: origin)
            let todayComps = calendar.dateComponents([.month, .day], from: today)
            let next: Date
            if comps.month == todayComps.month && comps.day == todayComps.day {
                next = today
            } else {
                // nextTimePreservingSmallerComponents maps Feb 29 to Feb 28 in non-leap years.
                next = calendar.nextDate(
                    after: today,
                    matching: comps,
                    matchingPolicy: .nextTimePreservingSmallerComponents
                ) ?? origin
            }
            let diff = calendar.dateComponents([.day], from: today, to: next).day ?? 0
            let totalDays = calendar.dateComponents([.day], from: origin, to: today).day
            let extra = (totalDays ?? -1) > 0 ? " · 已过 \(totalDays!) 天" : ""
            return Status(
                days: abs(diff),
                headline: diff == 0 ? "就是今天" : "还有",
                subtitle: next.formatted(.dateTime.year().month().day()) + extra,
                isUpcoming: diff > 0,
                isToday: diff == 0
            )
        } else {
            let diff = calendar.dateComponents([.day], from: today, to: origin).day ?? 0
            let headline = diff == 0 ? "就是今天" : (diff > 0 ? "还有" : "已过")
            return Status(
                days: abs(diff),
                headline: headline,
                subtitle: origin.formatted(.dateTime.year().month().day()),
                isUpcoming: diff > 0,
                isToday: diff == 0
            )
        }
    }

    static let samples: [Anniversary] = [
        Anniversary(
            title: "我们在一起",
            date: Calendar.current.date(byAdding: .day, value: -520, to: .now) ?? .now,
            emoji: "🤍",
            repeatsYearly: false,
            isPinned: true,
            tint: .terracotta
        ),
        Anniversary(
            title: "生日",
            date: Calendar.current.date(byAdding: .day, value: 42, to: .now) ?? .now,
            emoji: "🎂",
            repeatsYearly: true,
            isPinned: false,
            tint: .sage
        ),
        Anniversary(
            title: "出发去海边",
            date: Calendar.current.date(byAdding: .day, value: 18, to: .now) ?? .now,
            emoji: "🌊",
            repeatsYearly: false,
            isPinned: false,
            tint: .slate
        )
    ]
}

// MARK: - Home

struct HomeView: View {
    // ponytail: UserDefaults JSON is plenty for hundreds of items; move to SwiftData if scaling or adding iCloud sync.
    @AppStorage("anniversaries_v1") private var rawData: Data = Data()
    @State private var items: [Anniversary] = []
    @State private var editingItem: Anniversary?
    @State private var showingNew = false
    @State private var decodeFailed = false

    private var sortedItems: [Anniversary] {
        items.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            let l = lhs.status()
            let r = rhs.status()
            if l.isToday != r.isToday { return l.isToday }
            if l.isUpcoming != r.isUpcoming { return l.isUpcoming }
            return l.days < r.days
        }
    }

    private var heroItem: Anniversary? {
        sortedItems.first
    }

    private var restItems: [Anniversary] {
        Array(sortedItems.dropFirst())
    }

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    ContentUnavailableView {
                        Label("还没有纪念日", systemImage: "calendar.badge.plus")
                    } description: {
                        Text("记下重要的日子，看看已经走过或还要等多久。")
                    } actions: {
                        Button("添加第一个") { showingNew = true }
                            .buttonStyle(.borderedProminent)
                            .tint(AccentTint.terracotta.color)
                    }
                } else {
                    List {
                        if let hero = heroItem {
                            Section {
                                HeroCard(item: hero)
                                    .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                    .onTapGesture { editingItem = hero }
                                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                        deleteButton(for: hero)
                                    }
                                    .swipeActions(edge: .leading) {
                                        pinButton(for: hero)
                                    }
                                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                                    .listRowBackground(Color.clear)
                                    .listRowSeparator(.hidden)
                            }
                        }

                        if !restItems.isEmpty {
                            Section {
                                ForEach(restItems) { item in
                                    RowCard(item: item)
                                        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                        .onTapGesture { editingItem = item }
                                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                            deleteButton(for: item)
                                        }
                                        .swipeActions(edge: .leading) {
                                            pinButton(for: item)
                                        }
                                        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                                        .listRowBackground(Color.clear)
                                        .listRowSeparator(.hidden)
                                }
                            } header: {
                                Text("全部日子")
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .textCase(nil)
                                    .padding(.leading, 4)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(Color(.systemGroupedBackground))
                }
            }
            .navigationTitle("纪念日")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingNew = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("添加纪念日")
                }
            }
            .sheet(isPresented: $showingNew) {
                EditorSheet(item: nil) { newItem in
                    withAnimation(.spring(duration: 0.35)) {
                        applyPinRule(to: newItem)
                        items.append(newItem)
                        save()
                    }
                }
            }
            .sheet(item: $editingItem) { target in
                EditorSheet(item: target) { updated in
                    withAnimation(.spring(duration: 0.35)) {
                        if let idx = items.firstIndex(where: { $0.id == updated.id }) {
                            applyPinRule(to: updated)
                            items[idx] = updated
                            save()
                        }
                    }
                } onDelete: {
                    withAnimation(.spring(duration: 0.35)) {
                        delete(target)
                    }
                }
            }
            .alert("数据读取失败", isPresented: $decodeFailed) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text("本地纪念日数据已损坏，为避免覆盖原有记录，本次不会自动写入示例数据。")
            }
        }
        .onAppear(perform: load)
    }

    private func deleteButton(for item: Anniversary) -> some View {
        Button(role: .destructive) {
            withAnimation(.spring(duration: 0.3)) {
                delete(item)
            }
        } label: {
            Label("删除", systemImage: "trash")
        }
    }

    private func pinButton(for item: Anniversary) -> some View {
        Button {
            withAnimation(.spring(duration: 0.35)) {
                togglePin(item)
            }
        } label: {
            Label(item.isPinned ? "取消置顶" : "置顶", systemImage: item.isPinned ? "pin.slash" : "pin")
        }
        .tint(item.tint.color)
    }

    private func applyPinRule(to item: Anniversary) {
        if item.isPinned {
            for idx in items.indices where items[idx].id != item.id {
                items[idx].isPinned = false
            }
        }
    }

    private func togglePin(_ item: Anniversary) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        let nextState = !items[idx].isPinned
        for i in items.indices {
            items[i].isPinned = false
        }
        items[idx].isPinned = nextState
        save()
    }

    private func delete(_ item: Anniversary) {
        items.removeAll { $0.id == item.id }
        save()
    }

    private func load() {
        if rawData.isEmpty {
            items = Anniversary.samples
            save()
            return
        }
        do {
            items = try JSONDecoder().decode([Anniversary].self, from: rawData)
        } catch {
            decodeFailed = true
        }
    }

    private func save() {
        guard !decodeFailed else { return }
        if let encoded = try? JSONEncoder().encode(items) {
            rawData = encoded
        }
    }
}

// MARK: - Cards

private struct HeroCard: View {
    let item: Anniversary

    var body: some View {
        let status = item.status()
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center) {
                Text(item.emoji)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.18), in: Circle())

                Spacer()

                if item.isPinned {
                    Label("置顶", systemImage: "pin.fill")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.18), in: Capsule())
                } else if item.repeatsYearly {
                    Text("每年")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.18), in: Capsule())
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)

                Text(status.subtitle)
                    .font(.subheadline)
                    .opacity(0.85)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if status.isToday {
                    Text("就是今天")
                        .font(.system(size: 40, weight: .semibold, design: .serif))
                } else {
                    Text(status.headline)
                        .font(.subheadline.weight(.medium))
                        .opacity(0.85)
                    Text("\(status.days)")
                        .font(.system(size: 56, weight: .semibold, design: .serif))
                        .monospacedDigit()
                    Text("天")
                        .font(.title3.weight(.medium))
                        .opacity(0.9)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [item.tint.color, item.tint.color.opacity(0.82)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .shadow(color: item.tint.color.opacity(0.22), radius: 14, x: 0, y: 8)
    }
}

private struct RowCard: View {
    let item: Anniversary

    var body: some View {
        let status = item.status()
        HStack(spacing: 14) {
            Text(item.emoji)
                .font(.title3)
                .frame(width: 44, height: 44)
                .background(item.tint.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(item.title)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    if item.repeatsYearly {
                        Image(systemName: "repeat")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(status.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                if status.isToday {
                    Text("今天")
                        .font(.system(.title3, design: .serif, weight: .semibold))
                        .foregroundStyle(item.tint.color)
                } else {
                    Text("\(status.days)")
                        .font(.system(size: 28, weight: .semibold, design: .serif))
                        .monospacedDigit()
                        .foregroundStyle(item.tint.color)
                    Text("\(status.headline) · 天")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Editor

private struct EditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let isEditing: Bool
    let onSave: (Anniversary) -> Void
    let onDelete: (() -> Void)?

    @State private var id: UUID
    @State private var title: String
    @State private var date: Date
    @State private var emoji: String
    @State private var repeatsYearly: Bool
    @State private var isPinned: Bool
    @State private var tint: AccentTint

    private let emojiChoices = ["🤍", "🎂", "🌿", "🌊", "💍", "✈️", "🎓", "🏡", "🐾", "⭐️"]

    init(item: Anniversary?, onSave: @escaping (Anniversary) -> Void, onDelete: (() -> Void)? = nil) {
        self.isEditing = item != nil
        self.onSave = onSave
        self.onDelete = onDelete
        _id = State(initialValue: item?.id ?? UUID())
        _title = State(initialValue: item?.title ?? "")
        _date = State(initialValue: item?.date ?? .now)
        _emoji = State(initialValue: item?.emoji ?? "🤍")
        _repeatsYearly = State(initialValue: item?.repeatsYearly ?? true)
        _isPinned = State(initialValue: item?.isPinned ?? false)
        _tint = State(initialValue: item?.tint ?? .terracotta)
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("标题，比如：我们在一起", text: $title)
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                }

                Section("图标") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(emojiChoices, id: \.self) { symbol in
                                Button {
                                    emoji = symbol
                                } label: {
                                    Text(symbol)
                                        .font(.title2)
                                        .frame(width: 44, height: 44)
                                        .background(
                                            emoji == symbol ? tint.color.opacity(0.2) : Color(.tertiarySystemFill),
                                            in: Circle()
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(symbol)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("主题色") {
                    HStack(spacing: 14) {
                        ForEach(AccentTint.allCases) { option in
                            Button {
                                tint = option
                            } label: {
                                Circle()
                                    .fill(option.color)
                                    .frame(width: 30, height: 30)
                                    .overlay {
                                        if tint == option {
                                            Image(systemName: "checkmark")
                                                .font(.caption.bold())
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.label)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("选项") {
                    Toggle("每年重复", isOn: $repeatsYearly)
                    Toggle("置顶到大卡片", isOn: $isPinned)
                }

                if isEditing, let onDelete {
                    Section {
                        Button("删除纪念日", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isEditing ? "编辑纪念日" : "新纪念日")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(Anniversary(
                            id: id,
                            title: trimmedTitle,
                            date: date,
                            emoji: emoji,
                            repeatsYearly: repeatsYearly,
                            isPinned: isPinned,
                            tint: tint
                        ))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(trimmedTitle.isEmpty)
                }
            }
        }
    }
}

#Preview {
    HomeView()
}