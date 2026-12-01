import Foundation
import NaturalLanguage

enum Suggestion: String {
    case cause = "Neden oldu?", fix = "Nasıl düzeltirim?", code = "Kodu açıkla"
    case example = "Örnekle anlat", translate = "Türkçeye çevir", summary = "Özetle", explain = "Açıkla"
    func label(in language: AppLanguage) -> String {
        guard language == .english else { return rawValue }
        switch self {
        case .cause: return "What caused this?"
        case .fix: return "How do I fix this?"
        case .code: return "Explain the code"
        case .example: return "Show an example"
        case .translate: return "Translate into English"
        case .summary: return "Summarize"
        case .explain: return "Explain"
        }
    }

    static func forSelection(_ source: String, language target: AppLanguage = .turkish) -> [Self] {
        let text = String(source.prefix(2500)).trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty else {return []}
        if text.range(of:#"(?im)(^git: .+ is not a git command|traceback \(most recent|command not found|permission denied|no such file or directory|fatal error|uncaught |exception in thread|stack overflow|segmentation fault|\b(?:HTTP|status(?: code)?)\s+[45]\d{2}\b|\b(?:[a-z]*error|exception|hata):|^npm (?:err!|error)\b|^error\[E\d+\])"#,options:.regularExpression) != nil {
            return [.cause,.fix]
        }
        if text.range(of:#"(?m)^\s*(?:`{3}|(?:def|func|import|from|class|const|let|function|struct|SELECT|public|package)\s+[\w*{]|(?:if|for|while)\s*\()|=>\s*\{"#,options:.regularExpression) != nil {
            return [.code,.example]
        }
        if text.split(whereSeparator: { $0.isWhitespace }).count >= 4,
           let language = NLLanguageRecognizer.dominantLanguage(for: text),
           language != (target == .turkish ? .turkish : .english), language != .undetermined {
            return [.translate,.summary]
        }
        return [.summary,.explain]
    }
}

enum AnswerBlock: Equatable {
    case prose(String)
    case code(language:String,body:String,closed:Bool)

    static func parse(_ answer:String) -> [AnswerBlock] {
        let lines = answer.replacingOccurrences(of:"\r\n",with:"\n").components(separatedBy:"\n")
        var result:[AnswerBlock] = [], content:[String] = []
        var fence = "", language = ""
        func flushProse() {
            let text = content.joined(separator:"\n").trimmingCharacters(in:.newlines)
            if !text.isEmpty {result.append(.prose(text))}
            content.removeAll(keepingCapacity:true)
        }
        for line in lines {
            let trimmed = line.drop(while:{$0 == " "})
            let indent = line.count - trimmed.count
            if indent <= 3, let first = trimmed.first, first == "`" || first == "~" {
                let marker = String(trimmed.prefix(while:{$0 == first}))
                let rest = trimmed.dropFirst(marker.count).trimmingCharacters(in:.whitespaces)
                if fence.isEmpty && marker.count >= 3 && !(first == "`" && rest.contains("`")) {
                    flushProse(); fence = marker; language = String(rest.prefix(while:{!$0.isWhitespace}));continue
                }
                if !fence.isEmpty && first == fence.first && marker.count >= fence.count && rest.isEmpty {
                    result.append(.code(language:language,body:content.joined(separator:"\n"),closed:true))
                    content.removeAll(keepingCapacity:true);fence="";continue
                }
            }
            content.append(line)
        }
        if fence.isEmpty {flushProse()}
        else {result.append(.code(language:language,body:content.joined(separator:"\n"),closed:false))}
        return result
    }
}

func isWebURL(_ url:URL) -> Bool {
    ["http","https"].contains(url.scheme?.lowercased() ?? "") && !(url.host ?? "").isEmpty
}

private let detector = try? NSDataDetector(types:NSTextCheckingResult.CheckingType.link.rawValue)

func formattedProse(_ source:String) -> AttributedString {
    var text = (try? AttributedString(markdown:source,options:.init(interpretedSyntax:.inlineOnlyPreservingWhitespace))) ?? AttributedString(source)
    let plain = String(text.characters)
    // Detect bare web addresses only outside inline code and explicit Markdown links.
    for match in detector?.matches(in:plain,range:NSRange(plain.startIndex...,in:plain)) ?? [] {
        guard let url = match.url, isWebURL(url), let indices = Range(match.range,in:plain),
              let range = Range(indices,in:text), text[range].runs.allSatisfy({$0.link == nil && $0.inlinePresentationIntent?.contains(.code) != true}) else {continue}
        text[range].link = url
    }
    for run in Array(text.runs) {
        if let url = run.link, !isWebURL(url) {text[run.range].link = nil}
    }
    return text
}
