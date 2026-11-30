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
                NavigationLink { FarmEditorView() } label: { actionCard("Farm Editor", detail: "Place, move, remove and undo grid edits", icon: "square.grid.3x3") }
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
                        let placed = layout.items.first(where: { $0.x == x && $0.y == y })
                        Button { tapCell(layout: layout, x: x, y: y, placed: placed) } label: {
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
                        Text(placed.inventoryName).font(.subheadline)
                        Spacer()
                        Button(role: .destructive) {
                            store.remove(in: layout.id, itemID: placed.id); selectedPlacedID = nil
                        } label: { Label("Remove", systemImage: "trash") }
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
            message = "Selected \(placed.inventoryName). Tap an empty cell to move it."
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
