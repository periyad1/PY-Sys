import SwiftUI
import AppKit
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Model lokal (Ollama): daftar model dan saran ukuran sesuai RAM

struct LocalModel: Identifiable {
    let id: String          // nama model, mis. "llama3.1:8b"
    let size: UInt64        // ukuran file model (byte)
    let loaded: Bool        // sedang dimuat ke memori
}

enum ModelFit { case ok, tight, tooBig }

final class LocalModels: ObservableObject {
    static let shared = LocalModels()
    private static let base = "http://localhost:11434"

    @Published private(set) var models: [LocalModel] = []
    @Published private(set) var reachable = false

    /// Batas aman ukuran model: ±50% RAM, karena macOS dan app lain juga butuh memori.
    static var safeBytes: UInt64 { ProcessInfo.processInfo.physicalMemory / 2 }

    static func fit(_ size: UInt64) -> ModelFit {
        let r = Double(size) / Double(max(ProcessInfo.processInfo.physicalMemory, 1))
        return r <= 0.4 ? .ok : (r <= 0.6 ? .tight : .tooBig)
    }

    /// Perkiraan kelas model (kuantisasi Q4) yang muat untuk RAM Mac ini.
    static var recommendation: String {
        let gb = Double(safeBytes) / 1_073_741_824
        let ram = Int((Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824).rounded())
        let cls: String
        switch gb {
        case ..<2.5: cls = tr("model 1–3B", "1–3B models")
        case ..<5:   cls = tr("model hingga ±7–8B", "models up to ~7–8B")
        case ..<10:  cls = tr("model hingga ±13–14B", "models up to ~13–14B")
        case ..<22:  cls = tr("model hingga ±30–32B", "models up to ~30–32B")
        default:     cls = tr("model hingga ±70B", "models up to ~70B")
        }
        return tr("RAM \(ram) GB → pilih file model ≤ \(String(format: "%.1f", gb)) GB, kira-kira \(cls) (Q4).",
                  "\(ram) GB RAM → pick model files ≤ \(String(format: "%.1f", gb)) GB, roughly \(cls) (Q4).")
    }

    func refresh() async {
        let tags = await Self.getJSON("/api/tags")
        let ps = await Self.getJSON("/api/ps")
        let loadedNames = Set(((ps?["models"] as? [[String: Any]]) ?? []).compactMap { $0["name"] as? String })
        let list: [LocalModel] = ((tags?["models"] as? [[String: Any]]) ?? []).compactMap { m in
            guard let n = m["name"] as? String else { return nil }
            let s = (m["size"] as? NSNumber)?.uint64Value ?? 0
            return LocalModel(id: n, size: s, loaded: loadedNames.contains(n))
        }.sorted { $0.size < $1.size }
        await MainActor.run {
            self.reachable = tags != nil
            self.models = list
        }
    }

    static func getJSON(_ path: String) async -> [String: Any]? {
        guard let url = URL(string: base + path) else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 3
        guard let result = try? await URLSession.shared.data(for: req),
              (result.1 as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let data = result.0
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    /// Minta ringkasan ke model Ollama yang SUDAH dimuat (tidak memuat model baru, supaya tidak menambah beban RAM).
    static func summarize(_ prompt: String) async -> (text: String, model: String)? {
        let ps = await getJSON("/api/ps")
        guard let loaded = ((ps?["models"] as? [[String: Any]]) ?? []).first?["name"] as? String,
              let url = URL(string: base + "/api/generate") else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 45
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "model": loaded, "prompt": prompt, "stream": false,
            "options": ["num_predict": 220, "temperature": 0.2],
        ])
        guard let result = try? await URLSession.shared.data(for: req),
              let j = try? JSONSerialization.jsonObject(with: result.0) as? [String: Any],
              let text = j["response"] as? String, !text.isEmpty else { return nil }
        return (text, loaded)
    }
}

// MARK: - AI di perangkat (Apple Foundation Models, macOS 26+)

enum OnDeviceAI {
    static func summarize(instructions: String, prompt: String) async -> (text: String, source: String)? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {
                do {
                    let session = LanguageModelSession(instructions: instructions)
                    let r = try await session.respond(to: prompt)
                    return (r.content, tr("Apple Intelligence, di perangkat", "Apple Intelligence, on-device"))
                } catch {}
            }
        }
        #endif
        if let o = await LocalModels.summarize(instructions + "\n\n" + prompt) {
            return (o.text, "Ollama · \(o.model)")
        }
        return nil
    }
}

// MARK: - "Kenapa Mac lambat?": diagnosis

enum DiagnoseRoute { static let tab = "diagnose" }

enum DiagAction {
    case freeRAM
    case open(String)               // rawValue AppTab
    case quitApp(pid_t, String)
    case stopAgent(pid_t, String)
    case restart

    var label: String {
        switch self {
        case .freeRAM: return tr("Bebaskan RAM", "Free up RAM")
        case .open(let t):
            switch t {
            case AppTab.tabsleep.rawValue: return tr("Tidurkan tab browser", "Sleep browser tabs")
            case AppTab.agents.rawValue: return tr("Buka Agen AI", "Open AI Agents")
            case AppTab.storage.rawValue: return tr("Bersihkan penyimpanan", "Clean up storage")
            default: return tr("Buka", "Open")
            }
        case .quitApp(_, let n): return tr("Tutup \(n)", "Quit \(n)")
        case .stopAgent(_, let n): return tr("Hentikan \(n)", "Stop \(n)")
        case .restart: return tr("Restart Mac", "Restart Mac")
        }
    }
}

struct Finding: Identifiable {
    let id = UUID()
    let severity: Int        // 0 info, 1 perhatian, 2 penting
    let icon: String
    let title: String
    let detail: String
    var action: DiagAction?
}

final class Diagnosis: ObservableObject {
    static let shared = Diagnosis()
    private static let aiKey = "aiExplain"

    @Published private(set) var findings: [Finding] = []
    @Published private(set) var headline = ""
    @Published private(set) var aiText: String?
    @Published private(set) var aiSource: String?
    @Published private(set) var thinking = false
    @Published private(set) var when: Date?
    @Published var useAI: Bool = UserDefaults.standard.object(forKey: Diagnosis.aiKey) as? Bool ?? true {
        didSet { UserDefaults.standard.set(useAI, forKey: Self.aiKey) }
    }

    func run() {
        let core = AetherCore.shared
        let list = Self.analyze(core: core)
        findings = list
        headline = Self.headline(list)
        when = Date()
        aiText = nil
        aiSource = nil
        // Model Ollama dicek dulu bila Ollama berjalan, lalu temuan diperbarui.
        if AgentMonitor.shared.agents.contains(where: { $0.kind == "Ollama" }) {
            Task {
                await LocalModels.shared.refresh()
                await MainActor.run {
                    let again = Self.analyze(core: AetherCore.shared)
                    self.findings = again
                    self.headline = Self.headline(again)
                }
            }
        }
        guard useAI, list.contains(where: { $0.severity > 0 }) else { return }
        thinking = true
        let facts = Self.facts(core: core, findings: list)
        Task {
            let r = await OnDeviceAI.summarize(instructions: Self.instructions, prompt: facts)
            await MainActor.run {
                self.thinking = false
                if let r {
                    let t = r.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.aiText = t.count > 700 ? String(t.prefix(700)) + "…" : t
                    self.aiSource = r.source
                }
            }
        }
    }

    // MARK: Aturan

    static func analyze(core: AetherCore) -> [Finding] {
        let m = core.mem
        let ram = max(m.total, 1)
        var out: [Finding] = []
        let gb = { (b: UInt64) in Fmt.bytes(b) }

        // Tekanan memori dan swap
        switch m.pressure {
        case .critical:
            out.append(Finding(severity: 2, icon: "flame.fill", title: tr("Memori penuh (tekanan kritis)", "Memory is full (critical pressure)"),
                               detail: tr("RAM terpakai \(gb(m.used)) dari \(gb(m.total)). macOS terpaksa memindahkan data ke SSD sehingga Mac melambat.",
                                          "\(gb(m.used)) of \(gb(m.total)) RAM in use. macOS is forced to move data to the SSD, which slows the Mac."),
                               action: .freeRAM))
        case .warning:
            out.append(Finding(severity: 1, icon: "exclamationmark.triangle.fill", title: tr("Memori mulai penuh", "Memory is getting full"),
                               detail: tr("RAM terpakai \(gb(m.used)) dari \(gb(m.total)); macOS mulai mengompres memori.",
                                          "\(gb(m.used)) of \(gb(m.total)) RAM in use; macOS has started compressing memory."),
                               action: .freeRAM))
        default: break
        }
        if m.swapUsed > 1_073_741_824 && core.swapOutRate > 1 {
            out.append(Finding(severity: 2, icon: "arrow.down.doc.fill", title: tr("Swap aktif ditulis ke SSD", "Swap is actively written to the SSD"),
                               detail: tr("Swap \(gb(m.swapUsed)), menulis \(String(format: "%.1f", core.swapOutRate)) MB/s. Ini penyebab utama Mac tersendat.",
                                          "Swap \(gb(m.swapUsed)), writing \(String(format: "%.1f", core.swapOutRate)) MB/s. This is the main cause of stutter."),
                               action: .freeRAM))
        } else if m.swapUsed > 3 * 1_073_741_824 {
            out.append(Finding(severity: 1, icon: "arrow.down.doc", title: tr("Swap besar", "Large swap"),
                               detail: tr("Swap terpakai \(gb(m.swapUsed)). Data lama tersimpan di SSD dan bisa membuat app lambat saat dibuka lagi.",
                                          "\(gb(m.swapUsed)) of swap in use. Old data sits on the SSD and can make apps slow to come back."),
                               action: .freeRAM))
        }

        // App terberat
        let browsers = Set(BrowserMonitor.known.keys)
        let agents = AgentMonitor.shared.agents
        let agentPIDs = Set(agents.map(\.id))
        for g in core.groups.sorted(by: { $0.footprint > $1.footprint }).prefix(3)
        where g.isApp && g.footprint > max(1_073_741_824, ram / 7) && !g.pids.contains(where: agentPIDs.contains) {
            let share = Int(Double(g.footprint) / Double(ram) * 100)
            if let b = g.bundleID, browsers.contains(b) {
                let tabs = BrowserMonitor.shared.tabCounts[b].map { tr(" dengan \($0) tab", " with \($0) tabs") } ?? ""
                out.append(Finding(severity: share >= 25 ? 2 : 1, icon: "safari", title: tr("\(g.name) memakai \(gb(g.footprint))", "\(g.name) uses \(gb(g.footprint))"),
                                   detail: tr("\(share)% RAM\(tabs). Tab latar yang ditidurkan melepas memorinya tanpa menutup tab.",
                                              "\(share)% of RAM\(tabs). Sleeping background tabs frees their memory without closing them."),
                                   action: .open(AppTab.tabsleep.rawValue)))
            } else {
                out.append(Finding(severity: share >= 25 ? 2 : 1, icon: "app.badge", title: tr("\(g.name) memakai \(gb(g.footprint))", "\(g.name) uses \(gb(g.footprint))"),
                                   detail: tr("\(share)% RAM. Tutup bila sedang tidak dipakai.", "\(share)% of RAM. Quit it if you're not using it."),
                                   action: .quitApp(g.mainPID, g.name)))
            }
        }

        // Agen AI dan model lokal
        let agentRAM = agents.reduce(UInt64(0)) { $0 + $1.footprint }
        if agentRAM > ram / 4, let top = agents.first {
            out.append(Finding(severity: agentRAM > ram / 3 ? 2 : 1, icon: "sparkles", title: tr("Agen AI memakai \(gb(agentRAM))", "AI agents use \(gb(agentRAM))"),
                               detail: tr("Terbesar: \(top.kind) (\(gb(top.footprint))). Model lokal yang besar menyita RAM bersama.",
                                          "Largest: \(top.kind) (\(gb(top.footprint))). Large local models take up shared memory."),
                               action: .open(AppTab.agents.rawValue)))
        }
        for a in agents where a.growth > 0 {
            out.append(Finding(severity: 2, icon: "chart.line.uptrend.xyaxis", title: tr("\(a.kind) memorinya terus naik", "\(a.kind) keeps growing in memory"),
                               detail: tr("Bertambah \(gb(a.growth)) dalam \(a.growthMinutes) menit tanpa turun. Kemungkinan kebocoran memori atau tugas yang macet.",
                                          "Grew by \(gb(a.growth)) in \(a.growthMinutes) min without dropping. Likely a memory leak or a stuck task."),
                               action: .stopAgent(a.id, a.kind)))
        }
        for model in LocalModels.shared.models where model.loaded && LocalModels.fit(model.size) == .tooBig {
            out.append(Finding(severity: 2, icon: "cpu", title: tr("Model \(model.id) terlalu besar untuk RAM ini", "Model \(model.id) is too big for this RAM"),
                               detail: tr("File model \(gb(model.size)). \(LocalModels.recommendation)", "Model file \(gb(model.size)). \(LocalModels.recommendation)"),
                               action: .open(AppTab.agents.rawValue)))
        }

        // CPU dan suhu
        let busy = (core.cpu.user + core.cpu.system) * 100
        if busy >= 80, let p = core.topCPU.first {
            out.append(Finding(severity: 1, icon: "gauge.with.dots.needle.67percent", title: tr("CPU sibuk \(Int(busy))%", "CPU busy at \(Int(busy))%"),
                               detail: tr("Proses tersibuk: \(p.name).", "Busiest process: \(p.name)."), action: nil))
        }
        if core.cpu.thermal == .serious || core.cpu.thermal == .critical {
            out.append(Finding(severity: 2, icon: "thermometer.high", title: tr("Mac panas, chip diperlambat", "Mac is hot, the chip is throttled"),
                               detail: tr("macOS menurunkan kecepatan chip untuk mendinginkannya. Kurangi beban berat atau pastikan ventilasi lancar.",
                                          "macOS is slowing the chip down to cool it. Reduce heavy work or make sure the vents are clear."),
                               action: nil))
        }

        // Disk dan uptime
        if let v = core.volume, v.total > 0 {
            let freeFrac = Double(v.free) / Double(v.total)
            if freeFrac < 0.1 || v.free < 10 * 1_073_741_824 {
                out.append(Finding(severity: freeFrac < 0.05 ? 2 : 1, icon: "internaldrive", title: tr("Ruang disk tinggal \(gb(UInt64(v.free)))", "Only \(gb(UInt64(v.free))) of disk left"),
                                   detail: tr("Disk yang hampir penuh membuat swap dan pembaruan macOS tersendat.",
                                              "A nearly full disk makes swap and macOS updates struggle."),
                                   action: .open(AppTab.storage.rawValue)))
            }
        }
        let days = Int(ProcessInfo.processInfo.systemUptime / 86400)
        if days >= 7 && m.swapUsed > 2 * 1_073_741_824 {
            out.append(Finding(severity: 1, icon: "arrow.clockwise", title: tr("Mac belum di-restart \(days) hari", "Mac hasn't restarted in \(days) days"),
                               detail: tr("Restart membersihkan swap dan memori yang menumpuk.", "A restart clears accumulated swap and memory."),
                               action: .restart))
        }

        if out.isEmpty {
            let frozen = core.freezer.frozen.count
            out.append(Finding(severity: 0, icon: "checkmark.seal.fill", title: tr("Tidak ada masalah besar", "No major problems"),
                               detail: tr("Tekanan memori normal, swap kecil, CPU dan suhu wajar\(frozen > 0 ? ", \(frozen) app idle sedang dibekukan" : "").",
                                          "Normal memory pressure, small swap, CPU and temperature fine\(frozen > 0 ? ", \(frozen) idle apps frozen" : "")."),
                               action: nil))
        }
        return out.sorted { $0.severity > $1.severity }
    }

    static func headline(_ list: [Finding]) -> String {
        let serious = list.filter { $0.severity == 2 }.count, warn = list.filter { $0.severity == 1 }.count
        if serious > 0 { return tr("\(serious) penyebab utama ditemukan", "\(serious) main cause(s) found") }
        if warn > 0 { return tr("\(warn) hal perlu diperhatikan", "\(warn) thing(s) to watch") }
        return tr("Mac dalam kondisi baik", "Your Mac is in good shape")
    }

    static var instructions: String {
        tr("id", "en") == "en"
            ? "You are the assistant inside PY-Sys, a Mac monitor. Explain to a non-technical user in 2–3 short sentences why the Mac feels slow, using ONLY the numbers in the data. Do not invent numbers or apps. End with the single most useful action. Plain text, no lists."
            : "Kamu asisten di dalam PY-Sys, aplikasi pemantau Mac. Jelaskan kepada pengguna awam dalam 2–3 kalimat pendek bahasa Indonesia mengapa Mac terasa lambat, HANYA dengan angka yang ada di data. Jangan mengarang angka atau nama app. Akhiri dengan satu tindakan paling bermanfaat. Teks biasa, tanpa daftar."
    }

    static func facts(core: AetherCore, findings: [Finding]) -> String {
        let m = core.mem
        var lines = [
            "RAM: \(Fmt.bytes(m.used)) / \(Fmt.bytes(m.total)), pressure \(m.pressure)",
            "Swap: \(Fmt.bytes(m.swapUsed)), swap-out \(String(format: "%.1f", core.swapOutRate)) MB/s",
            "CPU: \(Int((core.cpu.user + core.cpu.system) * 100))%",
        ]
        lines += findings.map { "- \($0.title): \($0.detail)" }
        return lines.joined(separator: "\n")
    }

    // MARK: Tindakan

    func perform(_ a: DiagAction) {
        let ui = UIState.shared
        switch a {
        case .freeRAM:
            AetherCore.shared.freeUpRAM()
            ui.tab = FreeRAMRoute.tab
        case .open(let t):
            ui.tab = t
        case .quitApp(let pid, let name):
            guard confirm(tr("Tutup \(name)?", "Quit \(name)?"),
                          tr("App diminta menutup dengan normal; ia akan menanyakan dokumen yang belum disimpan.",
                             "The app is asked to quit normally; it will ask about unsaved documents.")) else { return }
            NSRunningApplication(processIdentifier: pid)?.terminate()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.run() }
        case .stopAgent(let pid, let name):
            guard confirm(tr("Hentikan \(name) (PID \(pid))?", "Stop \(name) (PID \(pid))?"),
                          tr("Proses diminta berhenti (SIGTERM). Pekerjaan yang belum disimpan bisa hilang.",
                             "The process is asked to quit (SIGTERM). Unsaved work may be lost.")) else { return }
            AgentMonitor.shared.stop(pid)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.run() }
        case .restart:
            Power.perform(.restart)
        }
    }

    private func confirm(_ title: String, _ text: String) -> Bool {
        let al = NSAlert()
        al.messageText = title
        al.informativeText = text
        al.addButton(withTitle: tr("Lanjutkan", "Continue"))
        al.addButton(withTitle: tr("Batal", "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        return al.runModal() == .alertFirstButtonReturn
    }
}

// MARK: - Tampilan

struct DiagnoseButton: View {
    @ObservedObject private var ui = UIState.shared
    var body: some View {
        Button {
            ui.tab = DiagnoseRoute.tab
            Diagnosis.shared.run()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "stethoscope")
                Text(tr("Kenapa Mac lambat? Analisis sekarang", "Why is my Mac slow? Analyze now"))
                Spacer()
                Image(systemName: "chevron.right").font(.caption)
            }
            .font(.callout.weight(.semibold))
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.07)))
        }
        .buttonStyle(.plain)
    }
}

struct DiagnosisView: View {
    @ObservedObject private var d = Diagnosis.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: d.findings.contains { $0.severity == 2 } ? "exclamationmark.octagon.fill"
                      : (d.findings.contains { $0.severity == 1 } ? "exclamationmark.triangle.fill" : "checkmark.seal.fill"))
                    .foregroundStyle(d.findings.contains { $0.severity == 2 } ? Color.red
                                     : (d.findings.contains { $0.severity == 1 } ? Color.orange : Color.green))
                    .font(.title2)
                VStack(alignment: .leading, spacing: 1) {
                    Text(d.headline).font(.headline)
                    if let w = d.when {
                        Text(tr("Dianalisis \(w.formatted(date: .omitted, time: .shortened))", "Analyzed at \(w.formatted(date: .omitted, time: .shortened))"))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button(tr("Analisis ulang", "Analyze again")) { d.run() }.controlSize(.small)
            }

            if d.thinking {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text(tr("AI di perangkat sedang menyusun penjelasan…", "On-device AI is writing an explanation…"))
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else if let t = d.aiText {
                VStack(alignment: .leading, spacing: 4) {
                    Text(t).font(.callout).fixedSize(horizontal: false, vertical: true)
                    if let s = d.aiSource {
                        Label(s, systemImage: "sparkles").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.10)))
            }

            ForEach(d.findings) { f in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Image(systemName: f.icon)
                            .foregroundStyle(f.severity == 2 ? Color.red : (f.severity == 1 ? Color.orange : Color.green))
                            .frame(width: 18)
                        Text(f.title).font(.callout.bold())
                    }
                    Text(f.detail).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 26)
                    if let a = f.action {
                        Button(a.label) { d.perform(a) }
                            .controlSize(.small)
                            .padding(.leading, 26)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
            }

            Toggle(tr("Penjelasan dengan AI di perangkat", "Explain with on-device AI"), isOn: $d.useAI)
                .font(.caption)
            Text(tr("Memakai Apple Intelligence (macOS 26, Apple Silicon) atau model Ollama yang sedang berjalan. Semua diproses di Mac ini; tidak ada data yang dikirim ke internet. Tanpa keduanya, analisis tetap berjalan dengan aturan bawaan.",
                    "Uses Apple Intelligence (macOS 26, Apple Silicon) or an Ollama model that is already running. Everything stays on this Mac; nothing is sent to the internet. Without either, the analysis still runs on built-in rules."))
                .font(.caption2).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Bagian "Saran model lokal" di halaman Agen AI.
struct ModelAdviceSection: View {
    @ObservedObject private var lm = LocalModels.shared

    var body: some View {
        GroupBox(tr("Saran model lokal", "Local model advice")) {
            VStack(alignment: .leading, spacing: 6) {
                Text(LocalModels.recommendation).font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
                if lm.reachable {
                    if lm.models.isEmpty {
                        Text(tr("Ollama berjalan, belum ada model terpasang.", "Ollama is running with no models installed."))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    ForEach(lm.models) { m in
                        let fit = LocalModels.fit(m.size)
                        HStack(spacing: 6) {
                            Image(systemName: fit == .ok ? "checkmark.circle.fill" : (fit == .tight ? "exclamationmark.circle.fill" : "xmark.octagon.fill"))
                                .foregroundStyle(fit == .ok ? Color.green : (fit == .tight ? Color.orange : Color.red))
                            Text(m.id).font(.caption.monospaced()).lineLimit(1)
                            if m.loaded {
                                Text(tr("dimuat", "loaded")).font(.caption2.bold())
                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                    .background(Capsule().fill(Color.accentColor.opacity(0.2)))
                            }
                            Spacer()
                            Text(Fmt.bytes(m.size)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            Text(fit == .ok ? tr("cocok", "fits") : (fit == .tight ? tr("ketat", "tight") : tr("terlalu besar", "too big")))
                                .font(.caption2)
                                .foregroundStyle(fit == .ok ? Color.green : (fit == .tight ? Color.orange : Color.red))
                        }
                    }
                } else {
                    Text(tr("Daftar model tampil di sini bila Ollama berjalan.", "Models appear here when Ollama is running."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await lm.refresh() }
    }
}
