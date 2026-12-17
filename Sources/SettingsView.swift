import SwiftUI
import AppKit

// MARK: - Root wrapper (applies the chosen light/dark appearance)

struct SettingsRootView: View {
    @ObservedObject var model: PomodoroModel
    let onStart: (PomodoroConfig) -> Void
    let onClose: () -> Void

    @Environment(\.colorScheme) private var systemScheme
    @AppStorage("appearance.mode") private var appearanceRaw = AppearanceMode.system.rawValue

    var body: some View {
        let mode = AppearanceMode(rawValue: appearanceRaw) ?? .system
        let resolvedScheme = mode.colorScheme ?? systemScheme
        SettingsView(model: model, onStart: onStart, onClose: onClose)
            .environment(\.colorScheme, resolvedScheme)
    }
}

// MARK: - Custom value target

private enum CustomTarget: String, Identifiable {
    case study
    case rest
    case periods

    var id: String { rawValue }

    var title: String {
        switch self {
        case .study: return "自定义学习时长"
        case .rest: return "自定义休息时长"
        case .periods: return "自定义总时段数"
        }
    }

    var placeholder: String {
        switch self {
        case .study: return "输入分钟数，例如 25"
        case .rest: return "输入分钟数，例如 8"
        case .periods: return "输入时段数，例如 3"
        }
    }

    var hint: String {
        switch self {
        case .study: return "请输入 1–180 之间的整数，确定后会加入学习选项。"
        case .rest: return "请输入 1–180 之间的整数，确定后会加入休息选项。"
        case .periods: return "请输入 1–20 之间的整数，确定后会加入时段选项。"
        }
    }

    var range: ClosedRange<Int> {
        switch self {
        case .study: return 1...180
        case .rest: return 1...180
        case .periods: return 1...20
        }
    }
}

// MARK: - Settings screen

struct SettingsView: View {
    @ObservedObject var model: PomodoroModel
    let onStart: (PomodoroConfig) -> Void
    let onClose: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearance.mode") private var appearanceRaw = AppearanceMode.system.rawValue

    @State private var studyMinutes: Int
    @State private var breakMinutes: Int
    @State private var periods: Int

    @State private var studyOptions: [Int] = PomodoroConfig.studyOptions
    @State private var breakOptions: [Int] = PomodoroConfig.breakOptions
    @State private var periodOptions: [Int] = PomodoroConfig.periodOptions

    @State private var customTarget: CustomTarget?
    @State private var customText: String = ""
    @State private var customError: String = ""
    @State private var isHoveringClose = false
    @State private var isHoveringStart = false
    @FocusState private var customFocused: Bool

    init(model: PomodoroModel,
         onStart: @escaping (PomodoroConfig) -> Void,
         onClose: @escaping () -> Void) {
        self.model = model
        self.onStart = onStart
        self.onClose = onClose
        let saved = model.config
        _studyMinutes = State(initialValue: saved.studyMinutes)
        _breakMinutes = State(initialValue: saved.breakMinutes)
        _periods = State(initialValue: saved.periods)
    }

    private var draftConfig: PomodoroConfig {
        PomodoroConfig(studyMinutes: studyMinutes, breakMinutes: breakMinutes, periods: periods)
    }

    var body: some View {
        let palette = Palette(scheme: colorScheme)
        ZStack {
            mainContent(palette)

            if let target = customTarget {
                customOverlay(target: target, palette: palette)
            }
        }
        .frame(width: 476, height: 500)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(palette.windowBG)
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(palette.panelStroke, lineWidth: 1)
        )
        .overlay(alignment: .top) {
            if customTarget == nil {
                // The centre of the header is safe for dragging; the buttons
                // on either side stay clickable.
                WindowDragView()
                    .frame(width: 200, height: 42)
                    .padding(.top, 6)
            }
        }
        .onAppear { syncFromModel() }
        .onExitCommand {
            if customTarget != nil {
                dismissCustom()
            } else {
                onClose()
            }
        }
    }

    // MARK: Main layout

    private func mainContent(_ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(p)

            Spacer().frame(height: 22)

            optionSection(
                title: "学习（分钟）",
                options: studyOptions,
                selection: $studyMinutes,
                palette: p,
                customTarget: .study
            )

            Spacer().frame(height: 20)

            optionSection(
                title: "休息（分钟）",
                options: breakOptions,
                selection: $breakMinutes,
                palette: p,
                customTarget: .rest
            )

            Spacer().frame(height: 20)

            optionSection(
                title: "总时段数",
                options: periodOptions,
                selection: $periods,
                palette: p,
                customTarget: .periods
            )

            Spacer(minLength: 12)
            footer(p)
        }
        .padding(.top, 24)
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
        .frame(width: 476, height: 500, alignment: .topLeading)
    }

    private func header(_ p: Palette) -> some View {
        ZStack {
            Text("学习时段")
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(p.textPrimary)

            HStack {
                AppearanceMenu(palette: p, selection: $appearanceRaw)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(p.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(
                            Circle().fill(isHoveringClose ? p.chipBG : Color.clear)
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .onHover { isHoveringClose = $0 }
                .help("关闭设置")
                .accessibilityLabel("关闭设置")
                .accessibilityIdentifier("closeSettingsButton")
            }
        }
        .frame(height: 30)
    }

    private func optionSection(title: String,
                               options: [Int],
                               selection: Binding<Int>,
                               palette: Palette,
                               customTarget target: CustomTarget?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(palette.textPrimary)

            HStack(spacing: 8) {
                if let target {
                    OptionChip(
                        label: "+",
                        accessibilityLabel: "自定义\(title)",
                        isSelected: false,
                        palette: palette,
                        accent: palette.brand
                    ) {
                        beginCustom(target)
                    }
                }

                ForEach(options, id: \.self) { value in
                    OptionChip(
                        label: "\(value)",
                        isSelected: selection.wrappedValue == value,
                        palette: palette,
                        accent: palette.brand
                    ) {
                        selection.wrappedValue = value
                    }
                }
            }
        }
    }

    private func footer(_ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(draftConfig.summaryText)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(p.textSecondary)

            if model.isActive {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 10, weight: .semibold))
                    Text("重新开启将重置当前进行中的时段")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .foregroundStyle(p.rest)
                .padding(.top, 5)
            }

            Spacer().frame(height: 11)

            Button(action: startTapped) {
                Text("开启时段")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(p.buttonText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [p.brand, p.brandDeep],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .opacity(isHoveringStart ? 0.91 : 1.0)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { isHoveringStart = $0 }
            .accessibilityIdentifier("startSessionButton")
        }
    }

    // MARK: Custom-value overlay

    private func customOverlay(target: CustomTarget, palette p: Palette) -> some View {
        ZStack {
            Rectangle()
                .fill(p.dim)
                .contentShape(Rectangle())
                .onTapGesture { dismissCustom() }

            VStack(alignment: .leading, spacing: 12) {
                Text(target.title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(p.textPrimary)

                Text(target.hint)
                    .font(.system(size: 12))
                    .foregroundStyle(p.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                TextField(target.placeholder, text: $customText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(p.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(p.fieldBG)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                customError.isEmpty
                                    ? (customFocused ? p.brand : p.fieldStroke)
                                    : p.error,
                                lineWidth: customFocused ? 1.5 : 1
                            )
                    )
                    .focused($customFocused)
                    .onSubmit { submitCustom() }
                    .onChange(of: customText) { _, newValue in
                        let digits = newValue.filter { $0.isNumber }
                        if digits != newValue {
                            customText = String(digits.prefix(4))
                        }
                        customError = ""
                    }
                    .accessibilityIdentifier("customValueField")

                if !customError.isEmpty {
                    Text(customError)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.error)
                }

                HStack(spacing: 8) {
                    Spacer()
                    Button("取消") { dismissCustom() }
                        .buttonStyle(.plain)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.textSecondary)
                        .padding(.horizontal, 15)
                        .frame(height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(p.chipBG)
                        )

                    Button("确定") { submitCustom() }
                        .buttonStyle(.plain)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.buttonText)
                        .padding(.horizontal, 17)
                        .frame(height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(p.brand)
                        )
                        .accessibilityIdentifier("customConfirmButton")
                }
                .padding(.top, 2)
            }
            .padding(22)
            .frame(width: 322)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(p.panelBG)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(p.panelStroke, lineWidth: 1)
            )
            .shadow(color: p.shadow, radius: 22, x: 0, y: 12)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    customFocused = true
                }
            }
        }
        .frame(width: 476, height: 500)
        .zIndex(10)
    }

    // MARK: Actions

    private func syncFromModel() {
        let saved = model.config
        studyMinutes = saved.studyMinutes
        breakMinutes = saved.breakMinutes
        periods = saved.periods

        studyOptions = PomodoroConfig.studyOptions
        if !studyOptions.contains(saved.studyMinutes) {
            studyOptions.append(saved.studyMinutes)
        }
        breakOptions = PomodoroConfig.breakOptions
        if !breakOptions.contains(saved.breakMinutes) {
            breakOptions.append(saved.breakMinutes)
        }
        periodOptions = PomodoroConfig.periodOptions
        if !periodOptions.contains(saved.periods) {
            periodOptions.append(saved.periods)
        }
    }

    private func beginCustom(_ target: CustomTarget) {
        customText = ""
        customError = ""
        withAnimation(.easeOut(duration: 0.12)) {
            customTarget = target
        }
    }

    private func dismissCustom() {
        customFocused = false
        withAnimation(.easeIn(duration: 0.10)) {
            customTarget = nil
        }
        customError = ""
    }

    private func submitCustom() {
        guard let target = customTarget else { return }
        guard let value = Int(customText), target.range.contains(value) else {
            customError = target == .periods
                ? "请输入 1–20 之间的整数"
                : "请输入 1–180 之间的整数"
            return
        }

        switch target {
        case .study:
            studyMinutes = value
            studyOptions = PomodoroConfig.studyOptions
            if !studyOptions.contains(value) {
                studyOptions.append(value)
            }
        case .rest:
            breakMinutes = value
            breakOptions = PomodoroConfig.breakOptions
            if !breakOptions.contains(value) {
                breakOptions.append(value)
            }
        case .periods:
            periods = value
            periodOptions = PomodoroConfig.periodOptions
            if !periodOptions.contains(value) {
                periodOptions.append(value)
            }
        }
        dismissCustom()
    }

    private func startTapped() {
        onStart(draftConfig)
    }
}

// MARK: - Option chip

private struct OptionChip: View {
    let label: String
    var accessibilityLabel: String? = nil
    let isSelected: Bool
    let palette: Palette
    let accent: Color
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(isSelected ? accent : palette.chipText)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    Capsule()
                        .fill(isSelected ? palette.brandSoft : palette.chipBG)
                        .overlay(
                            Capsule()
                                .fill(palette.textPrimary.opacity(hovering && !isSelected ? 0.05 : 0))
                        )
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? accent.opacity(0.32) : Color.clear, lineWidth: 1)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(accessibilityLabel ?? label)
    }
}

// MARK: - Appearance menu

private struct AppearanceMenu: View {
    let palette: Palette
    @Binding var selection: String
    @State private var hovering = false

    var body: some View {
        let current = AppearanceMode(rawValue: selection) ?? .system
        Menu {
            ForEach(AppearanceMode.allCases) { mode in
                Button {
                    selection = mode.rawValue
                } label: {
                    if mode == current {
                        Label(mode.label, systemImage: "checkmark")
                    } else {
                        Label(mode.label, systemImage: mode.iconName)
                    }
                }
            }
        } label: {
            Image(systemName: current.iconName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
                .frame(width: 30, height: 30)
                .background(Circle().fill(hovering ? palette.chipBG : Color.clear))
                .contentShape(Circle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering = $0 }
        .help("外观：\(current.label)（点击切换）")
        .accessibilityLabel("外观：\(current.label)")
        .accessibilityIdentifier("appearanceMenu")
    }
}
