import XCTest
@testable import HAIDERFarmDesign

final class FarmStudioEngineTests: XCTestCase {
    private func sampleInventory() -> [FarmItem] {
        [
            FarmItem(name: "Oak", category: .tree, quantity: 2),
            FarmItem(name: "Fence", category: .path, quantity: 1),
            FarmItem(name: "Barn", category: .building, quantity: 1)
        ]
    }

    func testPlannerNeverExceedsInventoryOrGrid() {
        let inventory = sampleInventory()
        let layouts = FarmPlanner.generate(inventory: inventory, width: 3, height: 3)
        XCTAssertEqual(layouts.count, 3)
        for layout in layouts {
            XCTAssertTrue(FarmPlanner.validate(layout, against: inventory).isEmpty)
            XCTAssertLessThanOrEqual(layout.items.count, 9)
        }
    }

    func testValidationDetectsOutOfBoundsAndOverlappingCells() {
        let inventory = sampleInventory()
        let layout = FarmLayout(name: "Broken", style: "Test", width: 2, height: 2, items: [
            PlacedItem(inventoryName: "Oak", category: .tree, x: 0, y: 0),
            PlacedItem(inventoryName: "Fence", category: .path, x: 0, y: 0),
            PlacedItem(inventoryName: "Barn", category: .building, x: 5, y: 0)
        ])
        let errors = FarmPlanner.validate(layout, against: inventory)
        XCTAssertTrue(errors.contains { $0.contains("Overlapping") })
        XCTAssertTrue(errors.contains { $0.contains("Out-of-bounds") })
    }

    func testCommandPreviewDoesNotMutateOriginalAndRemovesOnlyRequestedCategory() {
        let layout = FarmLayout(name: "Test", style: "Nature", width: 4, height: 4, items: [
            PlacedItem(inventoryName: "Oak", category: .tree, x: 0, y: 0),
            PlacedItem(inventoryName: "Fence", category: .path, x: 1, y: 0)
        ])
        let preview = FarmStudioEngine.preview(command: "أزل الأسوار", layout: layout)
        XCTAssertNotNil(preview)
        XCTAssertEqual(layout.items.count, 2)
        let updated = FarmStudioEngine.apply(preview!, to: layout)
        XCTAssertEqual(updated.items.count, 1)
        XCTAssertEqual(updated.items.first?.category, .tree)
    }

    func testCompactPreservesItemIdentityAndUsesUniqueCells() {
        let layout = FarmLayout(name: "Test", style: "Nature", width: 4, height: 4, items: [
            PlacedItem(inventoryName: "Oak", category: .tree, x: 3, y: 3),
            PlacedItem(inventoryName: "Barn", category: .building, x: 0, y: 3)
        ])
        let preview = FarmCommandPreview(description: "compact", affectedCount: 2, action: .compact)
        let compacted = FarmStudioEngine.apply(preview, to: layout)
        XCTAssertEqual(Set(compacted.items.map { $0.inventoryName }), Set(["Oak", "Barn"]))
        XCTAssertEqual(Set(compacted.items.map { "\($0.x),\($0.y)" }).count, 2)
    }

    func testEvaluationIsDeterministicAndReportsInventoryProblems() {
        let inventory = sampleInventory()
        let layout = FarmLayout(name: "Test", style: "Nature", width: 4, height: 4, items: [
            PlacedItem(inventoryName: "Unknown", category: .decoration, x: 0, y: 0)
        ])
        let first = FarmStudioEngine.evaluate(layout, inventory: inventory)
        let second = FarmStudioEngine.evaluate(layout, inventory: inventory)
        XCTAssertEqual(first, second)
        XCTAssertLessThan(first.inventoryCompliance, 100)
        XCTAssertFalse(first.issues.isEmpty)
    }
    func testAIResponseCreatesPreviewWithoutApplyingIt() {
        let layout = FarmLayout(name: "Test", style: "Nature", width: 4, height: 4, items: [
            PlacedItem(inventoryName: "Fence", category: .path, x: 0, y: 0),
            PlacedItem(inventoryName: "Oak", category: .tree, x: 1, y: 0)
        ])
        let response = FarmAICommandResponse(
            action: .removeCategory,
            category: .path,
            explanation: "Remove the fence items",
            provider: "gemini"
        )
        let preview = FarmStudioEngine.preview(aiResponse: response, layout: layout)
        XCTAssertEqual(preview?.affectedCount, 1)
        XCTAssertEqual(layout.items.count, 2)
    }

    func testUnsupportedAIResponseDoesNotCreatePreview() {
        let layout = FarmLayout(name: "Test", style: "Nature", width: 4, height: 4, items: [])
        let response = FarmAICommandResponse(
            action: .unsupported,
            category: nil,
            explanation: "This feature is not supported yet",
            provider: "groq"
        )
        XCTAssertNil(FarmStudioEngine.preview(aiResponse: response, layout: layout))
    }

}
