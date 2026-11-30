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
    var name: String
    var x: Int
    var y: Int
}

struct FarmLayout: Identifiable, Codable {
    var id = UUID()
    var name: String
    var style: String
    var width: Int
    var height: Int
    var items: [PlacedItem]
    var createdAt = Date()
}