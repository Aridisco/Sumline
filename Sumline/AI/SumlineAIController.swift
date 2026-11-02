import Foundation
import Observation

@MainActor
@Observable
final class SumlineAIController {
    private(set) var isWorking = false
    var errorMessage: String?
    @ObservationIgnored private let provider: any SumlineAIProviding
    @ObservationIgnored private var operation: Task<Void, Never>?
    @ObservationIgnored private var operationID: UUID?

    init(provider: any SumlineAIProviding = SumlineAIService()) {
        self.provider = provider
    }

    deinit { operation?.cancel() }

    func propose(request: String, workflow: SumlineWorkflow, document: SumlineDocumentSnapshot, completion: @escaping @MainActor @Sendable (SumlineProposal) -> Void) {
        run({ [provider] in try await provider.propose(request: request, workflow: workflow, document: document) }, completion: completion)
    }

    func explain(line: CalculationLine, document: SumlineDocumentSnapshot, completion: @escaping @MainActor @Sendable (SumlineExplanation) -> Void) {
        run({ [provider] in try await provider.explain(line: line, document: document) }, completion: completion)
    }

    func correct(line: CalculationLine, document: SumlineDocumentSnapshot, completion: @escaping @MainActor @Sendable (SumlineProposal) -> Void) {
        run({ [provider] in try await provider.correct(line: line, document: document) }, completion: completion)
    }

    func generateMetadata(for text: String, completion: @escaping @MainActor @Sendable (SumlineNoteMetadata) -> Void) {
        run({ [provider] in try await provider.metadata(for: text) }, completion: completion)
    }

    func cancel() {
        operationID = nil
        operation?.cancel()
        operation = nil
        isWorking = false
    }
    func clearError() { errorMessage = nil }

    private func run<Value: Sendable>(_ work: @escaping @Sendable () async throws -> Value, completion: @escaping @MainActor @Sendable (Value) -> Void) {
        operation?.cancel()
        let id = UUID()
        operationID = id
        isWorking = true
        errorMessage = nil
        operation = Task { [weak self] in
            do {
                let value = try await work()
                try Task.checkCancellation()
                guard let self, self.operationID == id else { return }
                completion(value)
                self.finishOperation(id: id)
            } catch is CancellationError {
                self?.finishOperation(id: id)
            } catch {
                guard let self, self.operationID == id else { return }
                self.errorMessage = error.localizedDescription
                self.finishOperation(id: id)
            }
        }
    }

    private func finishOperation(id: UUID) {
        guard operationID == id else { return }
        operationID = nil
        operation = nil
        isWorking = false
    }
}
