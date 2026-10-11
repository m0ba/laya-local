import AppKit
import Combine
import Foundation
import UniformTypeIdentifiers

private final class LineBuffer {
    private var text = ""

    func append(_ chunk: String) -> [String] {
        text += chunk
        var lines: [String] = []
        while let index = text.firstIndex(of: "\n") {
            lines.append(String(text[..<index]))
            text.removeSubrange(text.startIndex...index)
        }
        return lines
    }

    func flush() -> String? {
        guard !text.isEmpty else { return nil }
        defer { text = "" }
        return text
    }
}

private final class StreamedOutput {
    var lines: [String] = []

    func append(_ line: String) {
        lines.append(line)
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var models: [ModelRecord] = []
    @Published var selectedModelID: String? = UserDefaults.standard.string(forKey: "LayaLocal.selectedModelID") {
        didSet {
            UserDefaults.standard.set(selectedModelID, forKey: "LayaLocal.selectedModelID")
        }
    }
    @Published var modelSource = "aac6fef/laya-multilingual-mlx"
    @Published var useMirror = true
    @Published var statusMessage = "就绪"
    @Published var isDownloading = false
    @Published var isImporting = false
    @Published var isServiceRunning = false
    @Published var isChecking = false
    @Published var logs: [String] = []
    @Published var errorMessage: String?
    @Published var showRemoveConfirmation = false
    @Published var healthResult: HealthCheckResult?
    @Published var downloadProgress: Double?
    @Published var downloadBytes: Int64 = 0
    @Published var downloadTotalBytes: Int64 = 0
    @Published var mcpPort: Int = {
        let stored = UserDefaults.standard.integer(forKey: "LayaLocal.mcpPort")
        return stored >= 1024 ? stored : 8742
    }() {
        didSet {
            UserDefaults.standard.set(mcpPort, forKey: "LayaLocal.mcpPort")
        }
    }

    let dataDir: URL
    private var serviceProcess: Process?
    private var downloadProcess: Process?
    private var cancelRequested = false

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        dataDir = base.appendingPathComponent("LayaLocal", isDirectory: true)
        try? FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: dataDir.appendingPathComponent("models"), withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: dataDir.appendingPathComponent("cache"), withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: dataDir.appendingPathComponent("logs"), withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: dataDir.appendingPathComponent("tmp"), withIntermediateDirectories: true)
        appendLog("Laya Local 已启动")
        refreshModels()
    }

    var selectedModel: ModelRecord? {
        models.first { $0.id == selectedModelID }
    }

    var isBusy: Bool {
        isDownloading || isImporting
    }

    var mcpEndpoint: String {
        "http://127.0.0.1:\(mcpPort)/mcp"
    }

    var codexConfigText: String {
        """
        [mcp_servers.laya-local-app]
        url = "\(mcpEndpoint)"
        startup_timeout_sec = 30
        tool_timeout_sec = 120
        """
    }

    var jsonConfigText: String {
        """
        {
          "mcpServers": {
            "laya-local-app": {
              "url": "\(mcpEndpoint)"
            }
          }
        }
        """
    }

    func refreshModels(selecting modelID: String? = nil) {
        runSidecar(["list", "--data-dir", dataDir.path]) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let output):
                do {
                    let decoded = try JSONDecoder().decode(SidecarModelList.self, from: Data(output.utf8))
                    self.models = decoded.models.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                    if let modelID, self.models.contains(where: { $0.id == modelID }) {
                        self.selectedModelID = modelID
                    } else if let current = self.selectedModelID,
                              self.models.contains(where: { $0.id == current }) {
                        self.selectedModelID = current
                    } else {
                        self.selectedModelID = self.models.first?.id
                    }
                } catch {
                    self.errorMessage = "模型列表解析失败：\(error.localizedDescription)"
                }
            case .failure(let error):
                self.errorMessage = error.localizedDescription
            }
        }
    }

    func downloadModel() {
        let source = modelSource.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else {
            errorMessage = "请输入 Hugging Face 模型地址或仓库 ID"
            return
        }
        isDownloading = true
        cancelRequested = false
        downloadProgress = nil
        downloadBytes = 0
        downloadTotalBytes = 0
        errorMessage = nil
        statusMessage = "正在下载 \(source)"
        appendLog("开始下载：\(source)")

        var args = ["download", "--model", source, "--data-dir", dataDir.path]
        if useMirror {
            args.append("--mirror")
        }

        runSidecarStreaming(args, onLine: { [weak self] line in
            self?.handleProgressLine(line)
        }) { [weak self] result in
            guard let self else { return }
            self.isDownloading = false
            self.downloadProcess = nil
            self.downloadProgress = nil

            if self.cancelRequested {
                self.cancelRequested = false
                self.statusMessage = "已取消下载"
                self.appendLog("下载已取消")
                return
            }

            switch result {
            case .success(let output):
                self.statusMessage = "模型下载完成"
                self.appendLog("模型下载完成")
                self.refreshModels(selecting: self.doneModel(from: output)?.id)
            case .failure(let error):
                self.statusMessage = "下载失败"
                self.errorMessage = error.localizedDescription
                self.appendLog("下载失败：\(error.localizedDescription)")
            }
        }
    }

    func cancelDownload() {
        guard isDownloading else { return }
        cancelRequested = true
        statusMessage = "正在取消下载…"
        downloadProcess?.terminate()
    }

    func importLocalModel(from url: URL) {
        isImporting = true
        errorMessage = nil
        statusMessage = "正在校验并导入 \(url.lastPathComponent)"
        appendLog("导入本地模型：\(url.path)")
        runSidecar([
            "import",
            "--source", url.path,
            "--name", url.lastPathComponent,
            "--data-dir", dataDir.path,
        ]) { [weak self] result in
            guard let self else { return }
            self.isImporting = false
            switch result {
            case .success(let output):
                self.statusMessage = "本地模型已导入"
                self.appendLog("本地模型已导入")
                self.refreshModels(selecting: self.doneModel(from: output)?.id)
            case .failure(let error):
                self.statusMessage = "导入失败"
                self.errorMessage = error.localizedDescription
                self.appendLog("导入失败：\(error.localizedDescription)")
            }
        }
    }

    func removeSelectedModel() {
        guard let model = selectedModel else { return }
        if isServiceRunning {
            stopService()
        }
        statusMessage = "正在卸载 \(model.displayName)"
        runSidecar(["remove", "--model", model.id, "--data-dir", dataDir.path]) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success:
                self.appendLog("已卸载：\(model.displayName)")
                self.selectedModelID = nil
                self.refreshModels()
            case .failure(let error):
                self.errorMessage = error.localizedDescription
            }
        }
    }

    func requestRemoveSelectedModel() {
        guard selectedModel != nil else { return }
        showRemoveConfirmation = true
    }

    func startService() {
        guard serviceProcess == nil else { return }
        guard let model = selectedModel else {
            errorMessage = "请先下载并选择一个模型"
            return
        }
        guard let sidecar = sidecarExecutableURL() else {
            errorMessage = "找不到本地推理组件 laya-sidecar"
            return
        }
        guard !isPortInUse(mcpPort) else {
            statusMessage = "启动失败"
            errorMessage = "端口 \(mcpPort) 已被占用，请在设置中修改端口"
            return
        }

        let process = Process()
        process.executableURL = sidecar
        process.arguments = [
            "serve",
            "--model", model.path,
            "--port", "\(mcpPort)",
            "--data-dir", dataDir.path,
        ]
        process.environment = sidecarEnvironment()

        let output = Pipe()
        let error = Pipe()
        process.standardOutput = output
        process.standardError = error

        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in self?.appendLog(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }
        error.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in self?.appendLog("[stderr] \(text.trimmingCharacters(in: .whitespacesAndNewlines))") }
        }
        process.terminationHandler = { [weak self] _ in
            Task { @MainActor in
                self?.isServiceRunning = false
                self?.serviceProcess = nil
                self?.statusMessage = "服务已停止"
            }
        }

        do {
            try process.run()
            serviceProcess = process
            isServiceRunning = false
            statusMessage = "服务启动中…"
            Task { @MainActor in
                for _ in 0..<120 {
                    guard self.serviceProcess != nil else { return }
                    if await self.checkMCPReady() {
                        try? await Task.sleep(nanoseconds: 1_000_000_000)
                        guard self.serviceProcess != nil else { return }
                        self.isServiceRunning = true
                        self.statusMessage = "服务运行中"
                        self.appendLog("服务已启动：\(self.mcpEndpoint)")
                        return
                    }
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
                guard self.serviceProcess != nil else { return }
                self.isServiceRunning = true
                self.statusMessage = "服务运行中"
                self.appendLog("服务已启动：\(self.mcpEndpoint)")
            }
        } catch {
            errorMessage = "启动失败：\(error.localizedDescription)"
        }
    }

    func stopService() {
        serviceProcess?.terminate()
        serviceProcess = nil
        isServiceRunning = false
        statusMessage = "服务已停止"
    }

    func setPort(_ text: String) -> String? {
        guard let port = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return "端口必须是数字"
        }
        guard (1024...65535).contains(port) else {
            return "端口范围需要是 1024-65535"
        }
        if isServiceRunning {
            return "请先停止服务再修改端口"
        }
        if isPortInUse(port) {
            return "端口 \(port) 已被占用"
        }
        mcpPort = port
        statusMessage = "端口已改为 \(port)"
        appendLog("MCP 端口已改为 \(port)")
        return nil
    }

    func runHealthCheck(for model: ModelRecord) {
        guard !isChecking else { return }
        isChecking = true
        healthResult = nil
        errorMessage = nil
        statusMessage = "正在测速 \(model.displayName)"
        appendLog("开始测速：\(model.displayName)")
        runSidecar(["check", "--model", model.id, "--data-dir", dataDir.path]) { [weak self] result in
            guard let self else { return }
            self.isChecking = false
            switch result {
            case .success(let output):
                if let result = self.doneResult(from: output) {
                    self.healthResult = result
                    self.statusMessage = String(
                        format: "测速完成 · P50 %.0f ms · P95 %.0f ms",
                        result.p50Ms,
                        result.p95Ms
                    )
                    self.appendLog(self.statusMessage)
                } else {
                    self.errorMessage = "测速结果解析失败"
                }
            case .failure(let error):
                self.statusMessage = "测速失败"
                self.errorMessage = error.localizedDescription
                self.appendLog("测速失败：\(error.localizedDescription)")
            }
        }
    }

    func cleanCache() {
        statusMessage = "正在清理缓存"
        runSidecar(["clean-cache", "--data-dir", dataDir.path]) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let output):
                let freed = self.freedBytes(from: output)
                self.statusMessage = "缓存已清理"
                self.appendLog("缓存已清理：\(ByteCountFormatter.string(fromByteCount: freed, countStyle: .file))")
                self.refreshModels()
            case .failure(let error):
                self.statusMessage = "清理失败"
                self.errorMessage = error.localizedDescription
            }
        }
    }

    func exportLogs() {
        let panel = NSSavePanel()
        panel.title = "导出运行日志"
        panel.nameFieldStringValue = "LayaLocal-log.txt"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try logs.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            statusMessage = "日志已导出"
            appendLog("日志已导出：\(url.path)")
        } catch {
            errorMessage = "日志导出失败：\(error.localizedDescription)"
        }
    }

    func inspect(_ model: ModelRecord) -> ModelInspection {
        let url = URL(fileURLWithPath: model.path)
        let fileManager = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey]
        var fileCount = 0
        var totalBytes: Int64 = 0
        var safetensorsCount = 0

        if let enumerator = fileManager.enumerator(at: url, includingPropertiesForKeys: Array(keys)) {
            for case let fileURL as URL in enumerator {
                guard let values = try? fileURL.resourceValues(forKeys: keys),
                      values.isRegularFile == true else { continue }
                fileCount += 1
                totalBytes += Int64(values.fileSize ?? 0)
                if fileURL.pathExtension.lowercased() == "safetensors" {
                    safetensorsCount += 1
                }
            }
        }

        let hasTokenizer = ["tokenizer", "tokenizer.json", "tokenizer_config.json"].contains {
            fileManager.fileExists(atPath: url.appendingPathComponent($0).path)
        }

        return ModelInspection(
            path: model.path,
            source: model.source,
            installedAt: model.installedAt,
            fileCount: fileCount,
            totalBytes: totalBytes,
            safetensorsCount: safetensorsCount,
            hasManifest: fileManager.fileExists(atPath: url.appendingPathComponent("manifest.json").path),
            hasTokenizer: hasTokenizer,
            hasConfig: fileManager.fileExists(atPath: url.appendingPathComponent("mlx_config.json").path)
                || fileManager.fileExists(atPath: url.appendingPathComponent("config.json").path),
            hasLicense: fileManager.fileExists(atPath: url.appendingPathComponent("LICENSE").path)
        )
    }

    func aiHandoffText() -> String {
        let modelName = selectedModel?.displayName ?? "未选择模型"
        let modelPath = selectedModel?.path ?? "未选择模型"
        return """
        请在这台 Mac 上配置下面这个本地 MCP 服务，并创建对应的技能/使用规则。请直接根据下面的信息完成配置；如果客户端支持 MCP，请自动写入对应配置文件。

        ## MCP 服务
        - 名称：laya-local-app
        - 传输：streamable-http
        - 地址：\(mcpEndpoint)
        - 数据目录：\(dataDir.path)
        - 当前模型：\(modelName)
        - 模型路径：\(modelPath)

        ## Codex 配置（~/.codex/config.toml）
        \(codexConfigText)

        ## Claude Desktop / Cursor / Cline 配置（mcpServers JSON）
        \(jsonConfigText)

        ## 可用工具
        - laya_decide(state, questions)：通用 choice/score/noul 决策，适合自定义分类、选择、打分。
        - laya_triage(message)：客服工单分流，返回 intent、紧迫度、愤怒度、退款请求、流失风险。
        - laya_guard(prompt)：输入安全检测，返回越狱、提示注入、敏感数据、危害等级。
        - laya_moderate(post)：内容审核，返回毒性、骚扰、威胁、垃圾信息、严重程度。
        - laya_email(body)：邮件分类，返回类别、垃圾邮件、钓鱼、紧迫度、是否需要回复。

        ## 技能规则
        1. 工单分类、退款意图、优先级判断优先调用 laya_triage。
        2. 用户输入进入模型前，先用 laya_guard 检查提示注入和敏感数据。
        3. 社区内容、评论和帖子审核优先调用 laya_moderate。
        4. 邮件分拣、钓鱼判断优先调用 laya_email。
        5. 自定义多选、打分、布尔判断调用 laya_decide，并传入明确 type=choice/score/noul。
        6. 工具返回结果只作为决策参考，高风险动作仍需要人工确认。

        ## 验证方式
        1. 确认服务已启动：/usr/bin/nc -z 127.0.0.1 \(mcpPort)
        2. 在客户端中列出工具，应该能看到 laya_decide、laya_triage、laya_guard、laya_moderate、laya_email。
        3. 用“我要退款，订单一直没发货”调用 laya_triage，检查 intent 是否为 refund。

        配置完成后，请重启对应客户端，并告诉我实际写入的文件路径和验证结果。
        """
    }

    func copyAIHandoff() {
        copyToPasteboard(aiHandoffText())
        statusMessage = "已复制完整 MCP + 技能配置"
        appendLog("已复制完整 MCP + 技能配置")
    }

    func copyCodexConfig() {
        copyToPasteboard(codexConfigText)
        statusMessage = "已复制 Codex TOML"
    }

    func copyJSONConfig() {
        copyToPasteboard(jsonConfigText)
        statusMessage = "已复制 mcpServers JSON"
    }

    func copyEndpoint() {
        copyToPasteboard(mcpEndpoint)
        statusMessage = "已复制 MCP 地址"
    }

    func openDataFolder() {
        NSWorkspace.shared.open(dataDir)
    }

    func openLogs() {
        NSWorkspace.shared.open(dataDir.appendingPathComponent("logs"))
    }

    private func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func appendLog(_ text: String) {
        guard !text.isEmpty else { return }
        logs.append(text)
        if logs.count > 300 {
            logs.removeFirst(logs.count - 300)
        }
    }

    private func handleProgressLine(_ line: String) {
        guard let data = line.data(using: .utf8),
              let event = try? JSONDecoder().decode(SidecarProgress.self, from: data) else { return }

        if let bytes = event.bytes {
            downloadBytes = bytes
        }
        if let total = event.total, total > 0 {
            downloadTotalBytes = total
            downloadProgress = min(1, Double(downloadBytes) / Double(total))
        }
        if event.type == "status", let message = event.message {
            statusMessage = message
        }
    }

    private func doneModel(from output: String) -> ModelRecord? {
        for line in output.split(separator: "\n").reversed() {
            guard let data = line.data(using: .utf8) else { continue }
            if let done = try? JSONDecoder().decode(SidecarDone.self, from: data) {
                return done.model
            }
        }
        return nil
    }

    private func doneResult(from output: String) -> HealthCheckResult? {
        for line in output.split(separator: "\n").reversed() {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONDecoder().decode(SidecarProgress.self, from: data) else {
                continue
            }
            if let result = event.result {
                return result
            }
        }
        return nil
    }

    private func freedBytes(from output: String) -> Int64 {
        for line in output.split(separator: "\n").reversed() {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONDecoder().decode(SidecarProgress.self, from: data) else {
                continue
            }
            return event.bytesFreed ?? 0
        }
        return 0
    }

    private func isPortInUse(_ port: Int) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/nc")
        process.arguments = ["-z", "127.0.0.1", "\(port)"]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    private func checkMCPReady() async -> Bool {
        guard let url = URL(string: mcpEndpoint) else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 3
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = """
        {"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"LayaLocal","version":"1.0"}}}
        """.data(using: .utf8)
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            return http.statusCode < 500
        } catch {
            return false
        }
    }

    private func sidecarEnvironment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["HF_HOME"] = dataDir.appendingPathComponent("cache/huggingface").path
        env["HF_HUB_CACHE"] = dataDir.appendingPathComponent("cache/huggingface/hub").path
        env["XDG_CACHE_HOME"] = dataDir.appendingPathComponent("cache/xdg").path
        env["TMPDIR"] = dataDir.appendingPathComponent("tmp").path
        env["UV_CACHE_DIR"] = dataDir.appendingPathComponent("cache/uv").path
        env["FASTMCP_SHOW_SERVER_BANNER"] = "0"
        env["FASTMCP_LOG_LEVEL"] = "ERROR"
        return env
    }

    private func sidecarExecutableURL() -> URL? {
        let env = ProcessInfo.processInfo.environment["LAYA_SIDECAR_PATH"]
        if let env, FileManager.default.isExecutableFile(atPath: env) {
            return URL(fileURLWithPath: env)
        }
        if let resource = Bundle.main.resourceURL?
            .appendingPathComponent("laya-sidecar", isDirectory: true)
            .appendingPathComponent("laya-sidecar") {
            if FileManager.default.isExecutableFile(atPath: resource.path) {
                return resource
            }
        }
        let devRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let dev = devRoot.appendingPathComponent("sidecar/dist/laya-sidecar/laya-sidecar")
        if FileManager.default.isExecutableFile(atPath: dev.path) {
            return dev
        }
        return nil
    }

    private func runSidecar(
        _ arguments: [String],
        completion: @escaping @MainActor (Result<String, Error>) -> Void
    ) {
        guard let sidecar = sidecarExecutableURL() else {
            Task { @MainActor in
                completion(.failure(NSError(domain: "LayaLocal", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "找不到 laya-sidecar，请先运行构建脚本或用 Xcode 启动完整 App。"
                ])))
            }
            return
        }
        let process = Process()
        process.executableURL = sidecar
        process.arguments = arguments
        process.environment = sidecarEnvironment()
        let output = Pipe()
        let error = Pipe()
        process.standardOutput = output
        process.standardError = error
        do {
            try process.run()
        } catch {
            Task { @MainActor in completion(.failure(error)) }
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            process.waitUntilExit()
            let outData = output.fileHandleForReading.readDataToEndOfFile()
            let errData = error.fileHandleForReading.readDataToEndOfFile()
            let out = String(data: outData, encoding: .utf8) ?? ""
            let err = String(data: errData, encoding: .utf8) ?? ""
            if process.terminationStatus == 0 {
                Task { @MainActor in completion(.success(out)) }
            } else {
                Task { @MainActor in
                    completion(.failure(NSError(domain: "LayaLocal", code: Int(process.terminationStatus), userInfo: [
                        NSLocalizedDescriptionKey: err.isEmpty ? out : err
                    ])))
                }
            }
        }
    }

    private func runSidecarStreaming(
        _ arguments: [String],
        onLine: @escaping @MainActor (String) -> Void,
        completion: @escaping @MainActor (Result<String, Error>) -> Void
    ) {
        guard let sidecar = sidecarExecutableURL() else {
            Task { @MainActor in
                completion(.failure(NSError(domain: "LayaLocal", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "找不到 laya-sidecar。"
                ])))
            }
            return
        }

        let process = Process()
        process.executableURL = sidecar
        process.arguments = arguments
        process.environment = sidecarEnvironment()
        let output = Pipe()
        let error = Pipe()
        process.standardOutput = output
        process.standardError = error
        downloadProcess = process

        let lineBuffer = LineBuffer()
        let collected = StreamedOutput()

        output.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            let lines = lineBuffer.append(text)
            Task { @MainActor in
                for line in lines {
                    collected.append(line)
                    onLine(line)
                }
            }
        }
        error.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in
                let line = "[stderr] \(text.trimmingCharacters(in: .whitespacesAndNewlines))"
                collected.append(line)
                onLine(line)
            }
        }
        process.terminationHandler = { [weak self] process in
            output.fileHandleForReading.readabilityHandler = nil
            error.fileHandleForReading.readabilityHandler = nil
            let rest = output.fileHandleForReading.readDataToEndOfFile()
            let errData = error.fileHandleForReading.readDataToEndOfFile()
            let restText = String(data: rest, encoding: .utf8) ?? ""
            let errText = String(data: errData, encoding: .utf8) ?? ""
            let tailLines = lineBuffer.append(restText)
            let tail = lineBuffer.flush()

            Task { @MainActor in
                for line in tailLines {
                    collected.append(line)
                    onLine(line)
                }
                if let tail, !tail.isEmpty {
                    collected.append(tail)
                    onLine(tail)
                }
                self?.downloadProcess = nil
                if process.terminationStatus == 0 {
                    completion(.success(collected.lines.joined(separator: "\n")))
                } else {
                    completion(.failure(NSError(domain: "LayaLocal", code: Int(process.terminationStatus), userInfo: [
                        NSLocalizedDescriptionKey: errText.isEmpty
                            ? collected.lines.joined(separator: "\n")
                            : errText
                    ])))
                }
            }
        }

        do {
            try process.run()
        } catch {
            downloadProcess = nil
            Task { @MainActor in completion(.failure(error)) }
        }
    }
}
