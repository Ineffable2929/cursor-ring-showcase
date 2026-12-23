import AppKit
import SwiftUI
import CursorRingCore

private final class RingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var onDismiss: (() -> Void)?
    override func cancelOperation(_ sender: Any?) { onDismiss?() }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onDismiss?() } else { super.keyDown(with: event) }
    }
}

@MainActor
final class RingController {
    private var panel: RingPanel?
    private var outsideMonitor: Any?
    private var localOutsideMonitor: Any?
    private let model: ApplicationModel
    var isVisible: Bool { panel?.isVisible == true }
    init(model: ApplicationModel) { self.model = model }
    func toggle() { isVisible ? dismiss() : show() }
    func show() {
        dismiss()
        model.refreshRunning()
        model.hoveredAppID = nil
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main
        guard let screen else { return }
        let size: CGFloat = model.preferences.favorites.count > 8 ? 440 : 368
        let origin = RingGeometry.origin(pointer: pointer, size: size, visibleFrame: screen.visibleFrame)
        let panel = RingPanel(contentRect: CGRect(origin: origin, size: CGSize(width: size, height: size)),
                              styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false
        panel.onDismiss = { [weak self] in self?.dismiss() }
        panel.contentView = NSHostingView(rootView: RingView(model: model, size: size,
            select: { [weak self] app in self?.dismiss(); self?.model.launch(app) },
            dismiss: { [weak self] in self?.dismiss() },
            settings: { [weak self] in self?.dismiss(); self?.model.openSettings?() }))
        self.panel = panel
        panel.makeKeyAndOrderFront(nil)
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) {
            [weak self] _ in Task { @MainActor in self?.dismiss() }
        }
        localOutsideMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) {
            [weak self] event in
            MainActor.assumeIsolated {
                if event.window !== self?.panel { self?.dismiss() }
            }
            return event
        }
    }
    func dismiss() {
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor); self.outsideMonitor = nil }
        if let localOutsideMonitor { NSEvent.removeMonitor(localOutsideMonitor); self.localOutsideMonitor = nil }
        panel?.orderOut(nil); panel = nil
    }
}

private struct RingView: View {
    @ObservedObject var model: ApplicationModel
    let size: CGFloat
    let select: (FavoriteApp) -> Void
    let dismiss: () -> Void
    let settings: () -> Void
    var body: some View {
        ZStack {
            Color.clear.contentShape(Rectangle()).onTapGesture(perform: dismiss)
            Circle().stroke(.ultraThinMaterial, lineWidth: 108)
                .frame(width: size - 132, height: size - 132)
                .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
                .overlay {
                    Circle().stroke(.white.opacity(0.25), lineWidth: 1).frame(width: size - 24, height: size - 24)
                }.allowsHitTesting(false)
            VStack(spacing: 5) {
                Button(action: dismiss) {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .medium)).frame(width: 28, height: 28)
                }.buttonStyle(.plain).help("Close ring (Escape)").accessibilityLabel("Close ring")
                Button("Edit apps", action: settings).font(.caption).buttonStyle(.plain).foregroundStyle(.secondary)
            }
            .padding(12).background(.regularMaterial, in: Circle())
            if model.preferences.favorites.isEmpty {
                Button("Add Apps…", action: settings).buttonStyle(.borderedProminent).offset(y: -118)
            }
            ForEach(Array(model.preferences.favorites.enumerated()), id: \.element.id) { index, app in
                let point = RingGeometry.iconCenter(index: index, count: model.preferences.favorites.count,
                    radius: (size - 132) / 2, center: CGPoint(x: size / 2, y: size / 2))
                Button { select(app) } label: {
                    VStack(spacing: 2) {
                        Image(nsImage: model.icon(for: app)).resizable().scaledToFit().frame(width: 46, height: 46)
                            .scaleEffect(model.hoveredAppID == app.id ? 1.12 : 1)
                        Text(app.name).font(.system(size: 11, weight: .medium)).lineLimit(1).frame(width: 82)
                        Circle().fill(model.runningIDs.contains(app.bundleID) ? Color.primary.opacity(0.65) : .clear)
                            .frame(width: 4, height: 4)
                    }
                    .padding(.vertical, 5).frame(width: 86, height: 80)
                    .background(model.hoveredAppID == app.id ? Color.primary.opacity(0.1) : .clear,
                        in: RoundedRectangle(cornerRadius: 14)).contentShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain).accessibilityLabel("Open \(app.name)").help("Open \(app.name)")
                .onHover { inside in withAnimation(.easeOut(duration: 0.12)) { model.hoveredAppID = inside ? app.id : nil } }
                .position(point)
            }
        }.frame(width: size, height: size).onExitCommand(perform: dismiss)
    }
}
