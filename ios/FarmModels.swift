import Foundation

enum FarmCategory: String, CaseIterable, Identifiable, Codable {
    case decoration = "Decorations"
    case tree = "Trees & bushes"
    case path = "Paths & fences"
    case building = "Buildings"
    case animal = "Animals"
    var id: String { rawValue }
}

struct FarmItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var category: FarmCategory
    var quantity: Int
}

struct PlacedItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var inventoryName: String
    var category: FarmCategory
    var x: Int
    var y: Int
}

struct FarmLayout: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var style: String
    var width: Int
    var height: Int
    var items: [PlacedItem]
    var createdAt = Date()

    var usedCells: Int { items.count }
    var totalCells: Int { width * height }
    var freeCells: Int { max(0, totalCells - usedCells) }
}

struct ScanCandidate: Identifiable, Equatable {
    var id = UUID()
    var text: String
    var confidence: Double
    var confirmed = false
}
