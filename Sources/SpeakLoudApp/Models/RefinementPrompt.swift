import Foundation

struct RefinementPrompt: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var name: String
    var content: String
    var isBuiltIn: Bool

    init(
        id: UUID = UUID(),
        name: String,
        content: String,
        isBuiltIn: Bool = false
    ) {
        self.id = id
        self.name = name
        self.content = content
        self.isBuiltIn = isBuiltIn
    }

    static let defaultPrompt = RefinementPrompt(
        id: UUID(uuidString: "B57062F7-B776-4B12-8F13-756C2D4482E2")!,
        name: "Standard",
        content: "Polish dictation text without changing its meaning. Keep the user's language and punctuation natural.",
        isBuiltIn: true
    )
}
