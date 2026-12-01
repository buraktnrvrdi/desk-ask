import SwiftUI
import AppKit

struct AnswerView: View, Equatable {
    let text:String
    let streaming:Bool
    var language: AppLanguage = .turkish
    var body: some View {
        let blocks = AnswerBlock.parse(text)
        VStack(alignment:.leading,spacing:8) {
            ForEach(blocks.indices,id:\.self) { i in
                switch blocks[i] {
                case .prose(let body):
                    Text(formattedProse(body)).textSelection(.enabled)
                case .code(let language,let body,let closed):
                    CodeSnippet(language:language,code:body,canCopy:closed || !streaming, locale: self.language)
                }
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
         .environment(\.openURL,OpenURLAction { url in isWebURL(url) ? .systemAction : .discarded })
    }
}

private final class CopyFeedback: ObservableObject {
    @Published var copied = false
}

private struct CodeSnippet: View {
    let language:String
    let code:String
    let canCopy:Bool
    let locale: AppLanguage
    @StateObject private var feedback = CopyFeedback()
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(language.isEmpty ? locale.text("Code", "Kod") : language).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                Button {
                    let board = NSPasteboard.general
                    board.clearContents()
                    feedback.copied = board.setString(code,forType:.string)
                } label: {
                    Label(feedback.copied ? locale.text("Copied", "Kopyalandı") : locale.text("Copy", "Kopyala"),systemImage:feedback.copied ? "checkmark" : "doc.on.doc")
                }.buttonStyle(.borderless).font(.caption).disabled(!canCopy || code.isEmpty)
                 .accessibilityLabel(feedback.copied ? locale.text("Code copied", "Kod kopyalandı") : locale.text("Copy code block", "Kod bloğunu kopyala"))
            }
            ScrollView(.horizontal) {
                Text(verbatim:code).font(.system(.callout,design:.monospaced)).textSelection(.enabled).fixedSize()
            }
        }.padding(8).background(Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:7))
         .task(id:feedback.copied) {
             if feedback.copied {
                 try? await Task.sleep(nanoseconds:1_600_000_000)
                 if !Task.isCancelled {feedback.copied=false}
             }
         }
    }
}
