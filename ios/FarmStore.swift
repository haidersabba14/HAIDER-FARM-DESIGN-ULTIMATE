import SwiftUI

@MainActor
final class FarmStore: ObservableObject {
    @Published var playerName = UserDefaults.standard.string(forKey: "playerName") ?? ""
    @Published var level = UserDefaults.standard.integer(forKey: "level")
    @Published var inventory: [FarmItem] = [] { didSet { save() } }
    @Published var layouts: [FarmLayout] = [] { didSet { save() } }
    @Published var darkMode = false
    @Published var selectedLayout: UUID?

    private let inventoryKey = "farmInventory.v1"
    private let layoutsKey = "farmLayouts.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: inventoryKey),
           let value = try? JSONDecoder().decode([FarmItem].self, from: data) { inventory = value }
        if let data = UserDefaults.standard.data(forKey: layoutsKey),
           let value = try? JSONDecoder().decode([FarmLayout].self, from: data) { layouts = value }
    }

    func configure(name: String, level: Int) {
        playerName = name
        self.level = level
        UserDefaults.standard.set(name, forKey: "playerName")
        UserDefaults.standard.set(level, forKey: "level")
    }

    func addItem(name: String, category: FarmCategory, quantity: Int) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty, quantity > 0 else { return }
        if let index = inventory.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame && $0.category == category }) {
            inventory[index].quantity += quantity
        } else {
            inventory.append(FarmItem(name: name, category: category, quantity: quantity))
        }
    }

    func changeQuantity(for item: FarmItem, by amount: Int) {
        guard let index = inventory.firstIndex(where: { $0.id == item.id }) else { return }
        inventory[index].quantity = max(0, inventory[index].quantity + amount)
        if inventory[index].quantity == 0 { inventory.remove(at: index) }
    }

    func generateLayouts(width: Int = 12, height: Int = 12) {
        let available = inventory.filter { $0.quantity > 0 }
        let styles = [("Royal Garden", "Royal"), ("Nature Retreat", "Nature"), ("Organized Farm", "Organized")]
        for (title, style) in styles {
            var placements: [PlacedItem] = []
            var cursor = 0
            for item in available {
                for _ in 0..<min(item.quantity, width * height) {
                    guard cursor < width * height else { break }
                    let x = cursor % width
                    let row = cursor / width
                    let y = style == "Nature" ? (row + (x % 2)) % height : row
                    placements.append(PlacedItem(name: item.name, x: x, y: y))
                    cursor += 1
                }
            }
            layouts.append(FarmLayout(name: title, style: style, width: width, height: height, items: placements))
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(inventory) { UserDefaults.standard.set(data, forKey: inventoryKey) }
        if let data = try? JSONEncoder().encode(layouts) { UserDefaults.standard.set(data, forKey: layoutsKey) }
    }
}