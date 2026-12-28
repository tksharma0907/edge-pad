// The Gestures page in Settings.
import SwiftUI

private struct ShapePicture: View {
    let shape: Shape
    var body: some View {
        Canvas { context, size in
            let points = Recognizer.normalise(shape.templates[0])
            var path = Path()
            path.addLines(points.map { CGPoint(x: size.width / 2 + $0.x * 26, y: size.height / 2 - $0.y * 26) })
            context.stroke(path, with: .color(.accentColor), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 40, height: 36)
        .background(.quaternary, in: .rect(cornerRadius: 8))
    }
}

private struct GestureRow: View {
    let shape: Shape
    @AppStorage private var choice: String
    @State private var redraw = 0
    init(shape: Shape) {
        self.shape = shape
        _choice = AppStorage(wrappedValue: Gestures.action(shape).rawValue, "gesture.\(shape.rawValue)")
    }
    var body: some View {
        HStack(spacing: 12) {
            ShapePicture(shape: shape)
            Picker(shape.name, selection: $choice) {
                ForEach(GestureAction.allCases) { Text($0.title).tag($0.rawValue) }
            }
        }
        if choice == GestureAction.keystroke.rawValue { KeyRecorder(index: Gestures.slot(shape)) { redraw += 1 } }
        if choice == GestureAction.appleShortcut.rawValue { ShortcutPicker(index: Gestures.slot(shape)) { redraw += 1 } }
    }
}

private struct WorkSetupSection: View {
    @State private var items = WorkSetup.items
    @State private var site = ""
    var body: some View {
        Section("Work setup opens") {
            ForEach(items, id: \.self) { item in
                LabeledContent(item.hasPrefix("/") ? URL(fileURLWithPath: item).lastPathComponent : item) {
                    Button("Remove") { save(items.filter { $0 != item }) }
                }
            }
            Button("Add apps or folders…") {
                let panel = NSOpenPanel()
                panel.allowsMultipleSelection = true
                panel.canChooseDirectories = true
                panel.directoryURL = URL(fileURLWithPath: "/Applications")
                if panel.runModal() == .OK { save(items + panel.urls.map(\.path)) }
            }
            HStack {
                TextField("Website", text: $site, prompt: Text("example.com")).onSubmit(addSite)
                Button("Add", action: addSite).disabled(site.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
    private func addSite() {
        var s = site.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return }
        if !s.contains("://") { s = "https://" + s }
        save(items + [s])
        site = ""
    }
    private func save(_ new: [String]) {
        var seen = Set<String>()
        items = new.filter { seen.insert($0).inserted }
        WorkSetup.items = items
    }
}

struct GesturesPage: View {
    @AppStorage("gesturesOn") private var on = true
    var body: some View {
        Form {
            Section {
                Toggle("Draw gestures", isOn: $on)
            } footer: {
                Text("Hold ⌘ first, then draw with one finger in the middle of the trackpad.").foregroundStyle(.secondary)
            }
            Section("Shapes") {
                ForEach(Shape.allCases) { GestureRow(shape: $0) }
            }
            .disabled(!on)
            WorkSetupSection()
        }
        .formStyle(.grouped)
    }
}
