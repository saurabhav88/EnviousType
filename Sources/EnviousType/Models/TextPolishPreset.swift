import Foundation

/// Instructions for how the LLM should polish text.
struct PolishInstructions: Sendable {
    let systemPrompt: String
}

/// Built-in text polish presets with different levels of correction.
enum TextPolishPreset: String, CaseIterable, Identifiable, Sendable {
    case minimal  = "Minimal"
    case standard = "Standard"
    case formal   = "Formal"

    var id: String { rawValue }

    var systemPrompt: String {
        switch self {
        case .minimal:
            return """
                Fix typos, spelling errors, punctuation, and capitalization only. \
                Do NOT rephrase, restructure, or change word choice. \
                Output ONLY the corrected text. \
                Do NOT include any preamble, greeting, or commentary.
                """
        case .standard:
            return """
                Fix typos, spelling errors, punctuation, grammar, and sentence structure. \
                Light cleanup only — preserve the writer's voice and word choice. \
                Do NOT add content, expand ideas, or significantly rephrase. \
                Output ONLY the corrected text. \
                Do NOT include any preamble, greeting, or commentary.
                """
        case .formal:
            return """
                Fix all errors and rewrite for a professional, polished tone. \
                Correct grammar, punctuation, spelling, and improve sentence flow. \
                Preserve the original meaning exactly — do not add or remove content. \
                Output ONLY the rewritten text. \
                Do NOT include any preamble, greeting, or commentary.
                """
        }
    }

    var description: String {
        switch self {
        case .minimal:  return "Fix typos and punctuation only"
        case .standard: return "Fix grammar with light cleanup"
        case .formal:   return "Professional tone rewrite"
        }
    }
}

extension PolishInstructions {
    static func forTypedText(_ preset: TextPolishPreset) -> PolishInstructions {
        PolishInstructions(systemPrompt: preset.systemPrompt)
    }
}
