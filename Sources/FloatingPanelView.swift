import SwiftUI
import AppKit

// MARK: - Panel metrics

enum PanelMetrics {
    static let contentWidth: CGFloat = 304
    static let outerPadding: CGFloat = 12
    static let collapsedContentHeight: CGFloat = 112
    static let expandedContentHeight: CGFloat = 148
    static let minScale: CGFloat = 0.75
    static let maxScale: CGFloat = 1.5

    static var windowWidth: CGFloat {
        contentWidth + outerPadding * 2
    }

    static func clampedScale(_ scale: CGFloat) -> CGFloat {
        min(max(scale, minScale), maxScale)
    }

    static func windowSize(expanded: Bool, scale: CGFloat = 1) -> CGSize {
        let contentHeight = expanded ? expandedContentHeight : collapsedContentHeight
        let safeScale = clampedScale(scale)
        return CGSize(
            width: windowWidth * safeScale,
            height: (contentHeight + outerPadding * 2) * safeScale
        )
    }
}

// MARK: - Root wrapper (applies the chosen light/dark appearance)

struct FloatingRootView: View {
    @ObservedObject var model: PomodoroModel
    @ObservedObject var coordinator: AppCoordinator
    @Environment(\.colorScheme) private var systemScheme
    @AppStorage("appearance.mode") private var appearanceRaw = AppearanceMode.system.rawValue

    var body: some View {
        let mode = AppearanceMode(rawValue: appearanceRaw) ?? .system
        let resolvedScheme = mode.colorScheme ?? systemScheme
        FloatingPanelView(model: model, coordinator: coordinator)
            .environment(\.colorScheme, resolvedScheme)
    }
}

// MARK: - Floating countdown panel

struct FloatingPanelView: View {
    @ObservedObject var model: PomodoroModel
    @ObservedObject var coordinator: AppCoordinator
    @Environment(\.colorScheme) private var colorScheme

    @State private var hoverPause = false
    @State private var hoverChevron = false
    @State private var hoverSettings = false

    private var palette: Palette {
        model.flashOn ? .flash : Palette(scheme: colorScheme)
    }

    private var activePhase: PomodoroPhase {
        model.phase == .rest ? .rest : .study
    }

    private var fractions: [Double] {
        (0..<model.config.periods).map { model.fraction(for: $0) }
    }

    var body: some View {
        let p = palette
        let height = coordinator.isPanelExpanded
            ? PanelMetrics.expandedContentHeight
            : PanelMetrics.collapsedContentHeight

        VStack(spacing: 0) {
            handleArea(p)
            mainRow(p)

            if coordinator.isPanelExpanded {
                expandedDetails(p)
            } else {
                compactEnergyBar(p)
            }
        }
        .frame(width: PanelMetrics.contentWidth, height: height, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 25, style: .continuous)
                .fill(p.panelBG)
                .overlay(
                    RoundedRectangle(cornerRadius: 25, style: .continuous)
                        .strokeBorder(p.panelStroke, lineWidth: 1)
                )
        )
        .overlay(alignment: .bottomTrailing) {
            ResizeGripView(coordinator: coordinator, palette: p)
        }
        .clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
        .shadow(color: p.shadow, radius: 16, x: 0, y: 8)
        .padding(PanelMetrics.outerPadding)
        .frame(width: PanelMetrics.windowWidth,
               height: height + PanelMetrics.outerPadding * 2)
        .scaleEffect(coordinator.panelScale, anchor: .topLeading)
        .frame(
            width: PanelMetrics.windowWidth * coordinator.panelScale,
            height: (height + PanelMetrics.outerPadding * 2) * coordinator.panelScale,
            alignment: .topLeading
        )
        .animation(.easeInOut(duration: 0.11), value: model.flashOn)
        .contextMenu {
            Button("时段设置…") { coordinator.openSettings() }
            Divider()
            Button("退出 Paraiba") { NSApp.terminate(nil) }
        }
    }

    // MARK: Top handle

    private func handleArea(_ p: Palette) -> some View {
        ZStack(alignment: .top) {
            Capsule()
                .fill(p.track)
                .frame(width: 38, height: 5)
                .padding(.top, 10)

            // The handle turns pointer movement into window movement.
            WindowDragView()
                .frame(width: 120, height: 24)
                .padding(.top, 1)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 22)
    }

    // MARK: Main countdown row

    private func mainRow(_ p: Palette) -> some View {
        HStack(alignment: .center, spacing: 12) {
            pauseButton(p)
            timerText(p)
            Spacer(minLength: 0)
            chevronButton(p)
        }
        .padding(.horizontal, 16)
        .frame(height: 54)
    }

    private func pauseButton(_ p: Palette) -> some View {
        let flashing = model.runState == .flashing
        return Button(action: pauseAction) {
            ZStack {
                Circle().fill(p.controlFill)
                Circle().strokeBorder(p.controlStroke, lineWidth: 1.5)
                Image(systemName: pauseIconName)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(p.accent(for: activePhase))
                    .offset(x: model.runState == .paused ? 1.2 : 0)
            }
            .frame(width: 46, height: 46)
            .scaleEffect(hoverPause && !flashing ? 1.035 : 1)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(flashing)
        .opacity(flashing ? 0.66 : 1)
        .onHover { hoverPause = $0 }
        .help(pauseLabel)
        .accessibilityLabel(pauseLabel)
        .accessibilityIdentifier("pauseResumeButton")
    }

    private var pauseIconName: String {
        switch model.runState {
        case .completed: return "arrow.counterclockwise"
        case .paused: return "play.fill"
        default: return "pause.fill"
        }
    }

    private var pauseLabel: String {
        switch model.runState {
        case .running: return "暂停"
        case .paused: return "继续"
        case .flashing: return "正在切换时段"
        case .completed: return "再开一轮"
        case .idle: return "开始"
        }
    }

    private func pauseAction() {
        switch model.runState {
        case .running, .paused:
            model.togglePause()
        case .completed:
            model.restartSameConfig()
        default:
            break
        }
    }

    private func timerText(_ p: Palette) -> some View {
        let completed = model.runState == .completed
        return Text(completed ? "完成" : model.timeString)
            .font(.system(size: completed ? 38 : 46,
                          weight: .heavy,
                          design: .rounded))
            .monospacedDigit()
            .foregroundStyle(p.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .layoutPriority(1)
            .accessibilityLabel(completed ? "全部完成" : "剩余 \(model.timeString)")
            .accessibilityIdentifier("countdownText")
    }

    private func chevronButton(_ p: Palette) -> some View {
        Button {
            coordinator.togglePanelExpanded()
        } label: {
            Image(systemName: coordinator.isPanelExpanded ? "chevron.up" : "chevron.down")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(p.textSecondary)
                .frame(width: 30, height: 30)
                .background(Circle().fill(hoverChevron ? p.chipBG : Color.clear))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hoverChevron = $0 }
        .help(coordinator.isPanelExpanded ? "收起进度详情" : "展开进度详情")
        .accessibilityLabel(coordinator.isPanelExpanded ? "收起详情" : "展开详情")
        .accessibilityIdentifier("expandCollapseButton")
    }

    // MARK: Expanded details

    private func expandedDetails(_ p: Palette) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(p.divider)
                .frame(height: 1)
                .padding(.top, 2)
                .padding(.horizontal, 2)

            statusRow(p)
                .padding(.top, 9)
                .frame(height: 27)

            EnergyBarView(
                fractions: fractions,
                palette: p,
                accent: p.accent(for: activePhase),
                deep: p.deepAccent(for: activePhase),
                height: 10
            )
            .padding(.top, 3)
            .padding(.horizontal, 16)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 2)
    }

    private func statusRow(_ p: Palette) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusDotColor(p))
                .frame(width: 6, height: 6)

            Text(statusTitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(p.textPrimary)

            Text("·")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(p.textTertiary)

            Text(statusDetail)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(p.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                coordinator.openSettings()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("设置")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundStyle(p.textSecondary)
                .padding(.horizontal, 6)
                .frame(height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(hoverSettings ? p.chipBG : Color.clear)
                )
            }
            .buttonStyle(.plain)
            .onHover { hoverSettings = $0 }
            .help("打开时段设置")
            .accessibilityLabel("时段设置")
            .accessibilityIdentifier("openSettingsButton")
        }
        .padding(.horizontal, 16)
    }

    private var statusTitle: String {
        switch model.runState {
        case .completed:
            return "全部完成"
        case .paused:
            return "已暂停"
        case .flashing:
            return model.phase == .rest ? "休息结束" : "学习结束"
        default:
            return model.phase == .rest ? "休息中" : "学习中"
        }
    }

    private var statusDetail: String {
        switch model.runState {
        case .completed:
            return "已完成 \(model.config.periods) 个学习时段"
        case .flashing:
            if model.phase == .rest {
                return "即将进入学习"
            }
            return model.roundIndex >= model.config.periods - 1
                ? "即将全部完成"
                : "即将进入休息"
        default:
            return "第 \(model.currentSlotNumber) / \(model.config.periods) 段"
        }
    }

    private func statusDotColor(_ p: Palette) -> Color {
        switch model.runState {
        case .paused:
            return p.textTertiary
        case .completed:
            return p.deepAccent(for: .study)
        case .flashing:
            return p.paraibaDeep
        default:
            return p.accent(for: activePhase)
        }
    }

    private func compactEnergyBar(_ p: Palette) -> some View {
        EnergyBarView(
            fractions: fractions,
            palette: p,
            accent: p.accent(for: activePhase),
            deep: p.deepAccent(for: activePhase),
            height: 6
        )
        .padding(.top, 6)
        .padding(.horizontal, 16)
    }
}

// MARK: - Resize grip

private struct ResizeGripView: View {
    @ObservedObject var coordinator: AppCoordinator
    let palette: Palette
    @State private var hovering = false

    var body: some View {
        ZStack {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(palette.textTertiary)

            WindowResizeHandleView(coordinator: coordinator)
        }
        .frame(width: 22, height: 22)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(hovering ? palette.chipBG : Color.clear)
        )
        .padding(.trailing, 5)
        .padding(.bottom, 5)
        .onHover { hovering = $0 }
        .help("拖动调整悬浮窗大小；双击恢复 100%")
        .accessibilityLabel("调整悬浮窗大小")
        .accessibilityIdentifier("resizeGrip")
    }
}

// MARK: - Segmented "energy" progress bar

struct EnergyBarView: View {
    let fractions: [Double]
    let palette: Palette
    let accent: Color
    let deep: Color
    let height: CGFloat

    var body: some View {
        let count = max(fractions.count, 1)
        let gap: CGFloat = count > 12 ? 2 : (count > 6 ? 3 : 4)
        let safeFractions = fractions.isEmpty ? [0] : fractions
        let completedCount = fractions.filter { $0 >= 0.999 }.count

        GeometryReader { geo in
            let segmentWidth = max(
                2,
                (geo.size.width - CGFloat(count - 1) * gap) / CGFloat(count)
            )
            HStack(spacing: gap) {
                ForEach(Array(safeFractions.enumerated()), id: \.offset) { _, value in
                    let clamped = min(1, max(0, value))
                    let isFull = clamped >= 0.999
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.track)
                        Capsule()
                            .fill(isFull ? deep : accent)
                            .frame(width: segmentWidth * clamped)
                    }
                    .frame(width: segmentWidth, height: height)
                    .clipShape(Capsule())
                }
            }
            .frame(width: geo.size.width, alignment: .leading)
        }
        .frame(height: height)
        .animation(.linear(duration: 0.12), value: fractions)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("时段进度：已完成 \(completedCount) / \(safeFractions.count) 段")
        .accessibilityIdentifier("energyProgressBar")
    }
}
