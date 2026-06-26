import AppKit
import SwiftUI

/// Observable backing for the countdown HUD.
final class HUDModel: ObservableObject {
    @Published var remaining: Double = 0
    @Published var total: Double = 1
    @Published var reason: String = ""
}

/// A floating, non-activating panel shown during the pre-lock grace period so
/// the owner can cancel an imminent lock.
final class HUDController {
    var onCancel: (() -> Void)?
    private let model = HUDModel()
    private var panel: NSPanel?
    private var visible = false

    func present(remaining: Double, total: Double, reason: String) {
        model.remaining = remaining
        model.total = total
        model.reason = reason
        if panel == nil { makePanel() }
        guard !visible else { return }
        position()
        panel?.orderFrontRegardless()
        visible = true
    }

    func hide() {
        guard visible else { return }
        panel?.orderOut(nil)
        visible = false
    }

    private func makePanel() {
        let hosting = NSHostingView(rootView: CountdownHUD(model: model) { [weak self] in self?.onCancel?() })
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 96),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = .statusBar
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.contentView = hosting
        panel = p
    }

    private func position() {
        guard let p = panel, let screen = NSScreen.main else { return }
        let r = screen.visibleFrame
        let s = p.frame.size
        p.setFrameOrigin(NSPoint(x: r.midX - s.width / 2, y: r.maxY - s.height - 24))
    }
}

struct CountdownHUD: View {
    @ObservedObject var model: HUDModel
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: Tokens.m) {
            ZStack {
                Circle().stroke(.secondary.opacity(0.25), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: max(0.001, model.remaining / max(model.total, 0.001)))
                    .stroke(.orange, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(ceil(model.remaining)))").font(.headline.monospacedDigit())
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text("Locking screen…").font(.body.weight(.semibold))
                Text(model.reason).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: Tokens.s)
            Button("Cancel", action: cancel).buttonStyle(.glassProminent)
        }
        .padding(Tokens.m)
        .frame(width: 300)
        .glassEffect(.regular, in: .rect(cornerRadius: Tokens.rPanel))
    }
}
