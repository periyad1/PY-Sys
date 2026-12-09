//
//  PYSurfLink.swift
//  PY-Sys
//
//  Jembatan PY-Sys ↔ PY-Surf (1.7.7).
//  PY-Surf berjalan di sandbox Apple sehingga tidak bisa membaca RAM proses tabnya
//  sendiri. PY-Sys (tanpa sandbox) mengirimkan angka itu ke PY-Surf lewat notifikasi
//  sistem, dan PY-Surf membalas dengan jumlah tabnya (untuk pemantau Browser).
//  Data dikirim sebagai teks di "object" notifikasi (aplikasi sandbox tidak bisa
//  memakai userInfo). Isinya hanya pid, peran proses, dan angka RAM/CPU.
//

import AppKit
import Foundation

final class PYSurfLink {
    static let shared = PYSurfLink()

    static let pySurfID = "id.pysurf.app"
    /// PY-Sys → PY-Surf: "v1;cpu=12.3;tab:123=456;gpu:124=789;util:125=1;main:100=2".
    static let memoryName = Notification.Name("id.pysys.app.pysurfMemory")
    /// PY-Surf → PY-Sys: minta angka terbaru; object "tabs=7" (jumlah tab PY-Surf).
    static let requestName = Notification.Name("id.pysurf.app.requestMemory")

    private var observer: NSObjectProtocol?

    func start() {
        guard observer == nil else { return }
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Self.requestName, object: nil, queue: .main
        ) { note in
            if let text = note.object as? String,
               let value = text.split(separator: ";").first(where: { $0.hasPrefix("tabs=") }),
               let tabs = Int(value.dropFirst(5)) {
                BrowserMonitor.shared.setTabCount(tabs, for: Self.pySurfID)
            }
            AetherCore.shared.publishPYSurfNow()
        }
    }

    /// Kirim RAM semua proses PY-Surf (aplikasi, tab, GPU, jaringan). Tidak ada apa-apa bila PY-Surf tidak berjalan.
    func publish(groups: [AppGroup], samples: [pid_t: ProcSample]) {
        guard let group = groups.first(where: { $0.bundleID == Self.pySurfID }) else { return }
        var parts = ["v1", String(format: "cpu=%.1f", group.cpu)]
        for pid in group.pids {
            guard let s = samples[pid] else { continue }
            let role: String
            if pid == group.mainPID { role = "main" }
            else if s.name.contains("WebContent") { role = "tab" }
            else if s.name.contains("GPU") { role = "gpu" }
            else { role = "util" }
            parts.append("\(role):\(pid)=\(s.footprint)")
        }
        DistributedNotificationCenter.default().postNotificationName(
            Self.memoryName, object: parts.joined(separator: ";"), userInfo: nil, deliverImmediately: true)
    }
}
