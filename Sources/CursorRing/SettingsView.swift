import SwiftUI
import CursorRingCore

struct SettingsView: View {
    @ObservedObject var model: ApplicationModel
    private let forest = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.58, green: 0.78, blue: 0.66, alpha: 1)
            : NSColor(red: 0.18, green: 0.35, blue: 0.28, alpha: 1)
    })
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: 34)).foregroundStyle(forest)
                    .frame(width: 58, height: 58)
                    .background(forest.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Your apps. Within reach.").font(.system(size: 23, weight: .semibold, design: .rounded))
                    Text("Make a small circle with your pointer to open the ring.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("APPS IN YOUR RING").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(model.preferences.favorites.count) of 12").font(.caption).foregroundStyle(.secondary)
                }
                List {
                    ForEach(Array(model.preferences.favorites.enumerated()), id: \.element.id) { index, app in
                        HStack(spacing: 12) {
                            Image(nsImage: model.icon(for: app)).resizable().scaledToFit().frame(width: 34, height: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name).font(.body.weight(.medium))
                                if model.url(for: app) == nil {
                                    Text("App not found — add it again").font(.caption).foregroundStyle(.orange)
                                } else if model.runningIDs.contains(app.bundleID) {
                                    Text("Running").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button { model.move(app, to: index - 1) } label: { Image(systemName: "chevron.up") }
                                .help("Move \(app.name) earlier").accessibilityLabel("Move \(app.name) earlier")
                                .disabled(index == 0)
                            Button { model.move(app, to: index + 1) } label: { Image(systemName: "chevron.down") }
                                .help("Move \(app.name) later").accessibilityLabel("Move \(app.name) later")
                                .disabled(index == model.preferences.favorites.count - 1)
                            Button { model.remove(app) } label: { Image(systemName: "minus.circle") }
                                .help("Remove \(app.name) from the ring").accessibilityLabel("Remove \(app.name)")
                        }
                        .buttonStyle(.borderless).padding(.vertical, 3)
                        .accessibilityElement(children: .contain)
                    }
                    .onMove(perform: model.move)
                    if model.preferences.favorites.isEmpty {
                        Text("Add an app to get started.").foregroundStyle(.secondary).padding(.vertical, 20)
                    }
                }
                .listStyle(.inset).frame(height: 258).clipShape(RoundedRectangle(cornerRadius: 10))
                HStack {
                    Button(action: model.chooseApps) { Label("Add Apps…", systemImage: "plus") }
                        .disabled(model.preferences.favorites.count >= 12)
                    Text("Drag to reorder, or use the arrows.").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Preview Ring") { model.preview?() }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 13) {
                Toggle("Open with a circular mouse movement", isOn: $model.preferences.gestureEnabled)
                HStack {
                    Text("Gesture sensitivity").frame(width: 145, alignment: .leading)
                    Text("Deliberate").font(.caption).foregroundStyle(.secondary)
                    Slider(value: $model.preferences.sensitivity, in: 0...1).accessibilityLabel("Gesture sensitivity")
                    Text("Easy").font(.caption).foregroundStyle(.secondary)
                }
                Picker("Keyboard shortcut", selection: $model.preferences.shortcut) {
                    Text("Control + Option + Space").tag(0)
                    Text("Control + Option + R").tag(1)
                    Text("Command + Shift + Space").tag(2)
                }.pickerStyle(.menu)
                if model.preferences.shortcut == 0 {
                    Text("Control + Option + Space is also used for macOS input sources. Choose another shortcut if the ring doesn’t open.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if !model.monitoringAvailable {
                    Text("Pointer monitoring couldn’t start. Use the shortcut or menu-bar icon, then relaunch CursorRing to retry.")
                        .font(.caption).foregroundStyle(.orange)
                }
                if !model.shortcutAvailable {
                    Text("The shortcut couldn’t be registered. Choose another above. macOS and other apps may also use the same keys.")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            Text("Click an icon to switch. Escape closes the ring. Your choices save automatically.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(26).frame(width: 600).tint(forest)
        .alert("CursorRing", isPresented: Binding(get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") { model.errorMessage = nil }
        } message: { Text(model.errorMessage ?? "") }
    }
}
