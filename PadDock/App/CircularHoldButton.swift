import SwiftUI

/// The recognizer owns the deadline. The timeline only draws progress.
struct CircularHoldButton: View {
    enum Style {
        case start, stop, warning
        var tint: Color {
            switch self {
            case .start: return .green
            case .stop: return .red
            case .warning: return .orange
            }
        }
    }

    let title: String
    let icon: String
    let style: Style
    var holdDuration: TimeInterval = 5
    var showsCountdown = true
    var isEnabled = true
    var isExecuting = false
    var accessibilityLabel: String?
    var haptics = true
    var trailingDial = false
    let confirmationAction: @MainActor () async -> Void

    @Environment(\.isEnabled) private var parentEnabled
    @Environment(\.scenePhase) private var phase
    @State private var started: TimeInterval?
    @State private var executing = false
    @State private var completed = false
    @State private var dialog = false

    private var working: Bool { executing || isExecuting }
    private var available: Bool {
        parentEnabled && isEnabled && !working && !completed && phase == .active
            && holdDuration.isFinite && holdDuration > 0
    }
    private var label: String { accessibilityLabel ?? title }
    private var caption: String {
        if working { return "In progress…" }
        if completed { return "Confirmed" }
        if !available { return "Unavailable" }
        return started == nil ? "Hold for \(holdDuration.formatted())s" : "Release to cancel"
    }

    var body: some View {
        HStack(spacing: 10) {
            if trailingDial { alternative } else { holdTarget }
            VStack(alignment: trailingDial ? .trailing : .leading, spacing: 2) {
                Text(title).font(.headline)
                ZStack(alignment: trailingDial ? .trailing : .leading) {
                    // Keep ViewThatFits from switching layouts during a hold.
                    if trailingDial { Text("Release to cancel").hidden() }
                    Text(caption)
                }.font(.caption).foregroundStyle(.secondary)
            }.multilineTextAlignment(trailingDial ? .trailing : .leading)
                .fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)

            if trailingDial { holdTarget } else { alternative }
        }
        .modifier(ConfirmationFeedback(trigger: executing && haptics))
        .onChange(of: available) { enabled in
            if !enabled { started = nil; dialog = false }
        }
        .onDisappear { started = nil; dialog = false }
    }

    private var holdTarget: some View {
        TimelineView(.animation(paused: started == nil)) { _ in
            let elapsed = started.map { ProcessInfo.processInfo.systemUptime - $0 } ?? 0
            let fraction = completed ? 1 : min(1, max(0, elapsed / holdDuration))
            dial(fraction: fraction, remaining: max(0, holdDuration - elapsed))
        }
        .frame(width: 68, height: 68)
        .contentShape(Circle())
        .onLongPressGesture(minimumDuration: available ? holdDuration : 5, maximumDistance: 22) {
            confirm()
        } onPressingChanged: { down in
            started = down && available ? ProcessInfo.processInfo.systemUptime : nil
        }
        .allowsHitTesting(available)
        .id(available)
        .accessibilityHidden(true)
    }

    private var alternative: some View {
        // A native focus target keeps keyboard, Switch Control and VoiceOver
        // activation independent of the touch recognizer.
        Button { dialog = true } label: {
            Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
        }
        .buttonStyle(.borderless)
        .disabled(!available || started != nil)
        .accessibilityLabel(label)
        .accessibilityValue(caption)
        .accessibilityHint("Opens confirmation without holding.")
        .confirmationDialog(label + "?", isPresented: $dialog, titleVisibility: .visible) {
            Button(title, role: style == .start ? nil : .destructive) { confirm() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func dial(fraction: Double, remaining: Double) -> some View {
        let tint = available || working || completed ? style.tint : .secondary
        return ZStack {
            Circle().fill(tint.opacity(started == nil ? 0.12 : 0.22))
            Circle().strokeBorder(tint.opacity(0.35), lineWidth: 4)
            Circle().inset(by: 2).trim(from: 0, to: fraction)
                .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if working {
                ProgressView().tint(.primary)
            } else if completed {
                Image(systemName: "checkmark")
            } else if started != nil && showsCountdown {
                Text(remaining.rounded(.up).formatted() + "s").monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.5).padding(8)
            } else {
                Image(systemName: icon)
            }
        }.font(.title3.bold()).foregroundStyle(available || working || completed ? Color.primary : .secondary)
    }

    @MainActor private func confirm() {
        guard available else { return }
        started = nil
        executing = true
        Task { @MainActor in
            await confirmationAction()
            executing = false
            completed = true
            try? await Task.sleep(for: .milliseconds(700))
            completed = false
        }
    }
}

private struct ConfirmationFeedback: ViewModifier {
    let trigger: Bool
    func body(content: Content) -> some View {
        if #available(iOS 17, *) {
            content.sensoryFeedback(.success, trigger: trigger) { _, confirmed in confirmed }
        } else {
            content
        }
    }
}

#if DEBUG
struct CircularHoldButtonPreviews: PreviewProvider {
    static var previews: some View {
        VStack(alignment: .leading, spacing: 16) {
            CircularHoldButton(title: "Start server", icon: "play.fill", style: .start, trailingDial: true) {}
            CircularHoldButton(title: "Stop server", icon: "stop.fill", style: .stop) {}
            CircularHoldButton(title: "Restart server", icon: "arrow.clockwise", style: .warning) {}
            CircularHoldButton(title: "Remove worker", icon: "minus", style: .stop, isEnabled: false) {}
            CircularHoldButton(title: "Starting", icon: "play.fill", style: .start, isExecuting: true) {}
        }.padding()
    }
}
#endif
