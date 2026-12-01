import AppKit
import ApplicationServices
import Vision

func selectedText(language: AppLanguage) -> (String,String) {
    let name = NSWorkspace.shared.frontmostApplication?.localizedName ?? language.text("App", "Uygulama")
    guard AXIsProcessTrusted() else { return ("",language.text("Accessibility permission is required to read selected text.", "Seçili metin için Erişilebilirlik izni gerekiyor.")) }
    var object: CFTypeRef?
    guard AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute as CFString,&object) == .success,
          let object, CFGetTypeID(object) == AXUIElementGetTypeID() else { return ("",language.text("Could not read selected text.", "Seçili metin alınamadı.")) }
    let field = unsafeBitCast(object,to:AXUIElement.self)
    var role: CFTypeRef?
    AXUIElementCopyAttributeValue(field,kAXSubroleAttribute as CFString,&role)
    guard role as? String != "AXSecureTextField" else { return ("",language.text("Password field.", "Parola alanı.")) }
    var value: CFTypeRef?
    AXUIElementCopyAttributeValue(field,kAXSelectedTextAttribute as CFString,&value)
    let text = value as? String ?? ""
    return (String(text.prefix(12000)),text.isEmpty ? language.text("No text selected.", "Seçili metin yok.") : name)
}

func regionText() throws -> String {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".png")
    defer {try? FileManager.default.removeItem(at:url)}
    let p = Process()
    p.executableURL = URL(fileURLWithPath:"/usr/sbin/screencapture")
    p.arguments = ["-i","-s","-x",url.path]
    try p.run(); p.waitUntilExit()
    guard p.terminationStatus == 0, FileManager.default.fileExists(atPath:url.path) else { return "" }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.automaticallyDetectsLanguage = true
    try VNImageRequestHandler(url:url).perform([request])
    return String((request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator:"\n").prefix(12000))
}
