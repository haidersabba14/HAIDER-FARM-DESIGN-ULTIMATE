import SwiftUI
import PhotosUI
import Vision
import UIKit

struct RootView: View {
    @EnvironmentObject private var store: FarmStore
    @State private var showSetup = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var scanText = ""

    var body: some View {
        NavigationStack {
            Group {
                if store.playerName.isEmpty {
                    SetupView()
                } else {
                    dashboard
                }
            }
            .navigationTitle("Haider Farm Design")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { store.darkMode.toggle() } label: { Image(systemName: store.darkMode ? "sun.max" : "moon") }
                }
            }
        }
        .tint(Color(red: 0.20, green: 0.48, blue: 0.30))
    }

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Welcome, \(store.playerName)").font(.largeTitle.bold())
                    Text("Level \(store.level) • Your farm, planned your way").foregroundStyle(.secondary)
                }
                HStack {
                    stat("Inventory", value: "\(store.inventory.count)")
                    stat("Saved layouts", value: "\(store.layouts.count)")
                }
                NavigationLink { InventoryView() } label: { actionCard("My Inventory", detail: "Add and manage your real decorations", icon: "shippingbox") }
                NavigationLink { ScannerView() } label: { actionCard("Scan Inventory", detail: "Import a screenshot and review detected text", icon: "camera") }
                NavigationLink { LayoutsView() } label: { actionCard("AI Farm Designer", detail: "Generate three layouts from your inventory", icon: "sparkles") }
                NavigationLink { FarmEditorView() } label: { actionCard("Farm Editor", detail: "Move and arrange your farm items", icon: "square.grid.3x3") }
                Text("Independent fan-made planning tool. Not affiliated with Supercell.").font(.footnote).foregroundStyle(.secondary)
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
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }.padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct SetupView: View {
    @EnvironmentObject private var store: FarmStore
    @State private var name = ""
    @State private var level = 10.0
    var body: some View {
        Form {
            Section("Welcome to your farm planner") {
                TextField("Player name", text: $name)
                HStack { Text("Hay Day level"); Spacer(); Text("\(Int(level))") }
                Slider(value: $level, in: 1...150, step: 1)
                Button("Create my farm workspace") { store.configure(name: name.trimmingCharacters(in: .whitespaces), level: Int(level)) }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Section { Text("Your data is stored on this device. No game account connection is used.") }
        }
    }
}

struct InventoryView: View {
    @EnvironmentObject private var store: FarmStore
    @State private var name = ""
    @State private var category: FarmCategory = .decoration
    @State private var quantity = 1.0
    var body: some View {
        List {
            Section("Add an item") {
                TextField("Item name", text: $name)
                Picker("Category", selection: $category) { ForEach(FarmCategory.allCases) { Text($0.rawValue).tag($0) } }
                Stepper("Quantity: \(Int(quantity))", value: $quantity, in: 1...999)
                Button("Add to inventory") { store.addItem(name: name, category: category, quantity: Int(quantity)); name = "" }
            }
            Section("My items") {
                ForEach(store.inventory) { item in
                    HStack {
                        VStack(alignment: .leading) { Text(item.name); Text(item.category.rawValue).font(.caption).foregroundStyle(.secondary) }
                        Spacer()
                        Button { store.changeQuantity(for: item, by: -1) } label: { Image(systemName: "minus.circle") }
                        Text("\(item.quantity)").monospacedDigit()
                        Button { store.changeQuantity(for: item, by: 1) } label: { Image(systemName: "plus.circle") }
                    }
                }.onDelete { offsets in offsets.map { store.inventory[$0] }.forEach { item in store.changeQuantity(for: item, by: -item.quantity) } }
            }
        }.navigationTitle("My Inventory")
    }
}

struct ScannerView: View {
    @State private var photo: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var recognized = "Choose a screenshot. Text recognition is a helper only; confirm every inventory item manually."
    var body: some View {
        Form {
            PhotosPicker(selection: $photo, matching: .images) { Label("Choose farm or inventory screenshot", systemImage: "photo") }
                .onChange(of: photo) { _, item in Task { if let data = try? await item?.loadTransferable(type: Data.self), let ui = UIImage(data: data) { image = ui; recognize(ui) } } }
            if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240) }
            Section("Vision text recognition") { Text(recognized).font(.callout) }
            Text("This version does not claim to identify Hay Day decorations or count them automatically. Add confirmed items in My Inventory.")
                .font(.footnote).foregroundStyle(.secondary)
        }.navigationTitle("Inventory Scanner")
    }
    private func recognize(_ image: UIImage) {
        guard let cg = image.cgImage else { recognized = "Could not read this image."; return }
        let request = VNRecognizeTextRequest { request, error in
            let lines = (request.results as? [VNRecognizedTextObservation])?.compactMap { $0.topCandidates(1).first?.string } ?? []
            DispatchQueue.main.async { recognized = error == nil && !lines.isEmpty ? lines.joined(separator: "\n") : "No readable text found. Please review the image manually." }
        }
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        DispatchQueue.global(qos: .userInitiated).async { try? VNImageRequestHandler(cgImage: cg).perform([request]) }
    }
}

struct LayoutsView: View {
    @EnvironmentObject private var store: FarmStore
    var body: some View {
        List {
            Button("Generate three layouts from my inventory") { store.generateLayouts() }
            ForEach(store.layouts) { layout in
                NavigationLink { FarmEditorView(layoutID: layout.id) } label: {
                    VStack(alignment: .leading) { Text(layout.name).font(.headline); Text("\(layout.items.count) placed items • \(layout.style)").font(.caption).foregroundStyle(.secondary) }
                }
            }
        }.navigationTitle("Farm Designer")
    }
}

struct FarmEditorView: View {
    @EnvironmentObject private var store: FarmStore
    var layoutID: UUID? = nil
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 12)
    var body: some View {
        let layout = store.layouts.first(where: { $0.id == layoutID }) ?? store.layouts.last
        ScrollView {
            VStack(alignment: .leading) {
                Text(layout?.name ?? "Empty farm grid").font(.title2.bold())
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(0..<144, id: \.self) { index in
                        let item = layout?.items.first(where: { $0.x == index % 12 && $0.y == index / 12 })
                        RoundedRectangle(cornerRadius: 4)
                            .fill(item == nil ? Color.green.opacity(0.10) : Color.green.opacity(0.55))
                            .overlay { if let item { Text(String(item.name.prefix(1))).font(.caption2.bold()) } }
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
                Text("Grid preview • Draft layout • 12 × 12 planning area").font(.footnote).foregroundStyle(.secondary)
            }.padding()
        }.navigationTitle("Farm Editor")
    }
}