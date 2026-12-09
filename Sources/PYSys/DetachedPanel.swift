import SwiftUI
import AppKit

/// Panel PY-Sys yang "dilepas" dari menu bar menjadi jendela mengambang yang bisa dipindah.
final class DetachedPanel: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = DetachedPanel()
    private static let onTopKey = "detachedOnTop"
    private static let frameKey = "PYSysDetachedPanel"

    @Published private(set) var isOpen = false
    @Published var onTop: Bool = UserDefaults.standard.object(forKey: DetachedPanel.onTopKey) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(onTop, forKey: Self.onTopKey)
            window?.level = onTop ? .floating : .normal
        }
    }
    private var window: NSWindow?

    /// Dipanggil dari panel menu bar: tutup panel itu, lalu tampilkan jendela lepas.
    func detach(from source: NSWindow?) {
        source?.close()
        show()
    }

    func show() {
        if window == nil {
            let core = AetherCore.shared
            let root = RootView(core: core, freezer: core.freezer, settings: core.settings, detached: true)
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 464, height: 640),
                             styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            w.contentViewController = NSHostingController(rootView: root)
            w.title = "PY-Sys"
            w.delegate = self
            if !w.setFrameUsingName(Self.frameKey) { w.center() }
            w.setFrameAutosaveName(Self.frameKey)
            window = w
        }
        window?.level = onTop ? .floating : .normal
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        isOpen = true
    }

    /// Tutup jendela lepas; panel kembali hanya dari ikon menu bar.
    func close() {
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        isOpen = false
    }
}

/// Tombol di kepala panel: "Lepas panel" di menu bar, atau "Selalu di atas" + "Kembalikan" di jendela lepas.
struct DetachControls: View {
    var detached: Bool
    @ObservedObject private var panel = DetachedPanel.shared

    var body: some View {
        HStack(spacing: 2) {
            if detached {
                Button {
                    panel.onTop.toggle()
                } label: {
                    Image(systemName: panel.onTop ? "pin.fill" : "pin")
                        .foregroundStyle(panel.onTop ? Theme.accent : Color.secondary)
                }
                .help(panel.onTop ? tr("Selalu di atas: aktif", "Always on top: on")
                                  : tr("Selalu di atas: mati", "Always on top: off"))
                Button {
                    panel.close()
                } label: {
                    Image(systemName: "menubar.arrow.up.rectangle")
                }
                .help(tr("Kembalikan ke menu bar", "Back to the menu bar"))
            } else {
                Button {
                    panel.detach(from: NSApp.keyWindow)
                } label: {
                    Image(systemName: "macwindow.on.rectangle")
                }
                .help(tr("Lepas panel menjadi jendela yang bisa dipindah", "Detach into a movable window"))
            }
        }
        .buttonStyle(.borderless)
        .noFocusRing()
    }
}
