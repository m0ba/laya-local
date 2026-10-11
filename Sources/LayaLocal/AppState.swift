import AppKit
import Combine
import Foundation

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
    @Published var logs: [String] = []
    @Published var errorMessage: String?
    @Published var showRemoveConfirmation = false

    let dataDir: URL
    private var serviceProcess: Process?
    private var outputPipe: Pipe?
    private var errorPipe: Pipe?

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
        "http://127.0.0.1:8742/mcp"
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
        errorMessage = nil
        statusMessage = "正在下载 \(source)"
        appendLog("开始下载：\(source)")
        var args = ["download", "--model", source, "--data-dir", dataDir.path]
        if useMirror {
            args.append("--mirror")
        }
        runSidecar(args) { [weak self] result in
            guard let self else { return }
            self.isDownloading = false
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

    func importLocalModel(from url: URL) {
        isImporting = true
        errorMessage = nil
        statusMessage = "正在导入 \(url.lastPathComponent)"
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
        statusMessage = "正在卸载 \(model.name)"
        runSidecar(["remove", "--model", model.id, "--data-dir", dataDir.path]) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success:
                self.appendLog("已卸载：\(model.name)")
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
        let process = Process()
        process.executableURL = sidecar
        process.arguments = ["serve", "--model", model.path, "--port", "8742", "--data-dir", dataDir.path]
        process.environment = sidecarEnvironment()

        let output = Pipe()
        let error = Pipe()
        outputPipe = output
        errorPipe = error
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
            isServiceRunning = true
            statusMessage = "服务运行中"
            appendLog("服务已启动：\(mcpEndpoint)")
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

    func copyMCPConfig() {
        let snippet = """
        [mcp_servers.laya-local-app]
        url = "\(mcpEndpoint)"
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(snippet, forType: .string)
        statusMessage = "MCP 配置已复制"
    }

    func openDataFolder() {
        NSWorkspace.shared.open(dataDir)
    }

    func openLogs() {
        NSWorkspace.shared.open(dataDir.appendingPathComponent("logs"))
    }

    private func appendLog(_ text: String) {
        guard !text.isEmpty else { return }
        logs.append(text)
        if logs.count > 300 {
            logs.removeFirst(logs.count - 300)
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
}
