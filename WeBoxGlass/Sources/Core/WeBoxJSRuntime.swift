import Foundation
import JavaScriptCore
import CryptoKit

enum WeBoxRuntimeError: LocalizedError {
    case missingResource(String)
    case jsException(String)
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .missingResource(let name): return "缺少脚本资源：\(name)"
        case .jsException(let msg): return msg
        case .invalidResponse(let msg): return "脚本返回格式无效：\(msg)"
        }
    }
}

actor WeBoxJSRuntime {
    private var context: JSContext?
    private var loadedScriptFile: String?
    private var pendingAsync: [Int: CheckedContinuation<String, Error>] = [:]
    private var asyncSeq = 0

    private static let sharedStoragePrefix = "webox_js_storage_"

    private func scriptURL(for fileName: String) -> URL? {
        if let url = Bundle.main.url(forResource: fileName, withExtension: nil, subdirectory: "Scripts") {
            return url
        }
        // Check Documents/Scripts for user-imported scripts
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let custom = docs?.appendingPathComponent("Scripts").appendingPathComponent(fileName)
        if let custom, FileManager.default.fileExists(atPath: custom.path) {
            return custom
        }
        return nil
    }

    private func loadResourceText(_ fileName: String) throws -> String {
        guard let url = scriptURL(for: fileName) else {
            throw WeBoxRuntimeError.missingResource(fileName)
        }
        return try String(contentsOf: url, encoding: .utf8)
    }

    func prepare(scriptFile: String) throws {
        if context != nil && loadedScriptFile == scriptFile {
            return
        }

        let ctx = JSContext()!
        ctx.exceptionHandler = { _, exception in
            if let err = exception?.toString() {
                print("[WeBoxJS Exception] \(err)")
            }
        }

        // 1. __hostSync
        let hostSync: @convention(block) (String) -> String = { [weak self] requestJSON in
            guard let self else {
                return #"{"ok":false,"error":"Runtime deallocated"}"#
            }
            return self.handleSyncCall(requestJSON)
        }
        ctx.setObject(hostSync, forKeyedSubscript: "__hostSync" as NSString)

        // 2. __hostStartAsync
        let hostStartAsync: @convention(block) (Int, String) -> Void = { [weak self] identifier, requestJSON in
            guard let self else { return }
            Task {
                await self.handleAsyncCall(identifier: identifier, requestJSON: requestJSON)
            }
        }
        ctx.setObject(hostStartAsync, forKeyedSubscript: "__hostStartAsync" as NSString)

        // 3. __hostComplete
        let hostComplete: @convention(block) (Int, Bool, String) -> Void = { [weak self] identifier, success, rawValue in
            guard let self else { return }
            Task {
                await self.resolveHostInvoke(identifier: identifier, success: success, rawValue: rawValue)
            }
        }
        ctx.setObject(hostComplete, forKeyedSubscript: "__hostComplete" as NSString)

        // Evaluate core runtime scripts in order
        let bridgeJS = try loadResourceText("ios-bridge.js")
        ctx.evaluateScript(bridgeJS)

        let widgetJS = try loadResourceText("widget.js")
        ctx.evaluateScript(widgetJS)

        let weboxJS = try loadResourceText("webox.js")
        ctx.evaluateScript(weboxJS)

        let targetJS = try loadResourceText(scriptFile)
        ctx.evaluateScript(targetJS)

        if let exception = ctx.exception {
            throw WeBoxRuntimeError.jsException(exception.toString() ?? "JS 初始化失败")
        }

        self.context = ctx
        self.loadedScriptFile = scriptFile
    }

    // MARK: - Public Invocation API

    func fetchFilters(scriptFile: String) async throws -> [FilterDefinition] {
        try prepare(scriptFile: scriptFile)
        let raw = try await invokeJS(functionName: "__wbFilters", argsJSON: "[]")
        guard let data = raw.data(using: .utf8) else {
            throw WeBoxRuntimeError.invalidResponse("UTF8 decode failed")
        }
        return try JSONDecoder().decode([FilterDefinition].self, from: data)
    }

    func fetchList(
        scriptFile: String,
        filters: [String: String] = [:],
        cursor: String? = nil,
        surface: String = "browse",
        settings: [String: String] = [:]
    ) async throws -> MediaListResponse {
        try prepare(scriptFile: scriptFile)
        var req: [String: Any] = [
            "filters": filters,
            "surface": surface,
            "settings": settings
        ]
        if let cursor { req["cursor"] = cursor }
        let argsData = try JSONSerialization.data(withJSONObject: [req])
        let argsJSON = String(data: argsData, encoding: .utf8) ?? "[{}]"
        let raw = try await invokeJS(functionName: "__wbList", argsJSON: argsJSON)
        guard let data = raw.data(using: .utf8) else {
            throw WeBoxRuntimeError.invalidResponse("list")
        }
        return try JSONDecoder().decode(MediaListResponse.self, from: data)
    }

    func search(
        scriptFile: String,
        query: String,
        cursor: String? = nil,
        settings: [String: String] = [:]
    ) async throws -> MediaListResponse {
        try prepare(scriptFile: scriptFile)
        var req: [String: Any] = [
            "query": query,
            "filters": [String: String](),
            "settings": settings
        ]
        if let cursor { req["cursor"] = cursor }
        let argsData = try JSONSerialization.data(withJSONObject: [req])
        let argsJSON = String(data: argsData, encoding: .utf8) ?? "[{}]"
        let raw = try await invokeJS(functionName: "__wbSearch", argsJSON: argsJSON)
        guard let data = raw.data(using: .utf8) else {
            throw WeBoxRuntimeError.invalidResponse("search")
        }
        return try JSONDecoder().decode(MediaListResponse.self, from: data)
    }

    func fetchDetail(
        scriptFile: String,
        id: String,
        settings: [String: String] = [:]
    ) async throws -> MediaDetail {
        try prepare(scriptFile: scriptFile)
        let req: [String: Any] = ["id": id, "settings": settings]
        let argsData = try JSONSerialization.data(withJSONObject: [req])
        let argsJSON = String(data: argsData, encoding: .utf8) ?? "[{}]"
        let raw = try await invokeJS(functionName: "__wbDetail", argsJSON: argsJSON)
        guard let data = raw.data(using: .utf8) else {
            throw WeBoxRuntimeError.invalidResponse("detail")
        }
        return try JSONDecoder().decode(MediaDetail.self, from: data)
    }

    func fetchPlay(
        scriptFile: String,
        contentId: String,
        episodeId: String,
        settings: [String: String] = [:]
    ) async throws -> PlayResponse {
        try prepare(scriptFile: scriptFile)
        let req: [String: Any] = [
            "contentId": contentId,
            "episodeId": episodeId,
            "settings": settings
        ]
        let argsData = try JSONSerialization.data(withJSONObject: [req])
        let argsJSON = String(data: argsData, encoding: .utf8) ?? "[{}]"
        let raw = try await invokeJS(functionName: "__wbPlay", argsJSON: argsJSON)
        guard let data = raw.data(using: .utf8) else {
            throw WeBoxRuntimeError.invalidResponse("play")
        }
        return try JSONDecoder().decode(PlayResponse.self, from: data)
    }

    // MARK: - Internal JS Invocation

    private func invokeJS(functionName: String, argsJSON: String) async throws -> String {
        guard let ctx = context else {
            throw WeBoxRuntimeError.jsException("JSContext 未初始化")
        }
        asyncSeq += 1
        let id = asyncSeq

        return try await withCheckedThrowingContinuation { continuation in
            pendingAsync[id] = continuation
            let fn = ctx.objectForKeyedSubscript("__hostBegin")
            fn?.call(withArguments: [id, functionName, argsJSON])
        }
    }

    private func resolveHostInvoke(identifier: Int, success: Bool, rawValue: String) {
        guard let continuation = pendingAsync.removeValue(forKey: identifier) else { return }
        if success {
            continuation.resume(returning: rawValue)
        } else {
            continuation.resume(throwing: WeBoxRuntimeError.jsException(rawValue))
        }
    }

    // MARK: - Sync Host Bridge

    nonisolated private func handleSyncCall(_ requestJSON: String) -> String {
        guard let data = requestJSON.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let method = dict["method"] as? String else {
            return encodeSyncError("Invalid sync request")
        }
        let params = dict["params"] as? [String: Any] ?? [:]

        switch method {
        case "runtime.capabilities":
            let caps: [String: Any] = [
                "protocol": "0.0.9",
                "html": true,
                "crypto": true,
                "audio": true,
                "episodeMetadata": true,
                "memoryHls": true,
                "language": Locale.current.identifier
            ]
            return encodeSyncSuccess(caps)

        case "resource.html":
            if let url = Bundle.main.url(forResource: "cheerio.js", withExtension: nil, subdirectory: "Scripts"),
               let content = try? String(contentsOf: url, encoding: .utf8) {
                return encodeSyncSuccess(content)
            }
            return encodeSyncError("Missing cheerio.js")

        case "resource.crypto":
            if let url = Bundle.main.url(forResource: "cryptojs.js", withExtension: nil, subdirectory: "Scripts"),
               let content = try? String(contentsOf: url, encoding: .utf8) {
                return encodeSyncSuccess(content)
            }
            return encodeSyncError("Missing cryptojs.js")

        case "url.resolve":
            let raw = params["url"] as? String ?? ""
            let base = params["base"] as? String ?? ""
            if let baseURL = URL(string: base),
               let resolved = URL(string: raw, relativeTo: baseURL)?.absoluteString {
                return encodeSyncSuccess(resolved)
            }
            return encodeSyncSuccess(raw)

        case "crypto.encode":
            let text = params["text"] as? String ?? ""
            let from = params["from"] as? String ?? "utf8"
            let to = params["to"] as? String ?? "base64"
            if from == "utf8" && to == "base64" {
                return encodeSyncSuccess(Data(text.utf8).base64EncodedString())
            } else if from == "base64" && to == "utf8" {
                if let d = Data(base64Encoded: text), let s = String(data: d, encoding: .utf8) {
                    return encodeSyncSuccess(s)
                }
            } else if from == "latin1" && to == "base64" {
                if let d = text.data(using: .isoLatin1) {
                    return encodeSyncSuccess(d.base64EncodedString())
                }
            } else if from == "base64" && to == "latin1" {
                if let d = Data(base64Encoded: text), let s = String(data: d, encoding: .isoLatin1) {
                    return encodeSyncSuccess(s)
                }
            }
            return encodeSyncSuccess("")

        case "crypto.hash":
            let algo = (params["algorithm"] as? String ?? "SHA256").uppercased()
            let text = params["text"] as? String ?? ""
            let inputData = Data(text.utf8)
            let digestHex: String
            switch algo {
            case "MD5":
                digestHex = Insecure.MD5.hash(data: inputData).map { String(format: "%02x", $0) }.joined()
            case "SHA1":
                digestHex = Insecure.SHA1.hash(data: inputData).map { String(format: "%02x", $0) }.joined()
            case "SHA512":
                digestHex = SHA512.hash(data: inputData).map { String(format: "%02x", $0) }.joined()
            default:
                digestHex = SHA256.hash(data: inputData).map { String(format: "%02x", $0) }.joined()
            }
            return encodeSyncSuccess(digestHex)

        case "crypto.random":
            let size = max(1, min(params["size"] as? Int ?? 16, 4096))
            var bytes = [UInt8](repeating: 0, count: size)
            _ = SecRandomCopyBytes(kSecRandomDefault, size, &bytes)
            return encodeSyncSuccess(bytes.map { Int($0) })

        case "storage.getItem":
            let key = params["key"] as? String ?? ""
            let val = UserDefaults.standard.object(forKey: Self.sharedStoragePrefix + key)
            return encodeSyncSuccess(val ?? NSNull())

        case "storage.setItem":
            let key = params["key"] as? String ?? ""
            UserDefaults.standard.set(params["value"], forKey: Self.sharedStoragePrefix + key)
            return encodeSyncSuccess(true)

        case "storage.removeItem":
            let key = params["key"] as? String ?? ""
            UserDefaults.standard.removeObject(forKey: Self.sharedStoragePrefix + key)
            return encodeSyncSuccess(true)

        case "storage.keys":
            let keys = UserDefaults.standard.dictionaryRepresentation().keys
                .filter { $0.hasPrefix(Self.sharedStoragePrefix) }
                .map { String($0.dropFirst(Self.sharedStoragePrefix.count)) }
            return encodeSyncSuccess(keys)

        case "i18n":
            return encodeSyncSuccess(params["value"] as? String ?? "")

        default:
            return encodeSyncSuccess(NSNull())
        }
    }

    nonisolated private func encodeSyncSuccess(_ value: Any) -> String {
        let payload: [String: Any] = ["ok": true, "value": value]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let str = String(data: data, encoding: .utf8) else {
            return #"{"ok":true,"value":null}"#
        }
        return str
    }

    nonisolated private func encodeSyncError(_ message: String) -> String {
        let payload: [String: Any] = ["ok": false, "error": message]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let str = String(data: data, encoding: .utf8) else {
            return #"{"ok":false,"error":"Unknown"}"#
        }
        return str
    }

    // MARK: - Async Host Bridge

    private func handleAsyncCall(identifier: Int, requestJSON: String) async {
        guard let data = requestJSON.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let method = dict["method"] as? String else {
            resolveAsyncInJS(identifier: identifier, success: false, payload: "Invalid async request")
            return
        }

        let params = dict["params"] as? [String: Any] ?? dict

        do {
            switch method {
            case "request", "http.request":
                let responseDict = try await performHTTPRequest(params)
                let resData = try JSONSerialization.data(withJSONObject: responseDict)
                let resStr = String(data: resData, encoding: .utf8) ?? "{}"
                resolveAsyncInJS(identifier: identifier, success: true, payload: resStr)

            case "store.get":
                let key = params["key"] as? String ?? ""
                let val = UserDefaults.standard.string(forKey: Self.sharedStoragePrefix + key)
                let encoded = try JSONSerialization.data(withJSONObject: val as Any, options: .fragmentsAllowed)
                resolveAsyncInJS(identifier: identifier, success: true, payload: String(data: encoded, encoding: .utf8) ?? "null")

            case "store.set":
                let key = params["key"] as? String ?? ""
                if let val = params["value"] as? String {
                    UserDefaults.standard.set(val, forKey: Self.sharedStoragePrefix + key)
                }
                resolveAsyncInJS(identifier: identifier, success: true, payload: "true")

            default:
                resolveAsyncInJS(identifier: identifier, success: true, payload: "null")
            }
        } catch {
            let errJSON = (try? JSONSerialization.data(withJSONObject: error.localizedDescription, options: .fragmentsAllowed))
                .flatMap { String(data: $0, encoding: .utf8) } ?? "\"Request failed\""
            resolveAsyncInJS(identifier: identifier, success: false, payload: errJSON)
        }
    }

    private func resolveAsyncInJS(identifier: Int, success: Bool, payload: String) {
        guard let ctx = context else { return }
        let fn = ctx.objectForKeyedSubscript("__hostResolveAsync")
        fn?.call(withArguments: [identifier, success, payload])
    }

    private func performHTTPRequest(_ params: [String: Any]) async throws -> [String: Any] {
        guard let urlString = params["url"] as? String,
              let url = URL(string: urlString) else {
            throw WeBoxRuntimeError.invalidResponse("无效的请求地址")
        }

        var finalURL = url
        if let queryParams = params["params"] as? [String: Any], !queryParams.isEmpty,
           var components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            var items = components.queryItems ?? []
            for (k, v) in queryParams {
                items.append(URLQueryItem(name: k, value: "\(v)"))
            }
            components.queryItems = items
            if let built = components.url { finalURL = built }
        }

        var request = URLRequest(url: finalURL)
        request.httpMethod = (params["method"] as? String ?? "GET").uppercased()
        let timeoutMs = (params["timeoutMs"] as? Double) ?? (params["timeout"] as? Double) ?? 15000
        request.timeoutInterval = max(2.0, timeoutMs / 1000.0)

        if let headers = params["headers"] as? [String: String] {
            for (k, v) in headers {
                request.setValue(v, forHTTPHeaderField: k)
            }
        }
        if request.value(forHTTPHeaderField: "User-Agent") == nil {
            request.setValue("WeBoxGlass/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        }

        if let bodyStr = params["data"] as? String {
            request.httpBody = bodyStr.data(using: .utf8)
        } else if let bodyObj = params["data"] {
            request.httpBody = try? JSONSerialization.data(withJSONObject: bodyObj)
            if request.value(forHTTPHeaderField: "Content-Type") == nil {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        let httpResp = response as? HTTPURLResponse
        let statusCode = httpResp?.statusCode ?? 200
        let textData = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""

        var responseHeaders: [String: String] = [:]
        httpResp?.allHeaderFields.forEach { key, val in
            responseHeaders["\(key)".lowercased()] = "\(val)"
        }

        return [
            "status": statusCode,
            "statusCode": statusCode,
            "headers": responseHeaders,
            "data": textData
        ]
    }
}
