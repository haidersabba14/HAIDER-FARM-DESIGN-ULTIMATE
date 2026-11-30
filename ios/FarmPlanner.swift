import Foundation

/// Offline deterministic planner. It uses only items entered and confirmed by the player.
/// Coordinates are planning-grid coordinates, not guaranteed in-game coordinates.
enum FarmPlanner {
    static func generate(inventory: [FarmItem], width: Int = 12, height: Int = 12) -> [FarmLayout] {
        guard width > 0, height > 0 else { return [] }
        let valid = inventory.filter { $0.quantity > 0 && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { lhs, rhs in
                lhs.category == rhs.category ? lhs.name < rhs.name : lhs.category.rawValue < rhs.category.rawValue
            }
        let patterns = [("Royal Garden", "Royal"), ("Nature Retreat", "Nature"), ("Organized Farm", "Organized")]
        return patterns.map { pair in
            let (name, style) = pair
            var placements: [PlacedItem] = []
            var occupied = Set<Int>()
            let capacity = width * height
            for item in valid {
                for ordinal in 0..<min(item.quantity, capacity) {
                    guard placements.count < capacity else { break }
                    guard let index = nextFreeSlot(ordinal: ordinal, category: item.category, style: style,
                                                    width: width, height: height, occupied: occupied) else { break }
                    occupied.insert(index)
                    placements.append(PlacedItem(inventoryName: item.name, category: item.category,
                                                 x: index % width, y: index / width))
                }
            }
            return FarmLayout(name: name, style: style, width: width, height: height, items: placements)
        }
    }

    private static func nextFreeSlot(ordinal: Int, category: FarmCategory, style: String,
                                     width: Int, height: Int, occupied: Set<Int>) -> Int? {
        let total = width * height
        guard total > 0 else { return nil }
        let start = min(ordinal, total - 1)
        for offset in 0..<total {
            let linear = (start + offset) % total
            let x = linear % width
            let y = linear / width
            let preferred: Bool
            switch style {
            case "Nature": preferred = category == .tree || category == .decoration ? (x + y).isMultiple(of: 2) : true
            case "Royal": preferred = category == .building ? x % 3 == 1 : true
            default: preferred = category == .path || category == .building ? x % 2 == 0 : true
            }
            if preferred && !occupied.contains(linear) { return linear }
        }
        return (0..<total).first { !occupied.contains($0) }
    }

    static func validate(_ layout: FarmLayout, against inventory: [FarmItem]) -> [String] {
        var errors: [String] = []
        guard layout.width > 0, layout.height > 0 else { return ["Invalid grid dimensions"] }
        var coordinates = Set<String>()
        for item in layout.items {
            guard (0..<layout.width).contains(item.x), (0..<layout.height).contains(item.y) else {
                errors.append("Out-of-bounds item: \(item.inventoryName)")
                continue
            }
            let key = "\(item.x),\(item.y)"
            if !coordinates.insert(key).inserted { errors.append("Overlapping items at \(key)") }
        }
        let counts = Dictionary(grouping: layout.items, by: { "\($0.category.rawValue)|\($0.inventoryName)" }).mapValues { $0.count }
        for (key, used) in counts {
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2,
                  let category = FarmCategory(rawValue: parts[0]) else { continue }
            let name = parts[1]
            let available = inventory.first(where: { $0.name == name && $0.category == category })?.quantity ?? 0
            if used > available { errors.append("\(name): uses \(used), inventory has \(available)") }
        }
        if layout.items.count > layout.width * layout.height { errors.append("Layout exceeds grid capacity") }
        return errors
    }
}
