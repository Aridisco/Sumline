import Foundation
import Observation

nonisolated enum SumlineClipboardAction: String, Sendable {
    case calculation
    case note
    case explain
    case scenario
}

nonisolated struct SumlineClipboardRequest: Equatable, Identifiable, Sendable {
    let id: UUID
    let action: SumlineClipboardAction

    init(id: UUID = UUID(), action: SumlineClipboardAction) {
        self.id = id
        self.action = action
    }
}

@MainActor
@Observable
final class SumlineCommandCenter {
    private(set) var clipboardRequests: [SumlineClipboardRequest] = []

    var pendingClipboardRequest: SumlineClipboardRequest? {
        clipboardRequests.first
    }

    func request(_ action: SumlineClipboardAction) {
        clipboardRequests.append(SumlineClipboardRequest(action: action))
    }

    func consume(_ request: SumlineClipboardRequest) {
        guard clipboardRequests.first?.id == request.id else { return }
        clipboardRequests.removeFirst()
    }
}
