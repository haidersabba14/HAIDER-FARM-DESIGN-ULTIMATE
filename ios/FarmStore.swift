import SwiftUI

@MainActor
final class FarmStore: ObservableObject {
    @Published var playerName = UserDefaults.standard.string(forKey: "playerName") ?? ""
    @Published var level = UserDefaults.standard.integer(forKey: "level")
    @Published var inventory: [FarmItem] = [] { didSet { saveInventory() } }
    @Published var layouts: [FarmLayout] = [] { didSet { saveLayouts() } }
    @Published var darkMode = false
    @Published var selectedLayout: UUID?
    @Published var studio = FarmStudioState() { didSet { saveStudio() } }
    @Published private(set) var undoAvailable = false
    @Published private(set) var redoAvailable = false

    private let inventoryKey = "farmInventory.v2"
    private let layoutsKey = "farmLayouts.v2"
    private let studioKey = "farmStudio.v1"
    private var undoStack: [FarmLayout] = []
    private var redoStack: [FarmLayout] = []

    init() {
        if let data = UserDefaults.standard.data(forKey: inventoryKey),
           let value = try? JSONDecoder().decode([FarmItem].self, from: data) { inventory = value }
        else if let data = UserDefaults.standard.data(forKey: "farmInventory.v1"),
                let value = try? JSONDecoder().decode([FarmItem].self, from: data) { inventory = value }
        if let data = UserDefaults.standard.data(forKey: layoutsKey),
           let value = try? JSONDecoder().decode([FarmLayout].self, from: data) { layouts = value }
        if let data = UserDefaults.standard.data(forKey: studioKey),
           let value = try? JSONDecoder().decode(FarmStudioState.self, from: data) { studio = value }
    }

    func configure(name: String, level: Int) {
        playerName = name; self.level = level
        UserDefaults.standard.set(name, forKey: "playerName")
        UserDefaults.standard.set(level, forKey: "level")
    }

    func addItem(name: String, category: FarmCategory, quantity: Int) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, quantity > 0 else { return }
        if let index = inventory.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(clean) == .orderedSame && $0.category == category }) {
            inventory[index].quantity += quantity
        } else { inventory.append(FarmItem(name: clean, category: category, quantity: quantity)) }
    }

    func setQuantity(for item: FarmItem, to quantity: Int) {
        guard let index = inventory.firstIndex(where: { $0.id == item.id }) else { return }
        inventory[index].quantity = max(0, quantity)
        if inventory[index].quantity == 0 { inventory.remove(at: index) }
    }
    func changeQuantity(for item: FarmItem, by amount: Int) { setQuantity(for: item, to: item.quantity + amount) }

    func generateLayouts(width: Int = 12, height: Int = 12) {
        let generated = FarmPlanner.generate(inventory: inventory, width: width, height: height)
        guard !generated.isEmpty else { return }
        layouts.append(contentsOf: generated)
        selectedLayout = generated.first?.id
    }

    func ensureDraftLayout() -> UUID {
        if let selectedLayout, layouts.contains(where: { $0.id == selectedLayout }) { return selectedLayout }
        let draft = FarmLayout(name: "My Farm Draft", style: "Custom", width: 12, height: 12, items: [])
        layouts.append(draft); selectedLayout = draft.id
        return draft.id
    }
    func selectLayout(_ id: UUID) { selectedLayout = id }

    func place(in layoutID: UUID, inventoryItem: FarmItem, x: Int, y: Int) -> Bool {
        guard inventoryItem.quantity > 0,
              let index = layouts.firstIndex(where: { $0.id == layoutID }),
              (0..<layouts[index].width).contains(x), (0..<layouts[index].height).contains(y),
              !layouts[index].items.contains(where: { $0.x == x && $0.y == y }) else { return false }
        let used = layouts[index].items.filter { $0.inventoryName == inventoryItem.name && $0.category == inventoryItem.category }.count
        guard used < inventoryItem.quantity else { return false }
        checkpoint(layouts[index])
        layouts[index].items.append(PlacedItem(inventoryName: inventoryItem.name, category: inventoryItem.category, x: x, y: y))
        return true
    }

    func move(in layoutID: UUID, itemID: UUID, toX x: Int, y: Int) -> Bool {
        guard let existingLayout = layouts.first(where: { $0.id == layoutID }),
              let movingItem = existingLayout.items.first(where: { $0.id == itemID }),
              !isLocked(movingItem) else { return false }
        guard let index = layouts.firstIndex(where: { $0.id == layoutID }),
              (0..<layouts[index].width).contains(x), (0..<layouts[index].height).contains(y),
              !layouts[index].items.contains(where: { $0.x == x && $0.y == y }),
              let itemIndex = layouts[index].items.firstIndex(where: { $0.id == itemID }) else { return false }
        checkpoint(layouts[index])
        layouts[index].items[itemIndex].x = x; layouts[index].items[itemIndex].y = y
        return true
    }

    func remove(in layoutID: UUID, itemID: UUID) {
        guard let existingLayout = layouts.first(where: { $0.id == layoutID }),
              let removingItem = existingLayout.items.first(where: { $0.id == itemID }),
              !isLocked(removingItem) else { return }
        guard let index = layouts.firstIndex(where: { $0.id == layoutID }),
              layouts[index].items.contains(where: { $0.id == itemID }) else { return }
        checkpoint(layouts[index])
        layouts[index].items.removeAll { $0.id == itemID }
    }

    func undo() {
        guard let previous = undoStack.popLast(),
              let index = layouts.firstIndex(where: { $0.id == previous.id }) else { return }
        redoStack.append(layouts[index]); layouts[index] = previous; updateHistoryFlags()
    }
    func redo() {
        guard let next = redoStack.popLast(),
              let index = layouts.firstIndex(where: { $0.id == next.id }) else { return }
        undoStack.append(layouts[index]); layouts[index] = next; updateHistoryFlags()
    }
    func validation(for layout: FarmLayout) -> [String] { FarmPlanner.validate(layout, against: inventory) }

    func exportInventoryCSV() -> String {
        (["name,category,quantity"] + inventory.map { "\($0.name),\($0.category.rawValue),\($0.quantity)" }).joined(separator: "\n")
    }
    private func checkpoint(_ layout: FarmLayout) {
        undoStack.append(layout)
        if undoStack.count > 50 { undoStack.removeFirst() }
        redoStack.removeAll(); updateHistoryFlags()
    }
    private func updateHistoryFlags() { undoAvailable = !undoStack.isEmpty; redoAvailable = !redoStack.isEmpty }

    func saveVersion(for layout: FarmLayout, name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        studio.versions.append(FarmVersion(name: clean, layout: layout))
        studio.designXP += 5
    }

    func restoreVersion(_ version: FarmVersion) {
        if let index = layouts.firstIndex(where: { $0.id == version.layout.id }) {
            checkpoint(layouts[index])
            layouts[index] = version.layout
        } else { layouts.append(version.layout) }
        selectedLayout = version.layout.id
    }

    func saveTemplate(from layout: FarmLayout, name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        studio.templates.append(FarmTemplate(name: clean, layout: layout))
    }

    func createLayer(name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        studio.layers.append(FarmLayer(name: clean))
    }

    func setLayerVisibility(_ layer: FarmLayer, visible: Bool) {
        guard let index = studio.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        studio.layers[index].isVisible = visible
    }

    func setLayerLock(_ layer: FarmLayer, locked: Bool) {
        guard let index = studio.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        studio.layers[index].isLocked = locked
    }

    func assignDistrict(_ district: FarmDistrict, item: PlacedItem) {
        studio.districts[item.id.uuidString] = district.rawValue
        studio.totalEdits += 1
    }

    func assignLayer(_ layer: FarmLayer, item: PlacedItem) {
        guard !layer.isLocked else { return }
        studio.layerAssignments[item.id.uuidString] = layer.id.uuidString
    }

    func layer(for item: PlacedItem) -> FarmLayer? {
        if let assignedID = studio.layerAssignments[item.id.uuidString],
           let assigned = studio.layers.first(where: { $0.id.uuidString == assignedID }) { return assigned }
        let preferredName: String
        switch item.category {
        case .building, .animal: preferredName = "Buildings"
        case .tree, .decoration: preferredName = "Trees and Gardens"
        case .path: preferredName = "Paths and Decorations"
        }
        return studio.layers.first(where: { $0.name == preferredName }) ?? studio.layers.first
    }

    func isVisible(_ item: PlacedItem) -> Bool { layer(for: item)?.isVisible ?? true }
    func isLocked(_ item: PlacedItem) -> Bool { layer(for: item)?.isLocked ?? false }

    func updatePreferences(_ preferences: FarmDesignPreferences) {
        studio.preferences = preferences
    }

    func applyCommand(_ preview: FarmCommandPreview, to layout: FarmLayout) {
        guard let index = layouts.firstIndex(where: { $0.id == layout.id }) else { return }
        let updated = FarmStudioEngine.apply(preview, to: layout)
        guard FarmPlanner.validate(updated, against: inventory).isEmpty else { return }
        checkpoint(layouts[index])
        layouts[index] = updated
        studio.totalEdits += 1
        studio.designXP += 2
    }

    func evaluation(for layout: FarmLayout) -> FarmEvaluation {
        FarmStudioEngine.evaluate(layout, inventory: inventory)
    }

    func completeChallenge(_ identifier: String) {
        guard !studio.completedChallenges.contains(identifier) else { return }
        studio.completedChallenges.append(identifier)
        studio.designXP += 10
    }

    private func saveStudio() {\n        if let data = try? JSONEncoder().encode(studio) { UserDefaults.standard.set(data, forKey: studioKey) }\n    }\n    private func saveInventory() {
        if let data = try? JSONEncoder().encode(inventory) { UserDefaults.standard.set(data, forKey: inventoryKey) }
    }
    private func saveLayouts() {
        if let data = try? JSONEncoder().encode(layouts) { UserDefaults.standard.set(data, forKey: layoutsKey) }
    }
}
