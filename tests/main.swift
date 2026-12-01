import Foundation

func require(_ value: Bool,_ message: String) {
    if !value {fputs(message+"\n",stderr);exit(1)}
}
let history = (0..<5).map { Exchange(question:"q\($0)",context:"c\($0)",answer:"a\($0)") }
let prompt = promptFor("neden?",context:"error 42",history:history)
require(prompt.contains("error 42") && prompt.contains("q4") && !prompt.contains("q0"),"History window")
let fixture = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at:fixture,withIntermediateDirectories:false)
defer {try? FileManager.default.removeItem(at:fixture)}
setenv("PATH", fixture.path + ":/usr/bin:/bin", 1)
for engine in Engine.allCases {
    let path = fixture.appendingPathComponent(engine.rawValue)
    let response: String
    switch engine {
    case .codex: response = #"{"type":"item.completed","item":{"type":"agent_message","text":"yanıt"}}"#
    case .claude: response = #"{"type":"stream_event","event":{"delta":{"type":"text_delta","text":"yanıt"}}}"#
    case .gemini: response = #"{"type":"message","role":"assistant","content":"yanıt","delta":true}"#
    }
    let marker = fixture.appendingPathComponent(engine.rawValue + ".seen")
    let script = """
    #!/bin/sh
    input=$(cat)
    case "$input" in *'error 42'*) ;; *) exit 2 ;; esac
    printf '%s\\n' '\(response)'
    for i in 1 2 3 4 5 6 7 8 9 10; do
        [ -e '\(marker.path)' ] && exit 0
        sleep 0.1
    done
    exit 3
    """
    try script.write(to:path,atomically:true,encoding:.utf8)
    try FileManager.default.setAttributes([.posixPermissions:0o700],ofItemAtPath:path.path)
    let result = try query(engine,prompt:prompt) { text in
        if text == "yanıt" { _ = FileManager.default.createFile(atPath:marker.path,contents:nil) }
    }
    require(result=="yanıt","Provider output: "+engine.rawValue)
    try "#!/bin/sh\necho 'login required' >&2\nexit 1\n".write(to:path,atomically:false,encoding:.utf8)
    do { _ = try query(engine,prompt:"?");exit(1) } catch { require(error.localizedDescription.contains("login required"),"CLI failure handling") }
}
print("PASS: 3 CLI adapters, 3 failure paths, context and bounded history")

var streamed = AnswerStream(.claude)
let events = [
    #"{"type":"stream_event","event":{"delta":{"type":"text_delta","text":"İlk "}}}"#,
    #"{"type":"stream_event","event":{"delta":{"type":"text_delta","text":"yanıt"}}}"#,
    #"{"type":"result","is_error":false,"result":"İlk yanıt"}"#
].joined(separator:"\n")
for byte in events.utf8 { streamed.consume(Data([byte])) }
streamed.consume(Data(),final:true)
require(streamed.text == "İlk yanıt","Partial UTF-8 and final reconciliation")

// The fake server withholds completion until the UI has received the first delta.
let serverPath = fixture.appendingPathComponent("codex")
let firstDelta = fixture.appendingPathComponent("delta")
let boots = fixture.appendingPathComponent("boots")
let mock = """
#!/usr/bin/env python3
import json,sys,time,pathlib
marker=pathlib.Path(r'\(firstDelta.path)')
with open(r'\(boots.path)','a') as f: f.write('start\\n')
def emit(row): print(json.dumps(row),flush=True)
for line in sys.stdin:
    row=json.loads(line); method=row['method']; ident=row.get('id')
    if ident is None: continue
    if method=='turn/start':
        params={'threadId':'test','itemId':'msg'}
        emit({'method':'item/agentMessage/delta','params':dict(params,delta='ilk')})
        for n in range(100):
            if marker.exists(): break
            time.sleep(.01)
        else: sys.exit(3)
        emit({'method':'item/completed','params':dict(params,item={'id':'msg','type':'agentMessage','text':'ilk yanıt'})})
        emit({'method':'turn/completed','params':dict(params,turn={'status':'completed'})})
    else: emit({'id':ident,'result':{'thread':{'id':'test'}}})
"""
try mock.write(to:serverPath,atomically:false,encoding:.utf8)
let connection = CodexConnection()
connection.prepare()
for _ in 0..<2 {
    let result = try connection.answer(prompt:"fixture") { part in
        if part == "ilk" { _ = FileManager.default.createFile(atPath:firstDelta.path,contents:nil) }
    }
    require(result == "ilk yanıt","Codex final reconciliation")
    try FileManager.default.removeItem(at:firstDelta)
}
let starts = try String(contentsOf:boots,encoding:.utf8)
require(starts=="start\n","Persistent server should start only once")
print("PASS: two turns, one process, first delta before completion")

require(Suggestion.forSelection("zsh: command not found: tool") == [.cause,.fix],"Terminal error actions")
require(Suggestion.forSelection("func sum(_ n: Int) -> Int { n + 1 }") == [.code,.example],"Code actions")
require(Suggestion.forSelection("The desktop application can remember your preferences and restore them when you return.") == [.translate,.summary],"Translation action")
require(Suggestion.forSelection("Bu uygulama kaldığınız yerden devam edebilmeniz için tercihlerinizi saklar.") == [.summary,.explain],"Turkish actions")
require(Suggestion.forSelection("   \n").isEmpty,"Empty selection")
require(Suggestion.forSelection("HTTP 503 Service Unavailable") == [.cause,.fix],"HTTP error actions")
require(Suggestion.forSelection("Merhaba") == [.summary,.explain],"Short selections avoid unreliable language detection")
let snippet = "  if ready:\n      print('tamam')\n"
let reply = "Örnek\r\n```python\r\n" + snippet + "\n```\nSon."
require(AnswerBlock.parse(reply) == [.prose("Örnek"),.code(language:"python",body:snippet,closed:true),.prose("Son.")],"Preserve copied whitespace")
require(AnswerBlock.parse("~~~~txt\n```") == [.code(language:"txt",body:"```",closed:false)],"Incomplete streaming block")
let rendered = formattedProse("Örnek 👋 [Siteyi aç](https://example.org) ve https://swift.org. `https://code.org` [yerel](file:///tmp/test)")
let links = rendered.runs.compactMap { $0.link?.host }
require(links == ["example.org","swift.org"],"Native Markdown and bare links, excluding code and local files")
require(!String(rendered.characters).contains("](https"),"Hide Markdown destination syntax")
print("PASS: selection suggestions, fenced code fidelity and clickable answers")

require(Suggestion.forSelection("git: 'stauts' is not a git command.", language: .english) == [.cause, .fix], "Git error quick actions")
require(Suggestion.forSelection("The desktop application can remember your preferences and restore them when you return.", language: .english) == [.summary, .explain], "No English-to-English translation suggestion")
require(Suggestion.translate.label(in: .english) == "Translate into English", "English translation target")
