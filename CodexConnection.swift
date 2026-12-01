import Foundation
import Darwin

private typealias Payload = [String:Any]
private func connectionError(_ message: String) -> NSError {
    NSError(domain:"DeskAsk.Codex",code:1,userInfo:[NSLocalizedDescriptionKey:message])
}

private final class Transport {
    let process = Process()
    let folder: URL
    let input = Pipe(), output = Pipe()
    var buffer = Data()
    var serial = 0
    var language: AppLanguage = .turkish

    init(executable: URL) throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        process.executableURL = executable
        process.arguments = ["app-server","--listen","stdio://"]
        process.currentDirectoryURL = folder
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = executable.deletingLastPathComponent().path + ":/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
        process.environment = env
        process.standardInput = input; process.standardOutput = output; process.standardError = FileHandle.nullDevice
        _ = fcntl(input.fileHandleForWriting.fileDescriptor,F_SETNOSIGPIPE,1)
        try process.run()
        _ = try call("initialize",["clientInfo":["name":"desk_ask","version":Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4.0"]],seconds:3)
        try send(["method":"initialized"])
    }
    deinit {
        try? input.fileHandleForWriting.close()
        if process.isRunning { process.terminate() }
        try? FileManager.default.removeItem(at:folder)
    }
    func send(_ row: Payload) throws {
        var data = try JSONSerialization.data(withJSONObject:row)
        data.append(10)
        try input.fileHandleForWriting.write(contentsOf:data)
    }
    func next(until deadline: TimeInterval) throws -> Payload {
        let fd = output.fileHandleForReading.fileDescriptor
        while ProcessInfo.processInfo.systemUptime < deadline {
            if let end = buffer.firstIndex(of:10) {
                let line = buffer[..<end]
                buffer.removeSubrange(...end)
                if let row = (try? JSONSerialization.jsonObject(with:line)) as? Payload { return row }
                continue
            }
            let remaining = deadline - ProcessInfo.processInfo.systemUptime
            var descriptor = pollfd(fd:fd,events:Int16(POLLIN),revents:0)
            let ready = poll(&descriptor,1,Int32(max(0,remaining)*1000))
            if ready < 0 && errno == EINTR { continue }
            guard ready > 0 else { break }
            var bytes = [UInt8](repeating:0,count:16384)
            let count = bytes.withUnsafeMutableBytes { Darwin.read(fd,$0.baseAddress,$0.count) }
            guard count > 0 else {throw connectionError(language.text("The Codex connection closed.", "Codex bağlantısı kapandı."))}
            buffer.append(contentsOf:bytes.prefix(count))
        }
        throw connectionError(language.text("The Codex request timed out.", "Codex yanıt süresi doldu."))
    }
    func rejectRequest(_ row: Payload) throws {
        if let id = row["id"], row["method"] != nil {
            try send(["id":id,"error":["code":-32601,"message":"Desktop actions are unavailable"]])
        }
    }
    func call(_ method:String,_ params:Payload,seconds:Double) throws -> Payload {
        serial += 1
        try send(["method":method,"id":serial,"params":params])
        let deadline = ProcessInfo.processInfo.systemUptime+seconds
        while true {
            let row = try next(until:deadline)
            if row["method"] == nil, row["id"] as? Int == serial {
                if let error = row["error"] as? Payload { throw connectionError(error["message"] as? String ?? method) }
                return row["result"] as? Payload ?? [:]
            }
            try rejectRequest(row)
        }
    }
}

final class CodexConnection {
    private let queue = DispatchQueue(label:"deskask.codex")
    private var transport: Transport?
    private var retryAfter: TimeInterval = 0
    private func connect() throws -> Transport {
        if let transport, transport.process.isRunning { return transport }
        guard ProcessInfo.processInfo.systemUptime >= retryAfter, let url = Engine.codex.executable else {
            throw connectionError("Codex bağlantısı hazır değil.")
        }
        do {
            let new = try Transport(executable:url)
            transport = new
            return new
        } catch { retryAfter = ProcessInfo.processInfo.systemUptime+30; throw error }
    }
    func prepare() {queue.async { _ = try? self.connect() }}
    func answer(prompt:String,language: AppLanguage = .turkish,onUpdate:(String)->Void) throws -> String {
        try queue.sync {
            var submitted = false
            do {
                let link = try connect()
                link.language = language
                let started = try link.call("thread/start",["ephemeral":true,"cwd":link.folder.path,
                    "sandbox":"read-only","approvalPolicy":"never"],seconds:5)
                guard let thread = (started["thread"] as? Payload)?["id"] as? String else {
                    throw connectionError(language.text("Could not start a Codex chat.", "Codex sohbeti başlatılamadı."))
                }
                // Once submitted the same user question must never be retried automatically.
                submitted = true
                link.serial += 1
                let request = link.serial
                try link.send(["method":"turn/start","id":request,"params":["threadId":thread,
                               "input":[["type":"text","text":prompt]]]])
                var items = [String:String](), order = [String]()
                let deadline = ProcessInfo.processInfo.systemUptime+180
                while true {
                    let row = try link.next(until:deadline)
                    if row["id"] as? Int == request, let error = row["error"] as? Payload {
                        throw connectionError(error["message"] as? String ?? language.text("The Codex request failed.", "Codex isteği başarısız."))
                    }
                    try link.rejectRequest(row)
                    guard let args = row["params"] as? Payload, args["threadId"] as? String == thread else {continue}
                    var id:String?, value:String?
                    switch row["method"] as? String {
                    case "item/agentMessage/delta":
                        id = args["itemId"] as? String
                        if let id, let delta = args["delta"] as? String {value = (items[id] ?? "") + delta}
                    case "item/completed":
                        if let item = args["item"] as? Payload, item["type"] as? String == "agentMessage" {
                            id = item["id"] as? String; value = item["text"] as? String
                        }
                    case "turn/completed":
                        let turn = args["turn"] as? Payload
                        guard turn?["status"] as? String == "completed" else {
                            throw connectionError((turn?["error"] as? Payload)?["message"] as? String ?? language.text("The Codex response was interrupted.", "Codex yanıtı kesildi."))
                        }
                        let answer = order.compactMap {items[$0]}.joined(separator:"\n\n")
                        guard !answer.isEmpty else {throw connectionError(language.text("Codex returned no text.", "Codex metin yanıtı döndürmedi."))}
                        link.serial += 1
                        try? link.send(["method":"thread/unsubscribe","id":link.serial,"params":["threadId":thread]])
                        return answer
                    default:break
                    }
                    if let id, let value, items[id] != value {
                        if items[id] == nil {order.append(id)}
                        items[id] = value
                        onUpdate(order.compactMap {items[$0]}.joined(separator:"\n\n"))
                    }
                }
            } catch {
                transport = nil
                if submitted {throw error}
                return try query(.codex,prompt:prompt,language:language,onUpdate:onUpdate)
            }
        }
    }
}
