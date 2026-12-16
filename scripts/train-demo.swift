// Run from the checkout root on macOS. Synthetic training data, no downloads.
import CreateML
import TabularData
import Foundation
let x = Array(1...32).map(Double.init)
let table = DataFrame(columns: [
    Column(name: "x", contents: x).eraseToAnyColumn(),
    Column(name: "y", contents: x.map { $0 * 2 + 1 }).eraseToAnyColumn()
])
let model = try MLLinearRegressor(trainingData: table, targetColumn: "y")
try model.write(to: URL(fileURLWithPath: "PadDock/Core/Models/Linear.mlmodel"))
