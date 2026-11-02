import Foundation
import FoundationModels

@Generable(description: "Arguments for accessing a read-only local Sumline document.")
struct SumlineDocumentToolArguments: Sendable { var includeResults: Bool }

struct SumlineDocumentTool: Tool {
    let snapshot: SumlineDocumentSnapshot
    let description = "Reads the current local Sumline document and its deterministic results. Read-only; no changes are made."

    func call(arguments: SumlineDocumentToolArguments) async throws -> String {
        guard arguments.includeResults else { return snapshot.text }
        return snapshot.lines.map { line in
            let output = line.displayResult ?? line.message ?? ""
            return "\(line.source) => \(output)"
        }.joined(separator: "\n")
    }
}

@Generable(description: "Arguments for a deterministic calculation.")
struct SumlineCalculationToolArguments: Sendable { var source: String }

struct SumlineCalculationTool: Tool {
    let engine = CalculatorEngine()
    let description = "Evaluates Sumline source through the deterministic CalculatorEngine. It never edits the document."

    func call(arguments: SumlineCalculationToolArguments) async throws -> String {
        engine.evaluate(document: arguments.source).map { $0.displayResult ?? $0.message ?? "" }.joined(separator: "\n")
    }
}
