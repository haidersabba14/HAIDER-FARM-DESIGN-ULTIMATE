import SwiftUI
import PhotosUI
import Vision
import UIKit

struct RootView: View {
    @EnvironmentObject private var store: FarmStore
    var body: some View {
        NavigationStack {
            Group { if store.playerName.isEmpty { SetupView() } else { dashboard } }
                .navigationTitle("Haider Farm Design")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { store.darkMode.toggle() } label: { Image(systemName: store.darkMode ? "sun.max" : "moon") }
                    }
                }
        }.tint(Color(red: 0.20, green: 0.48, blue: 0.30))
    }

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Welcome, \(store.playerName)").font(.largeTitle.bold())
                    Text("Level \(store.level) • Plan with confirmed inventory").foregroundStyle(.secondary)
                }
                HStack { stat("Inventory types", value: "\(store.inventory.count)"); stat("Saved layouts", value: "\(store.layouts.count)") }
                NavigationLink { InventoryView() } label: { actionCard("My Inventory", detail: "Manage confirmed items and quantities", icon: "shippingbox") }
                NavigationLink { ScannerView() } label: { actionCard("Scan Inventory", detail: "Import screenshots and review detected text", icon: "camera") }
                NavigationLink { LayoutsView() } label: { actionCard("AI Farm Designer", detail: "Generate three offline draft layouts", icon: "sparkles") }
                NavigationLink { FarmEditorView() } label: { actionCard("Farm Editor", detail: "Place, move, remove and undo grid edits", icon: "square.grid.3x3") }\n                NavigationLink { FarmStudioView() } label: { actionCard("Advanced Design Studio", detail: "Districts, layers, versions, evaluation and safe commands", icon: "building.2.crop.circle") }
                Text("Independent planning companion. Not affiliated with or endorsed by Supercell. Does not modify Hay Day.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding()
        }
    }
    private func stat(_ title: String, value: String) -> some View {
        VStack(alignment: .leading) { Text(value).font(.title.bold()); Text(title).font(.caption).foregroundStyle(.secondary) }
            .frame(maxWidth: .infinity, alignment: .leading).padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
    private func actionCard(_ title: String, detail: String, icon: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title2).frame(width: 46, height: 46).background(.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading) { Text(title).font(.headline); Text(detail).font(.caption).foregroundStyle(.secondary) }
            Spacer(); Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }.padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct SetupView: View {
    @EnvironmentObject private var store: FarmStore
    @State private var name = ""
    @State private var level = 10.0
    @State private var language = "English"
    @State private var style = "Nature"
    var body: some View {
        Form {
            Section("Welcome to your farm planner") {
                TextField("Player name", text: $name)
                HStack { Text("Hay Day level"); Spacer(); Text("\(Int(level))") }
                Slider(value: $level, in: 1...150, step: 1)
                Picker("Language", selection: $language) {
                    Text("English").tag("English"); Text("العربية").tag("العربية")
                }
                Picker("Preferred style", selection: $style) {
                    ForEach(["Royal", "Luxury", "Nature", "Modern", "Organized"], id: \.self) { Text($0).tag($0) }
                }
                Button("Create my farm workspace") {
                    store.configure(name: name.trimmingCharacters(in: .whitespaces), level: Int(level))
                }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Section { Text("Your data is stored locally. No game account connection is used.") }
        }
    }
}

struct InventoryView: View {
    @EnvironmentObject private var store: FarmStore
    @State private var name = ""
    @State private var category: FarmCategory = .decoration
    @State private var quantity = 1
    @State private var search = ""
    private var filtered: [FarmItem] {
        search.isEmpty ? store.inventory : store.inventory.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }
    var body: some View {
        List {
            Section("Add confirmed item") {
                TextField("Exact item name", text: $name)
                Picker("Category", selection: $category) { ForEach(FarmCategory.allCases) { Text($0.rawValue).tag($0) } }
                Stepper("Quantity: \(quantity)", value: $quantity, in: 1...999)
                Button("Add to inventory") {
                    store.addItem(name: name, category: category, quantity: quantity)
                    name = ""; quantity = 1
                }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            Section("My items") {
                TextField("Search inventory", text: $search)
                ForEach(filtered) { item in
                    HStack {
                        VStack(alignment: .leading) { Text(item.name); Text(item.category.rawValue).font(.caption).foregroundStyle(.secondary) }
                        Spacer()
                        Button { store.changeQuantity(for: item, by: -1) } label: { Image(systemName: "minus.circle") }
                        Text("\(item.quantity)").monospacedDigit()
                        Button { store.changeQuantity(for: item, by: 1) } label: { Image(systemName: "plus.circle") }
                    }
                }.onDelete { offsets in offsets.map { filtered[$0] }.forEach { store.setQuantity(for: $0, to: 0) } }
            }
            Section { ShareLink(item: store.exportInventoryCSV()) { Label("Export inventory CSV", systemImage: "square.and.arrow.up") } }
        }.navigationTitle("My Inventory")
    }
}

struct ScannerView: View {
    @State private var photo: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var candidates: [ScanCandidate] = []
    @State private var status = "Choose a screenshot. Text recognition is a helper, not proof of item identity."
    var body: some View {
        Form {
            PhotosPicker(selection: $photo, matching: .images) {
                Label("Choose inventory screenshot", systemImage: "photo")
            }
            .onChange(of: photo) { item in
                Task {
                    guard let data = try? await item?.loadTransferable(type: Data.self),
                          let uiImage = UIImage(data: data) else { status = "Could not load this image."; return }
                    image = uiImage
                    recognize(uiImage)
                }
            }
            if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 230) }
            Section("Detected text candidates") {
                Text(status).font(.footnote).foregroundStyle(.secondary)
                ForEach(candidates) { candidate in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(candidate.text)
                        HStack {
                            Text("Text confidence: \(Int(candidate.confidence * 100))%").font(.caption).foregroundStyle(.secondary)
                            Spacer(); Text("Not item-confirmed").font(.caption2).foregroundStyle(.orange)
                        }
                    }
                }
            }
            Text("This scanner extracts visible text only. It does not yet classify Hay Day decorations, trees or buildings, and does not count objects. Confirm items manually in My Inventory.")
                .font(.footnote).foregroundStyle(.secondary)
        }.navigationTitle("Inventory Scanner")
    }
    private func recognize(_ image: UIImage) {
        guard let cg = image.cgImage else { status = "Image format not supported."; return }
        status = "Analyzing image…"
        let request = VNRecognizeTextRequest { request, error in
            let observations = request.results as? [VNRecognizedTextObservation] ?? []
            let results = observations.compactMap { observation -> ScanCandidate? in
                guard let text = observation.topCandidates(1).first else { return nil }
                return ScanCandidate(text: text.string, confidence: Double(text.confidence))
            }
            DispatchQueue.main.async {
                candidates = results
                status = error == nil ? (results.isEmpty ? "No readable text found." : "Found \(results.count) text lines. Review manually.") : "Text recognition failed."
            }
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["en-US"]
        DispatchQueue.global(qos: .userInitiated).async {
            do { try VNImageRequestHandler(cgImage: cg).perform([request]) }
            catch { DispatchQueue.main.async { status = "Could not analyze this image." } }
        }
    }
}

struct LayoutsView: View {
    @EnvironmentObject private var store: FarmStore
    var body: some View {
        List {
            Section {
                Button { store.generateLayouts() } label: {
                    Label("Generate three layouts from confirmed inventory", systemImage: "sparkles")
                }.disabled(store.inventory.isEmpty)
            }
            Section("Saved layouts") {
                ForEach(store.layouts) { layout in
                    NavigationLink { FarmEditorView(layoutID: layout.id) } label: {
                        VStack(alignment: .leading) {
                            Text(layout.name).font(.headline)
                            Text("\(layout.items.count) items • \(layout.style) • \(layout.width)×\(layout.height)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }.navigationTitle("Farm Designer")
    }
}

struct FarmEditorView: View {
    @EnvironmentObject private var store: FarmStore
    var layoutID: UUID? = nil
    @State private var activeLayoutID: UUID?
    @State private var selectedInventoryID: UUID?
    @State private var selectedPlacedID: UUID?
    @State private var message = "Select an inventory item, then tap an empty cell."

    private var currentLayout: FarmLayout? {
        store.layouts.first(where: { $0.id == (activeLayoutID ?? layoutID ?? store.selectedLayout) })
    }
    var body: some View {
        Group {
            if let layout = currentLayout { editor(layout) }
            else { ProgressView().task { activeLayoutID = store.ensureDraftLayout() } }
        }
        .navigationTitle("Farm Editor")
        .onAppear {
            if let layoutID { activeLayoutID = layoutID; store.selectLayout(layoutID) }
            else if let selected = store.selectedLayout { activeLayoutID = selected }
            else { activeLayoutID = store.ensureDraftLayout() }
        }
    }

    private func editor(_ layout: FarmLayout) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(layout.name).font(.title2.bold())
                HStack {
                    Text("Used \(layout.usedCells)/\(layout.totalCells) cells")
                    Spacer()
                    Button("Undo") { store.undo() }.disabled(!store.undoAvailable)
                    Button("Redo") { store.redo() }.disabled(!store.redoAvailable)
                }.font(.caption)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: layout.width), spacing: 3) {
                    ForEach(0..<(layout.width * layout.height), id: \.self) { index in
                        let x = index % layout.width
                        let y = index / layout.width
                        let actualPlaced = layout.items.first(where: { $0.x == x && $0.y == y })
                        let placed = actualPlaced.flatMap { store.isVisible($0) ? $0 : nil }
                        Button {
                            if let actualPlaced, !store.isVisible(actualPlaced) {
                                message = "This cell is occupied by a hidden layer."
                            } else {
                                tapCell(layout: layout, x: x, y: y, placed: placed)
                            }
                        } label: {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(placed == nil ? Color.green.opacity(0.10) : Color.green.opacity(0.55))
                                .overlay {
                                    if let placed { Text(String(placed.inventoryName.prefix(1))).font(.caption2.bold()).foregroundStyle(.primary) }
                                }
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(selectedPlacedID == placed?.id ? Color.orange : Color.clear, lineWidth: 2))
                                .aspectRatio(1, contentMode: .fit)
                        }.buttonStyle(.plain)
                    }
                }
                Text(message).font(.footnote).foregroundStyle(.secondary)
                if let selectedID = selectedPlacedID,
                   let placed = layout.items.first(where: { $0.id == selectedID }) {
                    HStack {
                        Text(placed.inventoryName + (store.isLocked(placed) ? " • Locked" : "")).font(.subheadline)
                        Spacer()
                        Button(role: .destructive) {
                            store.remove(in: layout.id, itemID: placed.id); selectedPlacedID = nil
                        } label: { Label("Remove", systemImage: "trash") }.disabled(store.isLocked(placed))
                    }
                }
                Picker("Place item", selection: $selectedInventoryID) {
                    Text("Choose item").tag(Optional<UUID>.none)
                    ForEach(store.inventory) { item in
                        Text("\(item.name) (\(remaining(item, layout: layout)))")
                            .tag(Optional(item.id))
                    }
                }
                let errors = FarmPlanner.validate(layout, against: store.inventory)
                if errors.isEmpty {
                    Label("Inventory and grid checks passed", systemImage: "checkmark.circle")
                        .font(.caption).foregroundStyle(.green)
                } else {
                    ForEach(errors, id: \.self) { error in Text(error).font(.caption).foregroundStyle(.red) }
                }
                ShareLink(item: layoutCSV(layout)) { Label("Export layout CSV", systemImage: "square.and.arrow.up") }
            }.padding()
        }
    }

    private func remaining(_ item: FarmItem, layout: FarmLayout) -> Int {
        max(0, item.quantity - layout.items.filter { $0.inventoryName == item.name && $0.category == item.category }.count)
    }
    private func tapCell(layout: FarmLayout, x: Int, y: Int, placed: PlacedItem?) {
        if let selectedID = selectedPlacedID {
            if placed == nil {
                let moved = store.move(in: layout.id, itemID: selectedID, toX: x, y: y)
                message = moved ? "Item moved." : "Could not move item."
                selectedPlacedID = nil
            } else {
                selectedPlacedID = placed?.id
                message = "Selected item. Tap an empty cell to move it."
            }
            return
        }
        if let placed {
            selectedPlacedID = placed.id
            message = store.isLocked(placed) ? "This item is in a locked layer." : "Selected \(placed.inventoryName). Tap an empty cell to move it."
            return
        }
        guard let selectedID = selectedInventoryID,
              let item = store.inventory.first(where: { $0.id == selectedID }) else {
            message = "Choose an inventory item first."; return
        }
        let success = store.place(in: layout.id, inventoryItem: item, x: x, y: y)
        message = success ? "Placed \(item.name)." : "No available quantity or cell."
    }
    private func layoutCSV(_ layout: FarmLayout) -> String {
        let rows = layout.items.map { "\($0.inventoryName),\($0.category.rawValue),\($0.x),\($0.y)" }
        return (["item,category,x,y"] + rows).joined(separator: "\n")
    }
}


struct FarmStudioView: View {
    @EnvironmentObject private var store: FarmStore
    @State private var layoutID: UUID?
    @State private var command = ""
    @State private var aiProvider = "auto"
    @State private var aiLoading = false
    @State private var aiExplanation = ""
    @State private var aiGatewayStatus = ""
    @State private var preview: FarmCommandPreview?
    @State private var versionName = "Checkpoint"
    @State private var templateName = "My Template"
    @State private var selectedPlacedID: UUID?
    @State private var selectedDistrict: FarmDistrict = .gardens
    @State private var selectedLayerID: UUID?
    @State private var status = ""

    private var layout: FarmLayout? {
        store.layouts.first(where: { $0.id == (layoutID ?? store.selectedLayout) })
    }

    var body: some View {
        Group {
            if let layout {
                Form {
                    Section("Active blueprint") {
                        Picker("Farm layout", selection: Binding(
                            get: { layout.id },
                            set: { layoutID = $0; store.selectLayout($0); preview = nil }
                        )) {
                            ForEach(store.layouts) { item in
                                Text(item.name).tag(item.id)
                            }
                        }
                        Text("\(layout.items.count) placed items • \(layout.freeCells) free cells")
                            .font(.caption).foregroundStyle(.secondary)
                    }

                    Section("Farm Doctor • structural evaluation") {
                        let report = store.evaluation(for: layout)
                        HStack {
                            score("Inventory", report.inventoryCompliance)
                            score("Space", report.spaceEfficiency)
                            score("Balance", report.categoryBalance)
                            score("Spread", report.distribution)
                        }
                        Text("Structural score: \(report.overall)/100").font(.headline)
                        ForEach(report.issues, id: \.self) { Text("Issue: \($0)").font(.caption).foregroundStyle(.orange) }
                        ForEach(report.suggestions, id: \.self) { Text("Suggestion: \($0)").font(.caption) }
                        Text("This score uses inventory validation, grid occupancy, category entropy and quadrant distribution. It does not claim to measure beauty or real Hay Day pathfinding.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }

                    Section("AI natural-language design command") {
                        Button("Check AI gateway setup") {
                            Task {
                                do {
                                    let health = try await FarmAIClient.health()
                                    aiGatewayStatus = "Gemini: \(health.providers.gemini ? "ready" : "key missing") • Groq: \(health.providers.groq ? "ready" : "key missing")"
                                } catch { aiGatewayStatus = error.localizedDescription }
                            }
                        }
                        if !aiGatewayStatus.isEmpty { Text(aiGatewayStatus).font(.caption).foregroundStyle(.secondary) }
                        TextField("Example: استغل المساحة الفارغة", text: $command, axis: .vertical)
                        Picker("AI provider", selection: $aiProvider) {
                            Text("Automatic fallback").tag("auto")
                            Text("Gemini").tag("gemini")
                            Text("Groq").tag("groq")
                        }
                        Button {
                            Task {
                                aiLoading = true
                                defer { aiLoading = false }
                                do {
                                    let response = try await FarmAIClient.interpret(
                                        command: command,
                                        provider: aiProvider,
                                        inventory: store.inventory,
                                        layout: layout
                                    )
                                    aiExplanation = response.explanation
                                    preview = FarmStudioEngine.preview(aiResponse: response, layout: layout)
                                    status = preview == nil
                                        ? "AI could not map this request to a supported safe edit. Nothing changed."
                                        : "Interpreted by \(response.provider ?? "AI"). Review the preview before applying."
                                } catch {
                                    status = error.localizedDescription
                                }
                            }
                        } label: {
                            if aiLoading { ProgressView().frame(maxWidth: .infinity) }
                            else { Label("Ask AI to interpret", systemImage: "sparkles") }
                        }.disabled(aiLoading || command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Button("Use offline command rules") {
                            preview = FarmStudioEngine.preview(command: command, layout: layout)
                            aiExplanation = ""
                            status = preview == nil ? "Command not recognized. No changes made." : "Offline rule matched. Review before applying."
                        }.disabled(command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || aiLoading)
                        if !aiExplanation.isEmpty { Text(aiExplanation).font(.subheadline) }
                        if let preview {
                            Text(preview.description).font(.subheadline)
                            Text("Affected items: \(preview.affectedCount)").font(.caption).foregroundStyle(.secondary)
                            Button("Apply change") {
                                store.applyCommand(preview, to: layout)
                                self.preview = nil
                                command = ""
                                aiExplanation = ""
                                status = "Change applied. Use Undo in the editor to reverse it."
                            }.disabled(preview.affectedCount == 0)
                            Button("Cancel preview", role: .cancel) { self.preview = nil }
                        }
                        Text("AI proposes only a limited set of edits. The local engine validates inventory and grid rules, and the original layout is unchanged until you apply.")
                            .font(.caption2).foregroundStyle(.secondary)
                        if !status.isEmpty { Text(status).font(.caption).foregroundStyle(.secondary) }
                    }

                    Section("District assignment") {
                        if layout.items.isEmpty {
                            Text("Add items in Farm Editor first.").font(.caption).foregroundStyle(.secondary)
                        } else {
                            Picker("Placed item", selection: $selectedPlacedID) {
                                Text("Choose placed item").tag(Optional<UUID>.none)
                                ForEach(layout.items) { item in
                                    Text("\(item.inventoryName) • (\(item.x),\(item.y))").tag(Optional(item.id))
                                }
                            }
                            Picker("District", selection: $selectedDistrict) {
                                ForEach(FarmDistrict.allCases) { Text($0.rawValue).tag($0) }
                            }
                            Button("Assign selected item to district") {
                                if let id = selectedPlacedID, let item = layout.items.first(where: { $0.id == id }) {
                                    store.assignDistrict(selectedDistrict, item: item)
                                    status = "District assignment saved."
                                }
                            }.disabled(selectedPlacedID == nil)
                            ForEach(FarmDistrict.allCases) { district in
                                let count = layout.items.filter { store.studio.districts[$0.id.uuidString] == district.rawValue }.count
                                if count > 0 { LabeledContent(district.rawValue, value: "\(count) items") }
                            }
                        }
                    }

                    Section("Assign item to layer") {
                        if layout.items.isEmpty {
                            Text("Place an item in the editor first.").font(.caption).foregroundStyle(.secondary)
                        } else {
                            Picker("Placed item", selection: $selectedPlacedID) {
                                Text("Choose placed item").tag(Optional<UUID>.none)
                                ForEach(layout.items) { item in
                                    Text(item.inventoryName).tag(Optional(item.id))
                                }
                            }
                            Picker("Target layer", selection: $selectedLayerID) {
                                Text("Choose layer").tag(Optional<UUID>.none)
                                ForEach(store.studio.layers) { layer in
                                    Text(layer.name + (layer.isLocked ? " (Locked)" : "")).tag(Optional(layer.id))
                                }
                            }
                            Button("Assign item to layer") {
                                if let itemID = selectedPlacedID,
                                   let layerID = selectedLayerID,
                                   let item = layout.items.first(where: { $0.id == itemID }),
                                   let layer = store.studio.layers.first(where: { $0.id == layerID }) {
                                    store.assignLayer(layer, item: item)
                                    status = "Layer assignment saved."
                                }
                            }.disabled(selectedPlacedID == nil || selectedLayerID == nil)
                        }
                    }

                    Section("Professional layers") {
                        ForEach(store.studio.layers) { layer in
                            VStack(alignment: .leading) {
                                Text(layer.name).font(.subheadline)
                                HStack {
                                    Toggle("Visible", isOn: Binding(
                                        get: { layer.isVisible },
                                        set: { store.setLayerVisibility(layer, visible: $0) }
                                    ))
                                    Toggle("Locked", isOn: Binding(
                                        get: { layer.isLocked },
                                        set: { store.setLayerLock(layer, locked: $0) }
                                    ))
                                }
                                .font(.caption)
                            }
                        }
                        Text("Hidden layers disappear from the grid. Locked layers cannot be moved or removed. Layer assignment and visibility are saved locally.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }

                    Section("Versions and templates") {
                        TextField("Version name", text: $versionName)
                        Button("Save version snapshot") { store.saveVersion(for: layout, name: versionName) }
                        TextField("Template name", text: $templateName)
                        Button("Save as template") { store.saveTemplate(from: layout, name: templateName) }
                        if !store.studio.versions.isEmpty {
                            ForEach(store.studio.versions.reversed()) { version in
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(version.name)
                                        Text(version.savedAt.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("Restore") { store.restoreVersion(version); layoutID = version.layout.id }
                                }
                            }
                        }
                        if !store.studio.templates.isEmpty {
                            ForEach(store.studio.templates) { template in
                                HStack {
                                    Text(template.name)
                                    Spacer()
                                    Button("Open copy") {
                                        var copy = template.layout
                                        copy.id = UUID()
                                        copy.name += " Copy"
                                        store.layouts.append(copy)
                                        store.selectLayout(copy.id)
                                        layoutID = copy.id
                                    }
                                }
                            }
                        }
                    }

                    Section("Design progress") {
                        LabeledContent("Design XP", value: "\(store.studio.designXP)")
                        LabeledContent("Recorded edits", value: "\(store.studio.totalEdits)")
                        if store.studio.versions.count >= 1 {
                            Label("First version saved", systemImage: "rosette")
                        }
                        if store.studio.templates.count >= 1 {
                            Label("Template creator", systemImage: "rosette")
                        }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "square.grid.3x3").font(.largeTitle)
                    Text("No farm layout").font(.headline)
                    Text("Generate a layout or open the Farm Editor first.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Advanced Studio")
        .onAppear {
            if layoutID == nil { layoutID = store.selectedLayout ?? store.layouts.first?.id }
        }
    }

    private func score(_ title: String, _ value: Int) -> some View {
        VStack {
            Text("\(value)").font(.headline.monospacedDigit())
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity)
    }
}
