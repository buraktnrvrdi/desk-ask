import SwiftUI
import AppKit
import Carbon

final class Session: ObservableObject {
    @Published var engine = Engine(rawValue:UserDefaults.standard.string(forKey:"engine") ?? "") ?? .codex
    let codex = CodexConnection()
    @Published var histories: [String:[Exchange]] = [:]
    @Published var question = ""
    @Published var suggestions: [Suggestion] = []
    @Published var context = "" { didSet { suggestions = Suggestion.forSelection(context) } }
    @Published var pendingQuestion = ""
    @Published var source = ""
    @Published var note = ""
    @Published var busy = false
    @Published var partial = ""
    var turns: [Exchange] { histories[engine.rawValue] ?? [] }
    func send(_ suggestion: Suggestion? = nil) {
        let q = (suggestion?.rawValue ?? question).trimmingCharacters(in:.whitespacesAndNewlines)
        guard !q.isEmpty, !busy, suggestion == nil || !context.isEmpty else { return }
        let e = engine, c = context
        let prompt = promptFor(q,context:c,history:turns)
        pendingQuestion = q; partial = ""; busy = true; note = "\(e.label) yanıtlıyor…"
        DispatchQueue.global(qos:.userInitiated).async {
            let result = Result {
                let update: (String) -> Void = { text in
                    DispatchQueue.main.async { self.partial = text }
                }
                if e == .codex { return try self.codex.answer(prompt:prompt,onUpdate:update) }
                return try query(e,prompt:prompt,onUpdate:update)
            }
            DispatchQueue.main.async {
                self.busy = false; self.partial = ""
                switch result {
                case .success(let answer):
                    self.histories[e.rawValue,default:[]].append(Exchange(question:q,context:c,answer:answer))
                    if suggestion == nil { self.question = "" }; self.context = ""; self.note = ""
                case .failure(let err): self.note = err.localizedDescription
                }
            }
        }
    }
}

struct Chat: View {
    @ObservedObject var state: Session
    let hide: ()->Void
    let capture: ()->Void
    @FocusState var focused: Bool
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Desk Ask").font(.title2.bold())
                Spacer()
                Picker("Sağlayıcı",selection:$state.engine) {
                    ForEach(Engine.allCases,id:\.self) { Text($0.label).tag($0) }
                }.labelsHidden().fixedSize().disabled(state.busy)
                Button(action:hide) { Image(systemName:"minus") }.help("Küçült · Esc")
                Button("Çık") { NSApp.terminate(nil) }.help("Desk Ask’tan çık").keyboardShortcut("q",modifiers:.command)
            }
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment:.leading,spacing:14) {
                        if state.turns.isEmpty && !state.busy {
                            Text("Bir şey sor").font(.headline)
                            Text("Seçtiğin metin hakkında sorabilir veya doğrudan bir soru yazabilirsin.").foregroundStyle(.secondary)
                        }
                        ForEach(state.turns) { turn in
                            VStack(alignment:.leading,spacing:6) {
                                Text(turn.question).font(.headline)
                                AnswerView(text:turn.answer,streaming:false).equatable()
                            }.id(turn.id)
                        }
                        if state.busy {
                            VStack(alignment:.leading,spacing:6) {
                                Text(state.pendingQuestion).font(.headline)
                                if !state.partial.isEmpty { AnswerView(text:state.partial,streaming:true).equatable() }
                            }.id("pending")
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.onChange(of:state.busy) { busy in if busy { proxy.scrollTo("pending",anchor:.top) } }
                .onChange(of:state.turns.last?.id) { id in if let id {proxy.scrollTo(id,anchor:.bottom)} }
            }
            if !state.context.isEmpty && !state.busy {
                HStack {
                    Text(state.source).font(.caption.bold())
                    Spacer()
                    Button("Kaldır"){state.context=""}.disabled(state.busy)
                }
                ScrollView { Text(state.context).font(.callout.monospaced()).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }
                    .frame(maxHeight:54).padding(6).background(Color.secondary.opacity(0.10)).cornerRadius(8)
                HStack(spacing: 8) {
                    ForEach(state.suggestions,id:\.self) { suggestion in
                        Button(suggestion.rawValue) { state.send(suggestion) }
                            .controlSize(.small)
                            .help("Seçili metinle birlikte " + state.engine.label + " sağlayıcısına gönder")
                    }
                }
            }
            if !state.note.isEmpty {
                ScrollView { Text(state.note).font(.caption).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }.frame(maxHeight:42)
            }
            HStack {
                Button("Alandan metin al",action:capture).disabled(state.busy)
                Spacer()
                Button("Yeni sohbet"){state.histories[state.engine.rawValue]=[];state.context="";state.question="";state.note=""}.disabled(state.busy)
            }
            HStack {
                TextField("Sorunu yaz…",text:$state.question).textFieldStyle(.roundedBorder).focused($focused).onSubmit { state.send() }.disabled(state.busy)
                Button("Gönder"){state.send()}.disabled(state.busy || state.question.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
        }.padding(16).frame(width:398,height:460)
         .onAppear { focused=true }
         .onChange(of:state.engine) { e in UserDefaults.standard.set(e.rawValue,forKey:"engine");state.note=""; if e == .codex {state.codex.prepare()} }
         .onExitCommand(perform:hide)
    }
}

final class ChatPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender:Any?) {orderOut(nil)}
}
final class Bubble: NSView {
    var click: ()->Void = {}
    var moved: ()->Void = {}
    var down = NSPoint.zero, origin = NSPoint.zero, dragged = false
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func draw(_ rect:NSRect) {
        NSColor(calibratedRed:0.12,green:0.30,blue:0.28,alpha:1).setFill()
        NSBezierPath(ovalIn:bounds.insetBy(dx:2,dy:2)).fill()
        let style = NSMutableParagraphStyle(); style.alignment = .center
        ("?" as NSString).draw(in:NSRect(x:0,y:8,width:bounds.width,height:31),withAttributes:[.font:NSFont.systemFont(ofSize:25,weight:.semibold),.foregroundColor:NSColor.white,.paragraphStyle:style])
    }
    override func mouseDown(with event:NSEvent) {down=NSEvent.mouseLocation;origin=window!.frame.origin;dragged=false}
    override func mouseDragged(with event:NSEvent) {
        let loc=NSEvent.mouseLocation, dx=loc.x-down.x, dy=loc.y-down.y
        if hypot(dx,dy)>3 {dragged=true}
        if dragged {window?.setFrameOrigin(NSPoint(x:origin.x+dx,y:origin.y+dy))}
    }
    override func mouseUp(with event:NSEvent) {if dragged {moved()} else {click()}}
}

final class Desktop: NSObject, NSApplicationDelegate {
    let state=Session()
    var bubble:NSPanel!, chat:ChatPanel!, menuItem:NSStatusItem!
    var key:EventHotKeyRef?
    var handler:EventHandlerRef?
    func applicationDidFinishLaunching(_ note:Notification) {
        NSApp.setActivationPolicy(.accessory)
        let area=NSScreen.main!.visibleFrame
        let stored=UserDefaults.standard.string(forKey:"bubble").map(NSPointFromString)
        let point=stored ?? NSPoint(x:area.maxX-66,y:area.maxY-70)
        bubble=NSPanel(contentRect:NSRect(origin:point,size:NSSize(width:48,height:48)),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        bubble.backgroundColor = .clear; bubble.isOpaque=false; bubble.hasShadow=false
        bubble.level = .floating; bubble.hidesOnDeactivate=false
        bubble.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
        let view=Bubble(frame:NSRect(x:0,y:0,width:48,height:48))
        view.toolTip="Bir şey sor · ⌥⇧Space";view.setAccessibilityLabel("Bir şey sor")
        view.click={ [weak self] in self?.toggle() };view.moved={ [weak self] in self?.savePosition() }
        bubble.contentView=view;savePosition();bubble.orderFrontRegardless()
        chat=ChatPanel(contentRect:NSRect(x:0,y:0,width:398,height:460),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        chat.level = .floating;chat.hidesOnDeactivate=false;chat.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
        chat.contentView=NSHostingView(rootView:Chat(state:state,hide:{ [weak self] in self?.chat.orderOut(nil) },capture:{ [weak self] in self?.screenText() }))
        menuItem=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        menuItem.button?.image=NSImage(systemSymbolName:"text.bubble",accessibilityDescription:"Desk Ask")
        let menu=NSMenu()
        for (title,action) in [("Bir şey sor",#selector(toggle)),("Seçili metin izni…",#selector(permission)),("Desk Ask’tan çık",#selector(quit))] {
            let item=menu.addItem(withTitle:title,action:action,keyEquivalent:"");item.target=self
        }
        menuItem.menu=menu
        var spec=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _,_,ptr in
            guard let ptr else {return OSStatus(eventNotHandledErr)}
            Unmanaged<Desktop>.fromOpaque(ptr).takeUnretainedValue().toggle();return noErr
        },1,&spec,Unmanaged.passUnretained(self).toOpaque(),&handler)
        let status=RegisterEventHotKey(UInt32(kVK_Space),UInt32(optionKey|shiftKey),EventHotKeyID(signature:0x4441534B,id:1),GetApplicationEventTarget(),0,&key)
        if status != noErr {view.toolTip="Bir şey sor · Kısayol başka bir uygulamada kullanılıyor"}
    }
    func savePosition() {
        let screen=NSScreen.screens.first { $0.visibleFrame.contains(NSPoint(x:bubble.frame.midX,y:bubble.frame.midY)) } ?? NSScreen.main!
        let area=screen.visibleFrame
        let p=NSPoint(x:min(max(bubble.frame.minX,area.minX),area.maxX-48),y:min(max(bubble.frame.minY,area.minY),area.maxY-48))
        bubble.setFrameOrigin(p);UserDefaults.standard.set(NSStringFromPoint(p),forKey:"bubble")
    }
    @objc func toggle() {
        if chat.isVisible {chat.orderOut(nil);return}
        if !state.busy {
            let (text,source)=selectedText()
            state.context=text;state.source=source;state.note=text.isEmpty ? source : ""
        }
        show()
    }
    func show() {
        if state.engine == .codex { state.codex.prepare() }
        let area=(bubble.screen ?? NSScreen.main!) .visibleFrame
        chat.setFrameOrigin(NSPoint(x:min(max(bubble.frame.maxX-chat.frame.width,area.minX),area.maxX-chat.frame.width),
                                    y:min(max(bubble.frame.minY-chat.frame.height-6,area.minY),area.maxY-chat.frame.height)))
        chat.makeKeyAndOrderFront(nil)
    }
    func screenText() {
        chat.orderOut(nil);bubble.orderOut(nil)
        DispatchQueue.global().async {
            let result=Result {try regionText()}
            DispatchQueue.main.async {
                switch result {
                case .success(let text):
                    if !text.isEmpty {self.state.context=text;self.state.source="Ekran alanı · metin";self.state.note=""}
                    else {self.state.note="Metin alınamadı. Alan seçimini ve Ekran Kaydı iznini kontrol et."}
                case .failure(let err):self.state.note=err.localizedDescription
                }
                self.bubble.orderFrontRegardless();self.show()
            }
        }
    }
    @objc func permission() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
    }
    @objc func quit(){NSApp.terminate(nil)}
}
