import Cocoa
import WebKit
import Carbon
import AVFoundation

struct Todo: Codable { var id: UUID; var title: String; var category: String; var status: String; var priority: String? = nil; var scheduleDate: String? = nil; var scheduleTime: String? = nil; var completedAt: Double? = nil; var priorityTopAt: Double? = nil
    mutating func setStatus(_ newStatus: String) {
        if newStatus != status { priorityTopAt = nil; completedAt = newStatus == "完成" ? Date().timeIntervalSince1970 : nil }
        status = newStatus
    }
}
struct FocusTimer: Codable { var enabled: Bool; var duration: Double; var remaining: Double; var mode: String; var deadline: Double? }
struct Habit: Codable { var id: UUID; var title: String; var frequency: String; var startDate: String; var weekday: Int; var completedDates: [String]; var intervalDays: Int? = nil }
struct NotePage: Codable { var id: UUID; var text: String; var color: Int }
struct Document: Codable { var notes: [NotePage]? = nil; var note: String? = nil; var habits: [Habit]? = nil; var deletedHabits: [Habit]? = nil; var tasks: [Todo] = []; var focusTimers: [String: FocusTimer]? = nil; var deletedTasks: [Todo]? = nil }
func starterDocument(now: Date = Date()) -> Document {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    let today = formatter.string(from: now)
    let studyID = UUID()
    var document = Document()
    document.tasks = [
        Todo(id: UUID(), title: "Example: plan your top 3 tasks", category: "work", status: "待办", priority: "high"),
        Todo(id: UUID(), title: "Example: pick up groceries", category: "life", status: "待办"),
        Todo(id: UUID(), title: "Example: write down one idea", category: "create", status: "待办"),
        Todo(id: studyID, title: "Example: read for 5 minutes", category: "study", status: "待办"),
        Todo(id: UUID(), title: "Example: waiting for a reply", category: "work", status: "暂停"),
        Todo(id: UUID(), title: "Example: a finished task", category: "life", status: "完成", completedAt: now.timeIntervalSince1970),
        Todo(id: UUID(), title: "Example: a plan you no longer need", category: "create", status: "取消"),
        Todo(id: UUID(), title: "Example: review your day", category: "schedule", status: "待办", scheduleDate: today, scheduleTime: "18:00")
    ]
    document.habits = [Habit(id: UUID(), title: "Example: drink a glass of water", frequency: "daily", startDate: today, weekday: 1, completedDates: [])]
    document.focusTimers = [studyID.uuidString: FocusTimer(enabled: true, duration: 300, remaining: 300, mode: "idle", deadline: nil)]
    document.note = "Welcome to Desktop To-do!\n\nThese are editable examples. Change or delete them whenever you like.\n\nSchedule: open the calendar to add a dated plan.\nHabits: tick the daily example and watch the star celebrate.\nTasks: add your own tasks in work, life, create or study. Drag tasks to reorder them or move them to a status tab.\nFocus: open the study example and press Start for a 5-minute timer.\nNotes: write here; your notes save automatically.\nStar: click the star to collapse the window. Click it again to return.\n\nEverything is saved locally on this Mac."
    return document
}

func moveHighPriorityTaskToFront(_ tasks: inout [Todo], id: UUID) {
    guard let index = tasks.firstIndex(where: { $0.id == id }),
          tasks[index].priority == "high", tasks[index].category != "schedule" else { return }
    func group(_ category: String) -> String {
        ["工作": "work", "生活": "life", "创作": "create", "content": "create", "学习": "study"][category] ?? category
    }
    var task = tasks.remove(at: index)
    task.priorityTopAt = task.status == "完成" ? Date().timeIntervalSince1970 : nil
    let first = tasks.firstIndex { group($0.category) == group(task.category) && $0.status == task.status }
    tasks.insert(task, at: first ?? min(index, tasks.count))
}

final class FloatingWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func performClose(_ sender: Any?) { }
}
final class LampGlowView: NSView {
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill(); bounds.fill()
        let colors = [NSColor(calibratedRed: 1, green: 0.97, blue: 0.78, alpha: 0.72), NSColor(calibratedRed: 1, green: 0.92, blue: 0.52, alpha: 0.40), NSColor(calibratedRed: 1, green: 0.85, blue: 0.30, alpha: 0.16), NSColor(calibratedRed: 1, green: 0.9, blue: 0.5, alpha: 0)]
        let glow = NSGradient(colors: colors)!
        glow.draw(fromCenter: NSPoint(x: bounds.midX, y: bounds.midY), radius: 0, toCenter: NSPoint(x: bounds.midX, y: bounds.midY), radius: bounds.width / 2, options: [])
    }
}
final class Delegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var window: FloatingWindow!
    var web: WKWebView!
    var glowWindow: NSPanel!
    var doc = Document()
    var lastData: Data?
    var timer: Timer?
    var hotKey: EventHotKeyRef?
    var keyMonitor: Any?
    var expandedFrame: NSRect?
    var bubbleFrame: NSRect?
    var gestureFrame: NSRect?
    var gestureMouse = NSPoint.zero
    var gestureEdge = ""
    var alarmPlayer: AVAudioPlayer?
    var alarmActive = false
    var editorOpen = false
    var floatingTimer = false
    var timerFrame: NSRect?
    var collapsed = false
    var error = ""
    var dataURL: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Desktop To-do Beta", isDirectory: true).appendingPathComponent("Desktop To-do Data.json") }
    func prepareDataIfNeeded() throws {
        let manager = FileManager.default
        try manager.createDirectory(at: dataURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard !manager.fileExists(atPath: dataURL.path) else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(starterDocument()).write(to: dataURL, options: .withoutOverwriting)
    }
    func applicationDidFinishLaunching(_ n: Notification) {
        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "todo")
        web = WKWebView(frame: .zero, configuration: config)
        web.setValue(false, forKey: "drawsBackground")
        web.navigationDelegate = self
        web.focusRingType = .none
        window = FloatingWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 490), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.title = "Desktop To-do"
        window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = true
        window.level = .floating; window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        window.contentView = web
        glowWindow = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 180, height: 180), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        glowWindow.isOpaque = false; glowWindow.backgroundColor = .clear
        glowWindow.hasShadow = false; glowWindow.ignoresMouseEvents = true
        glowWindow.level = .floating; glowWindow.hidesOnDeactivate = false
        glowWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        glowWindow.contentView = LampGlowView(frame: NSRect(x: 0, y: 0, width: 180, height: 180))
        let screen = NSScreen.main!.visibleFrame
        window.setFrameOrigin(NSPoint(x: screen.maxX - 360, y: screen.maxY - 510))
        do { try prepareDataIfNeeded() } catch {
            let alert = NSAlert()
            alert.messageText = "Could not prepare Desktop To-do"
            alert.informativeText = "The app could not create its local data folder. Please check your disk space and folder permissions, then reopen the app. Existing data has not been changed."
            alert.addButton(withTitle: "Quit")
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        reload()
        let html = Bundle.main.url(forResource: "panel", withExtension: "html")!
        web.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())
        timer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in self?.reload(); self?.expireFocusTimers() }
        window.makeKeyAndOrderFront(nil)
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let owner = Unmanaged<Delegate>.fromOpaque(userData).takeUnretainedValue()
            owner.show()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        let result = RegisterEventHotKey(UInt32(kVK_ANSI_T), UInt32(controlKey | optionKey), EventHotKeyID(signature: 0x544F444F, id: 1), GetApplicationEventTarget(), 0, &hotKey)
        if result != noErr { NSLog("Unable to register Control-Option-T: %d", result) }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.modifierFlags.contains([.control, .option]), event.keyCode == UInt16(kVK_ANSI_T) { self?.show(); return nil }
            if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "w" { self?.collapse(); return nil }
            if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "q" { self?.quit(); return nil }
            return event
        }
    }
    func reload() {
        do {
            let data = try Data(contentsOf: dataURL)
            if data == lastData { return }
            let next = try JSONDecoder().decode(Document.self, from: data)
            guard Set(next.tasks.map(\.id)).count == next.tasks.count else { throw NSError(domain:"Duplicate task IDs",code:1) }
            doc = next; lastData = data; error = ""; push()
        } catch { self.error = "Could not read tasks. Existing data has been kept."; push() }
    }
    func expireFocusTimers() {
        guard var timers = doc.focusTimers else { return }
        let now = Date().timeIntervalSince1970 * 1000
        var changed = false
        for (id, var timer) in timers where timer.enabled && timer.mode == "running" {
            if let end = timer.deadline, end <= now {
                timer.mode = "expired"; timer.remaining = 0; timer.deadline = nil
                timers[id] = timer; changed = true
            }
        }
        if changed { doc.focusTimers = timers; save() }
    }
    func validDate(_ text: String?) -> Bool {
        guard let text, text.count == 10 else { return false }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        guard let d = f.date(from: text) else { return false }; return f.string(from: d) == text
    }
    func save() {
        do {
            let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(doc); try data.write(to: dataURL, options: .atomic)
            lastData = data; error = ""
        } catch { self.error = "Could not save. Please check the data folder." }
        push()
    }
    func syncFocusAlarm() {
        let expired = (doc.focusTimers ?? [:]).contains { id, t in
            t.enabled && t.mode == "expired" && doc.tasks.contains { $0.id.uuidString == id }
        }
        if !expired {
            alarmPlayer?.stop(); alarmPlayer?.currentTime = 0; alarmActive = false
            return
        }
        guard !alarmActive else { return }
        do {
            if alarmPlayer == nil, let url = Bundle.main.url(forResource: "focus-alarm", withExtension: "mp3") {
                alarmPlayer = try AVAudioPlayer(contentsOf: url)
                alarmPlayer?.numberOfLoops = -1
                alarmPlayer?.volume = 0.5
                alarmPlayer?.prepareToPlay()
            }
            alarmActive = alarmPlayer?.play() ?? false
        } catch { NSLog("Could not play focus alarm: %@", error.localizedDescription) }
    }
    func push() {
        syncFocusAlarm()
        guard web != nil, let data = try? JSONEncoder().encode(doc), let json = String(data: data, encoding: .utf8), let errData = try? JSONEncoder().encode(error), let err = String(data: errData, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.receive && window.receive(\(json), \(err))", completionHandler: nil)
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { push() }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let m = message.body as? [String: Any], let action = m["action"] as? String else { return }
        if ["addNotePage", "editNotePage", "orderNotePages", "removeEmptyNotePage"].contains(action) {
            let legacyID = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!
            var pages = doc.notes ?? [NotePage(id: legacyID, text: doc.note ?? "", color: 0)]
            if action == "addNotePage" {
                pages.append(NotePage(id: UUID(), text: "", color: pages.count % 5))
            } else if action == "editNotePage", let rawID = m["id"] as? String,
                      let id = UUID(uuidString: rawID), let text = m["text"] as? String,
                      let i = pages.firstIndex(where: { $0.id == id }) {
                pages[i].text = text
                if id == legacyID { doc.note = text }
            } else if action == "removeEmptyNotePage", let rawID = m["id"] as? String,
                      let id = UUID(uuidString: rawID), let i = pages.firstIndex(where: { $0.id == id }) {
                guard pages[i].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                pages.remove(at: i)
                if id == legacyID { doc.note = "" }
            } else if action == "orderNotePages", let ids = m["ids"] as? [String] {
                let order = ids.compactMap { UUID(uuidString: $0) }
                guard order.count == pages.count, Set(order).count == pages.count,
                      Set(order) == Set(pages.map { $0.id }) else { return }
                let lookup = Dictionary(uniqueKeysWithValues: pages.map { ($0.id, $0) })
                pages = order.compactMap { lookup[$0] }
            } else { return }
            doc.notes = pages; save(); return
        }
        if action == "saveNote", let text = m["text"] as? String { doc.note = text; save(); return }
        if action == "saveHabit", let title = m["title"] as? String, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let frequency = m["frequency"] as? String, ["daily", "alternate", "weekly", "interval"].contains(frequency),
           let startDate = m["startDate"] as? String, validDate(startDate), let weekday = m["weekday"] as? Int, (0...6).contains(weekday) {
            if frequency == "interval", !(2...6).contains(m["intervalDays"] as? Int ?? 0) { return }
            if doc.habits == nil { doc.habits = [] }
            if let id = m["id"] as? String, let i = doc.habits?.firstIndex(where: { $0.id.uuidString == id }) {
                doc.habits?[i].title = title; doc.habits?[i].frequency = frequency; doc.habits?[i].weekday = weekday; doc.habits?[i].startDate = startDate; doc.habits?[i].intervalDays = frequency == "interval" ? m["intervalDays"] as? Int : nil
            } else { doc.habits?.append(Habit(id: UUID(), title: title, frequency: frequency, startDate: startDate, weekday: weekday, completedDates: [], intervalDays: frequency == "interval" ? m["intervalDays"] as? Int : nil)) }
            save(); return
        }
        if let id = m["id"] as? String, let i = doc.habits?.firstIndex(where: { $0.id.uuidString == id }) {
            if action == "toggleHabit", let day = m["day"] as? String, validDate(day) {
                if doc.habits![i].completedDates.contains(day) { doc.habits?[i].completedDates.removeAll(where: { $0 == day }) }
                else { doc.habits?[i].completedDates.append(day) }; save(); return
            }
            if action == "deleteHabit" {
                if doc.deletedHabits == nil { doc.deletedHabits = [] }
                let removedHabit = doc.habits!.remove(at: i); doc.deletedHabits?.append(removedHabit); save(); return
            }
        }
        if action == "restoreHabit", let id = m["id"] as? String, let i = doc.deletedHabits?.firstIndex(where: { $0.id.uuidString == id }) {
            let item = doc.deletedHabits!.remove(at: i); if doc.habits == nil { doc.habits = [] }; doc.habits?.append(item); save(); return
        }
        if action == "editorOpen", let open = m["open"] as? Bool {
            editorOpen = open
            if open {
                var f = window.frame; let top = f.maxY
                f.size.width = max(320, f.width); f.size.height = max(520, f.height); f.origin.y = top - f.height
                window.setFrame(f, display: true)
            }
            return
        }
        if action == "beginGeometry" {
            gestureFrame = window.frame; gestureMouse = NSEvent.mouseLocation
            gestureEdge = m["edge"] as? String ?? ""
            return
        }
        if action == "updateGeometry", let initial = gestureFrame {
            let dx = m["dx"] as? Double ?? 0, dy = -(m["dy"] as? Double ?? 0)
            var frame = initial
            if gestureEdge.isEmpty { frame.origin.x += dx; frame.origin.y += dy }
            else if !collapsed {
                if gestureEdge.contains("e") { frame.size.width = max(editorOpen ? 320 : 300, initial.width + dx) }
                if gestureEdge.contains("w") { frame.size.width = max(editorOpen ? 320 : 300, initial.width - dx); frame.origin.x = initial.maxX - frame.width }
                if gestureEdge.contains("n") { frame.size.height = max(editorOpen ? 520 : 390, initial.height + dy) }
                if gestureEdge.contains("s") { frame.size.height = max(editorOpen ? 520 : 390, initial.height - dy); frame.origin.y = initial.maxY - frame.height }
            }
            window.setFrame(frame, display: true)
            updateLampGlow()
            return
        }
        if action == "endGeometry" { gestureFrame = nil; return }
        if action == "collapseTimer", let id = m["id"] as? String, doc.focusTimers?[id] != nil {
            floatingTimer = true; changeShape(true); return
        }
        if action == "collapse" { floatingTimer = false; collapse(); return }
        if action == "expand" { show(); return }
        if action == "quit" { quit(); return }
        if action == "reveal" { reveal(); return }
        if action == "moveWindow", let dx = m["dx"] as? Double, let dy = m["dy"] as? Double {
            let f = window.frame; window.setFrameOrigin(NSPoint(x: f.minX + dx, y: f.minY - dy)); return
        }
        reload(); guard error.isEmpty else { push(); return }
        if action == "restore", let id = m["id"] as? String, let i = doc.deletedTasks?.firstIndex(where: { $0.id.uuidString == id }) {
            let task = doc.deletedTasks!.remove(at: i)
            if !doc.tasks.contains(where: { $0.id == task.id }) { doc.tasks.append(task) }
            save(); return
        }
        if action == "focusTimer", let id = m["id"] as? String,
           doc.tasks.contains(where: { $0.id.uuidString == id }),
           let raw = m["timer"] as? [String: Any],
           let data = try? JSONSerialization.data(withJSONObject: raw),
           var timer = try? JSONDecoder().decode(FocusTimer.self, from: data),
           ["idle", "running", "paused", "expired", "overtime", "overtimePaused"].contains(timer.mode),
           timer.duration >= 1 && timer.duration <= 86399,
           timer.remaining >= 0 && (timer.remaining <= timer.duration || ["overtime", "overtimePaused"].contains(timer.mode)) {
            if ["running", "overtime"].contains(timer.mode) && timer.deadline == nil { return }
            if !timer.enabled { timer.mode = "idle"; timer.deadline = nil; timer.remaining = timer.duration }
            if doc.focusTimers == nil { doc.focusTimers = [:] }
            doc.focusTimers?[id] = timer; save(); return
        }
        if action == "add", let title = m["title"] as? String, let category = m["category"] as? String, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let scheduled = m["scheduleDate"] as? String
            if category == "schedule" && !validDate(scheduled) { error = "Choose a valid schedule date."; push(); return }
            let time = m["scheduleTime"] as? String ?? "09:00"
            if category == "schedule" {
                let parts = time.split(separator: ":")
                guard time.count == 5, parts.count == 2, let h = Int(parts[0]), let minute = Int(parts[1]), (0...23).contains(h), (0...59).contains(minute) else { error = "Choose a valid time."; push(); return }
            }
            doc.tasks.append(Todo(id: UUID(), title: title, category: category, status: "待办", scheduleDate: category == "schedule" ? scheduled : nil, scheduleTime: category == "schedule" ? time : nil))
        }
        if let idText = m["id"] as? String, let id = UUID(uuidString: idText), let i = doc.tasks.firstIndex(where: {$0.id == id}) {
            if action == "delete" {
                let task = doc.tasks.remove(at: i)
                if doc.deletedTasks == nil { doc.deletedTasks = [] }
                doc.deletedTasks?.append(task); doc.focusTimers?.removeValue(forKey: idText)
                save(); return
            }
            if action == "update" {
                let category = m["category"] as? String ?? doc.tasks[i].category
                if category == "schedule", m["category"] != nil {
                    guard let day = m["scheduleDate"] as? String, validDate(day) else { error = "Choose a valid schedule date."; push(); return }
                    if let time = m["scheduleTime"] as? String {
                        let parts = time.split(separator: ":")
                        guard time.count == 5, parts.count == 2, let h = Int(parts[0]), let minute = Int(parts[1]), (0...23).contains(h), (0...59).contains(minute) else { error = "Choose a valid time."; push(); return }
                        doc.tasks[i].scheduleTime = time
                    }
                    doc.tasks[i].scheduleDate = day
                    doc.focusTimers?.removeValue(forKey: idText)
                } else if category != "schedule" { doc.tasks[i].scheduleDate = nil; doc.tasks[i].scheduleTime = nil }
                if let priority = m["priority"] as? String, ["high", "medium", "normal"].contains(priority) { doc.tasks[i].priority = priority }
                if let title = m["title"] as? String, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { doc.tasks[i].title = title }
                if let state = m["status"] as? String, ["待办","暂停","完成","取消"].contains(state) { doc.tasks[i].setStatus(state) }
                if let category = m["category"] as? String { doc.tasks[i].category = category }
                if let priority = m["priority"] as? String {
                    if priority == "high" { moveHighPriorityTaskToFront(&doc.tasks, id: id) }
                    else if ["normal", "medium"].contains(priority) { doc.tasks[i].priorityTopAt = nil }
                }
            }
            if action == "move", let category = m["category"] as? String {
                var task = doc.tasks.remove(at: i); task.category = category
                if let before = m["before"] as? String, let j = doc.tasks.firstIndex(where: {$0.id.uuidString == before}) { doc.tasks.insert(task, at: j) }
                else if let j = doc.tasks.lastIndex(where: {$0.category == category && $0.status == task.status}) { doc.tasks.insert(task, at: j + 1) }
                else { doc.tasks.append(task) }
            }
        }
        save()
    }
    func updateLampGlow() {
        guard glowWindow != nil else { return }
        if !collapsed { glowWindow.orderOut(nil); return }
        let f = window.frame
        let glowWidth: CGFloat = floatingTimer ? 260 : 180
        glowWindow.setFrame(NSRect(x: f.midX - glowWidth / 2, y: f.midY + (floatingTimer ? 15 : 0) - glowWidth / 2, width: glowWidth, height: glowWidth), display: true)
        glowWindow.order(.below, relativeTo: window.windowNumber)
    }
    func changeShape(_ small: Bool) {
        let screen = window.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
        if small != collapsed {
            if collapsed { if floatingTimer { timerFrame = window.frame } else { bubbleFrame = window.frame } } else { expandedFrame = window.frame }
        }
        collapsed = small
        window.hasShadow = !small
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.closeButton)?.isEnabled = false
        web.evaluateJavaScript("document.body.classList.toggle('collapsed', \(small ? "true" : "false"))")
        web.evaluateJavaScript("document.body.classList.toggle('floating-timer', \(floatingTimer ? "true" : "false"))")
        let size = small ? (floatingTimer ? NSSize(width: 200, height: 140) : NSSize(width: 80, height: 80)) : NSSize(width: 340, height: 490)
        let defaultFrame = NSRect(x: screen.maxX - size.width - 20, y: screen.maxY - size.height - 20, width: size.width, height: size.height)
        window.setFrame((small ? (floatingTimer ? timerFrame : bubbleFrame) : expandedFrame) ?? defaultFrame, display: true)
        window.orderFrontRegardless()
        updateLampGlow()
    }
    @objc func togglePanel() {
        if window.isVisible && !collapsed { collapse() } else { show() }
    }
    @objc func collapse() { changeShape(true) }
    @objc func show() { changeShape(false); window.makeKeyAndOrderFront(nil) }
    @objc func reveal() { NSWorkspace.shared.activateFileViewerSelecting([dataURL]) }
    @objc func quit() {
        let alert = NSAlert()
        alert.messageText = "Quit Desktop To-do?"
        alert.informativeText = "Your tasks are saved. Choose Collapse instead to keep the floating star on your desktop, or Quit app to stop it."
        alert.addButton(withTitle: "Collapse instead")
        alert.addButton(withTitle: "Keep open")
        alert.addButton(withTitle: "Quit app")
        NSApp.activate(ignoringOtherApps: true)
        let result = alert.runModal()
        if result == .alertFirstButtonReturn { web.evaluateJavaScript("document.querySelector('#settingsDialog').close()"); collapse() }
        if result == .alertThirdButtonReturn { NSApp.terminate(nil) }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { show(); return true }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
