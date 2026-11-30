import Foundation

enum FarmStudioEngine {
    static func preview(aiResponse: FarmAICommandResponse, layout: FarmLayout) -> FarmCommandPreview? {
        switch aiResponse.action {
        case .removeCategory:
            guard let category = aiResponse.category else { return nil }
            let count = layout.items.filter { $0.category == category }.count
            guard count > 0 else { return nil }
            return FarmCommandPreview(description: aiResponse.explanation, affectedCount: count, action: .removeCategory(category))
        case .moveCategory:
            guard let category = aiResponse.category else { return nil }
            let count = layout.items.filter { $0.category == category }.count
            guard count > 0 else { return nil }
            return FarmCommandPreview(description: aiResponse.explanation, affectedCount: count, action: .moveCategory(category, x: 0, y: 0))
        case .symmetry:
            guard !layout.items.isEmpty else { return nil }
            return FarmCommandPreview(description: aiResponse.explanation, affectedCount: layout.items.count, action: .arrangeSymmetrically)
        case .compact:
            guard !layout.items.isEmpty else { return nil }
            return FarmCommandPreview(description: aiResponse.explanation, affectedCount: layout.items.count, action: .compact)
        case .unsupported:
            return nil
        }
    }

    static func evaluate(_ layout: FarmLayout, inventory: [FarmItem]) -> FarmEvaluation {
        let errors = FarmPlanner.validate(layout, against: inventory)
        let used = layout.items.count
        let capacity = max(1, layout.width * layout.height)
        let utilization = Double(used) / Double(capacity)
        let space = Int(max(0, min(100, 100 - abs(utilization - 0.60) * 125)))

        let categoryCounts = Dictionary(grouping: layout.items, by: \.category).mapValues { $0.count }
        let total = Double(max(1, used))
        let entropy = categoryCounts.values.reduce(0.0) { partial, count in
            let p = Double(count) / total
            return partial - p * log(p)
        }
        let maxEntropy = log(Double(max(1, FarmCategory.allCases.count)))
        let balance = used == 0 ? 0 : Int(max(0, min(100, entropy / maxEntropy * 100)))

        var quadrants = [0, 0, 0, 0]
        for item in layout.items {
            let right = item.x >= layout.width / 2
            let bottom = item.y >= layout.height / 2
            let index = (bottom ? 2 : 0) + (right ? 1 : 0)
            quadrants[index] += 1
        }
        let mean = Double(used) / 4.0
        let variance = quadrants.reduce(0.0) { $0 + pow(Double($1) - mean, 2) } / 4.0
        let spread = used == 0 ? 0 : Int(max(0, min(100, 100 - sqrt(variance) * 12)))

        let compliance = errors.isEmpty ? 100 : max(0, 100 - errors.count * 20)
        var issues = errors
        if utilization > 0.9 { issues.append("Grid is over 90% occupied; little room remains for changes.") }
        if used > 0 && categoryCounts.count == 1 { issues.append("Only one item category is present in this layout.") }
        if used == 0 { issues.append("The layout is empty, so structural evaluation is limited.") }

        var suggestions: [String] = []
        if utilization > 0.9 { suggestions.append("Remove or relocate some items to create open paths and editing space.") }
        if balance < 35 && used > 0 { suggestions.append("Consider mixing confirmed categories if that matches your preferred style.") }
        if spread < 50 && used > 4 { suggestions.append("Consider distributing the existing items across more grid quadrants.") }
        if !errors.isEmpty { suggestions.append("Resolve inventory and grid validation errors before implementation.") }
        if suggestions.isEmpty { suggestions.append("No structural issue detected by the available measurable checks.") }

        return FarmEvaluation(inventoryCompliance: compliance, spaceEfficiency: space,
                              categoryBalance: balance, distribution: spread,
                              issues: issues, suggestions: suggestions)
    }

    static func preview(command: String, layout: FarmLayout) -> FarmCommandPreview? {
        let text = command.lowercased()
        if text.contains("سور") || text.contains("fence") {
            let count = layout.items.filter { $0.category == .path }.count
            return FarmCommandPreview(description: "Remove all Paths & fences items from this layout", affectedCount: count, action: .removeCategory(.path))
        }
        if text.contains("متناظر") || text.contains("symmetr") {
            return FarmCommandPreview(description: "Mirror item positions horizontally around the grid centre", affectedCount: layout.items.count, action: .arrangeSymmetrically)
        }
        if text.contains("المساحة") || text.contains("compact") || text.contains("استغل") {
            return FarmCommandPreview(description: "Pack existing items into consecutive cells without changing their identities or quantities", affectedCount: layout.items.count, action: .compact)
        }
        let category: FarmCategory?
        if text.contains("شجر") || text.contains("tree") { category = .tree }
        else if text.contains("زهور") || text.contains("حديق") || text.contains("garden") { category = .decoration }
        else if text.contains("حيوان") || text.contains("animal") { category = .animal }
        else if text.contains("مبنى") || text.contains("مصنع") || text.contains("building") { category = .building }
        else { category = nil }
        if let category {
            let count = layout.items.filter { $0.category == category }.count
            return FarmCommandPreview(description: "Move (category.rawValue) items to the upper-left planning zone", affectedCount: count, action: .moveCategory(category, x: 0, y: 0))
        }
        return nil
    }

    static func apply(_ preview: FarmCommandPreview, to source: FarmLayout) -> FarmLayout {
        var result = source
        switch preview.action {
        case .removeCategory(let category):
            result.items.removeAll { $0.category == category }
        case .arrangeSymmetrically:
            var occupied = Set<String>()
            for index in result.items.indices {
                let item = result.items[index]
                let targetX = result.width - 1 - item.x
                let key = "\(targetX),\(item.y)"
                if !occupied.contains(key) {
                    result.items[index].x = targetX
                    occupied.insert(key)
                }
            }
            result.items = resolveOverlaps(result.items, width: result.width, height: result.height)
        case .compact:
            result.items.sort {
                if $0.category.rawValue == $1.category.rawValue { return $0.inventoryName < $1.inventoryName }
                return $0.category.rawValue < $1.category.rawValue
            }
            for index in result.items.indices {
                result.items[index].x = index % result.width
                result.items[index].y = index / result.width
            }
        case .moveCategory(let category, let startX, let startY):
            let moving = result.items.filter { $0.category == category }
            let fixed = result.items.filter { $0.category != category }
            var occupied = Set(fixed.map { "\($0.x),\($0.y)" })
            var replacements: [PlacedItem] = []
            for var item in moving {
                if let slot = firstFree(width: result.width, height: result.height, occupied: occupied,
                                        startX: startX, startY: startY) {
                    item.x = slot % result.width; item.y = slot / result.width
                    occupied.insert("\(item.x),\(item.y)")
                    replacements.append(item)
                } else { replacements.append(item) }
            }
            result.items = fixed + replacements
        }
        result.name += " (Edited)"
        return result
    }

    private static func resolveOverlaps(_ items: [PlacedItem], width: Int, height: Int) -> [PlacedItem] {
        var occupied = Set<String>()
        var output: [PlacedItem] = []
        for var item in items {
            if let slot = firstFree(width: width, height: height, occupied: occupied, startX: item.x, startY: item.y) {
                item.x = slot % width; item.y = slot / width
                occupied.insert("\(item.x),\(item.y)")
                output.append(item)
            }
        }
        return output
    }

    private static func firstFree(width: Int, height: Int, occupied: Set<String>, startX: Int, startY: Int) -> Int? {
        guard width > 0, height > 0 else { return nil }
        let start = min(height * width - 1, max(0, startY) * width + max(0, startX))
        for offset in 0..<(width * height) {
            let index = (start + offset) % (width * height)
            if !occupied.contains("\(index % width),\(index / width)") { return index }
        }
        return nil
    }
}
