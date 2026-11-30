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


enum FarmDistrict: String, CaseIterable, Codable, Identifiable {
    case animals = "Animal Area"
    case production = "Production Area"
    case trees = "Orchard"
    case crops = "Crop Fields"
    case visitors = "Visitor Area"
    case homes = "Homes"
    case gardens = "Gardens"
    case water = "Water Garden"
    case seasonal = "Seasonal Decor"
    case storage = "Storage"
    case entrance = "Main Entrance"
    case rest = "Rest Area"
    var id: String { rawValue }
}

struct FarmLayer: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var isVisible = true
    var isLocked = false
}

struct FarmVersion: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var savedAt = Date()
    var layout: FarmLayout
}

struct FarmTemplate: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var layout: FarmLayout
}

struct FarmDesignPreferences: Codable, Equatable {
    var preferredStyle = "Nature"
    var preferredDensity = "Balanced"
    var favoriteCategories: [FarmCategory] = []
    var avoidFences = false
    var symmetric = false
}

struct FarmStudioState: Codable, Equatable {
    var layers: [FarmLayer] = [
        FarmLayer(name: "Buildings"),
        FarmLayer(name: "Trees and Gardens"),
        FarmLayer(name: "Paths and Decorations")
    ]
    var districts: [String: String] = [:]
    var layerAssignments: [String: String] = [:]
    var versions: [FarmVersion] = []
    var templates: [FarmTemplate] = []
    var preferences = FarmDesignPreferences()
    var completedChallenges: [String] = []
    var totalEdits = 0
    var designXP = 0
}

struct FarmEvaluation: Equatable {
    var inventoryCompliance: Int
    var spaceEfficiency: Int
    var categoryBalance: Int
    var distribution: Int
    var issues: [String]
    var suggestions: [String]
    var overall: Int {
        (inventoryCompliance + spaceEfficiency + categoryBalance + distribution) / 4
    }
}

enum FarmCommandAction: Equatable {
    case removeCategory(FarmCategory)
    case arrangeSymmetrically
    case compact
    case moveCategory(FarmCategory, x: Int, y: Int)
}

struct FarmCommandPreview: Equatable {
    var description: String
    var affectedCount: Int
    var action: FarmCommandAction
}
