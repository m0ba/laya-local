import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var state: AppState
    @State private var showAddSheet = false
    @State private var showDetailSheet = false
    @State private var showSettingsSheet = false
    @State private var showHelpSheet = false
    @State private var copiedHandoff = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            serviceCard
            modelCard
            endpointCard
            logCard
            footer
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: 283, height: 425, alignment: .top)
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $showAddSheet) {
            AddModelSheet()
                .environmentObject(state)
        }
        .sheet(isPresented: $showDetailSheet) {
            if let model = state.selectedModel {
                ModelDetailSheet(model: model)
                    .environmentObject(state)
            }
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheet()
                .environmentObject(state)
        }
        .sheet(isPresented: $showHelpSheet) {
            HelpSheet()
                .environmentObject(state)
        }
        .confirmationDialog(
            "确定要卸载选中的模型吗？",
            isPresented: $state.showRemoveConfirmation,
            titleVisibility: .visible
        ) {
            Button("卸载", role: .destructive) {
                state.removeSelectedModel()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("模型文件会从本机删除，之后可以重新下载或导入。")
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 21, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text("Laya Local")
                    .font(.system(size: 13, weight: .semibold))
                Text("本地决策模型")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Circle()
                .fill(state.isServiceRunning ? Color.green : Color.secondary.opacity(0.45))
                .frame(width: 6, height: 6)

            Button {
                showSettingsSheet = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("设置")
        }
        .frame(height: 30)
    }

    private var serviceCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(state.isServiceRunning ? "服务运行中" : "服务未启动")
                    .font(.system(size: 11, weight: .semibold))
                Spacer(minLength: 0)
                Text(state.statusMessage)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            if state.isDownloading {
                VStack(alignment: .leading, spacing: 5) {
                    ProgressView(value: state.downloadProgress ?? 0)
                        .progressViewStyle(.linear)
                    HStack(spacing: 6) {
                        Text(progressLabel)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Button("取消") {
                            state.cancelDownload()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
            } else if state.isImporting || state.isChecking {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.mini)
                    Text(state.statusMessage)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(height: 28)
            } else {
                Button {
                    state.isServiceRunning ? state.stopService() : state.startService()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: state.isServiceRunning ? "stop.fill" : "play.fill")
                        Text(state.isServiceRunning ? "停止服务" : "启动服务")
                    }
                    .font(.system(size: 12, weight: .medium))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(state.models.isEmpty)
            }
        }
        .compactCard()
    }

    private var modelCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label("模型", systemImage: "shippingbox")
                    .font(.system(size: 11, weight: .semibold))

                Text("\(state.models.count)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)

                Button(role: .destructive) {
                    state.requestRemoveSelectedModel()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(state.selectedModel == nil || state.isBusy)
                .help("卸载选中的模型")

                Button {
                    showDetailSheet = true
                } label: {
                    Image(systemName: "info.circle")
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(state.selectedModel == nil)
                .help("模型详情")

                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
                .help("添加本地或网络模型")
            }

            if state.models.isEmpty {
                Text("点击 + 添加模型")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .frame(height: 28)
            } else {
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(state.models) { model in
                            ModelRow(
                                model: model,
                                selected: model.id == state.selectedModelID
                            ) {
                                state.selectedModelID = model.id
                            }
                        }
                    }
                }
                .frame(maxHeight: 104)
            }
        }
        .compactCard()
    }

    private var endpointCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "link")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(state.mcpEndpoint)
                    .font(.system(size: 10, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
                Circle()
                    .fill(state.isServiceRunning ? Color.green : Color.secondary.opacity(0.45))
                    .frame(width: 6, height: 6)
            }

            Text(state.selectedModel?.displayName ?? "未选择模型")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .compactCard()
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: "terminal")
                    .font(.system(size: 10, weight: .medium))
                Text("日志")
                    .font(.system(size: 10, weight: .medium))
                Spacer(minLength: 0)
                Text("\(state.logs.count)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            if let error = state.errorMessage, !error.isEmpty {
                Text(error)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.red)
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(Array(state.logs.suffix(2).enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(height: 50, alignment: .top)
        .compactCard()
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Button {
                state.copyAIHandoff()
                copiedHandoff = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    copiedHandoff = false
                }
            } label: {
                Label(
                    copiedHandoff ? "已复制" : "复制给 AI",
                    systemImage: copiedHandoff ? "checkmark" : "sparkles"
                )
                .font(.system(size: 10))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

            Menu {
                Button("复制 Codex TOML") { state.copyCodexConfig() }
                Button("复制 mcpServers JSON") { state.copyJSONConfig() }
                Button("只复制 MCP 地址") { state.copyEndpoint() }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .controlSize(.small)
            .help("更多复制格式")

            Spacer(minLength: 0)

            Button {
                showHelpSheet = true
            } label: {
                Image(systemName: "questionmark.circle")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("帮助和关于")
        }
        .frame(height: 26)
    }

    private var progressLabel: String {
        if let progress = state.downloadProgress {
            return String(format: "%d%% · %@ / %@",
                          Int(progress * 100),
                          ByteCountFormatter.string(fromByteCount: state.downloadBytes, countStyle: .file),
                          ByteCountFormatter.string(fromByteCount: state.downloadTotalBytes, countStyle: .file))
        }
        if state.downloadBytes > 0 {
            return ByteCountFormatter.string(fromByteCount: state.downloadBytes, countStyle: .file)
        }
        return "准备下载…"
    }
}

private struct ModelRow: View {
    let model: ModelRecord
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary.opacity(0.6))
                    .frame(width: 16)

                VStack(alignment: .leading, spacing: 1) {
                    Text(model.displayName)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                    Text(model.sizeLabel)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                if selected {
                    Text("已选择")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .background(
                selected ? Color.accentColor.opacity(0.12) : Color.clear,
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct AddModelSheet: View {
    enum AddMode: String, CaseIterable, Identifiable {
        case network = "网络"
        case local = "本地"
        var id: String { rawValue }
    }

    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var mode: AddMode = .network
    @State private var localDirectory: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("添加模型")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 22, height: 22)
                        .background(.quaternary.opacity(0.5), in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("关闭")
            }

            Picker("", selection: $mode) {
                ForEach(AddMode.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if mode == .network {
                networkForm
            } else {
                localForm
            }
        }
        .padding(16)
        .frame(width: 310)
    }

    private var networkForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            recommendedGrid

            Text("Hugging Face 仓库 ID、模型地址或 zip/tar.gz 直链")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            TextField("aac6fef/laya-multilingual-mlx", text: $state.modelSource)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11, design: .monospaced))
                .controlSize(.small)

            Toggle("使用 hf-mirror.com", isOn: $state.useMirror)
                .toggleStyle(.checkbox)
                .font(.system(size: 11))

            HStack {
                Spacer(minLength: 0)
                Button {
                    state.downloadModel()
                    dismiss()
                } label: {
                    Label("下载", systemImage: "arrow.down.circle")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(state.isBusy)
            }
        }
    }

    private var recommendedGrid: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tint)
                Text("常用决策模型")
                    .font(.system(size: 11, weight: .semibold))
                Spacer(minLength: 0)
                Text("点击即填入")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                VStack(spacing: 5) {
                    ForEach(RecommendedModels.all) { item in
                        let selected = state.modelSource == item.repoID
                        Button {
                            state.modelSource = item.repoID
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 5) {
                                    Text(item.name)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .lineLimit(1)
                                    Text(item.sourceLabel)
                                        .font(.system(size: 8, weight: .medium))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(.quaternary.opacity(0.45), in: Capsule())
                                    Spacer(minLength: 0)
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(.tint)
                                    }
                                }

                                Text("\(item.sizeLabel) · \(item.contextLabel) · \(item.languageLabel)")
                                    .font(.system(size: 9))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)

                                Text(item.summary)
                                    .font(.system(size: 9))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .background(
                                selected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.035),
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 178)

            if let recommended = RecommendedModels.all.first(where: { $0.repoID == state.modelSource }) {
                Text("已选：\(recommended.repoID)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
        }
        .padding(8)
        .background(.quaternary.opacity(0.2), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var localForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("需要 Laya-MLX 格式：*.safetensors、tokenizer、mlx_config.json/config.json。")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                chooseDirectory()
            } label: {
                Label("选择文件夹…", systemImage: "folder.badge.plus")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if let localDirectory {
                Text(localDirectory.path)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            } else {
                Text("尚未选择文件夹")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            HStack {
                Spacer(minLength: 0)
                Button {
                    if let localDirectory {
                        state.importLocalModel(from: localDirectory)
                        dismiss()
                    }
                } label: {
                    Label("校验并导入", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(localDirectory == nil || state.isBusy)
            }
        }
    }

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.title = "选择本地模型文件夹"
        panel.prompt = "选择"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        if panel.runModal() == .OK {
            localDirectory = panel.url
        }
    }
}

private struct ModelDetailSheet: View {
    let model: ModelRecord

    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var inspection: ModelInspection?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(model.displayName)
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            if let inspection {
                VStack(alignment: .leading, spacing: 6) {
                    detailRow("路径", inspection.path)
                    detailRow("来源", inspection.source)
                    detailRow("大小", inspection.sizeLabel)
                    detailRow("文件", "\(inspection.fileCount) 个 · safetensors \(inspection.safetensorsCount) 个")
                    detailRow("组件", componentSummary(inspection))
                }
            } else {
                ProgressView()
                    .controlSize(.small)
            }

            Divider()

            HStack(spacing: 8) {
                Button {
                    state.runHealthCheck(for: model)
                } label: {
                    Label(state.isChecking ? "测速中…" : "模型测速", systemImage: "speedometer")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(state.isChecking)

                Button(role: .destructive) {
                    state.selectedModelID = model.id
                    state.requestRemoveSelectedModel()
                    dismiss()
                } label: {
                    Label("卸载", systemImage: "trash")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if let result = state.healthResult {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(format: "P50 %.1f ms · P95 %.1f ms · 平均 %.1f ms",
                                result.p50Ms, result.p95Ms, result.avgMs))
                        .font(.system(size: 11, weight: .medium))
                    ForEach(result.samples, id: \.name) { sample in
                        HStack {
                            Text(sample.name)
                            Spacer()
                            Text(String(format: "%.1f ms", sample.ms))
                        }
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(8)
                .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 7))
            }
        }
        .padding(16)
        .frame(width: 320)
        .onAppear {
            inspection = state.inspect(model)
        }
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 36, alignment: .leading)
            Text(value)
                .font(.system(size: 10, design: .monospaced))
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }

    private func componentSummary(_ inspection: ModelInspection) -> String {
        [
            inspection.hasConfig ? "config" : nil,
            inspection.hasTokenizer ? "tokenizer" : nil,
            inspection.hasManifest ? "manifest" : nil,
            inspection.hasLicense ? "LICENSE" : nil,
        ].compactMap { $0 }.joined(separator: " · ")
    }
}

private struct SettingsSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var portText = ""
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("设置")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("MCP 端口")
                    .font(.system(size: 11, weight: .medium))
                HStack(spacing: 8) {
                    TextField("8742", text: $portText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                        .frame(width: 90)
                        .controlSize(.small)
                    Button("保存") {
                        if let error = state.setPort(portText) {
                            message = error
                        } else {
                            message = "已保存"
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(state.isServiceRunning)
                }
                if let message {
                    Text(message)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            HStack(spacing: 8) {
                Button {
                    state.exportLogs()
                } label: {
                    Label("导出日志", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    state.cleanCache()
                } label: {
                    Label("清理缓存", systemImage: "trash.slash")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Text("清理缓存不会删除模型，只清理下载缓存和临时文件。")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 310)
        .onAppear {
            portText = String(state.mcpPort)
        }
    }
}

private struct HelpSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var closeHovered = false

    private let repositoryURL = URL(string: "https://github.com/m0ba/laya-local-app")!

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 58, height: 58)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Laya Local")
                        .font(.system(size: 17, weight: .semibold))
                    Text("本地决策模型 macOS App")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text("v\(versionText)")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.quaternary.opacity(0.4), in: Capsule())
                }

                Spacer(minLength: 0)

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(closeHovered ? Color.primary : Color.secondary)
                        .frame(width: 26, height: 26)
                        .background(
                            Circle()
                                .fill(closeHovered ? Color.primary.opacity(0.14) : Color.primary.opacity(0.06))
                        )
                        .overlay {
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.09))
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .onHover { closeHovered = $0 }
                .help("关闭")
            }

            infoSection("程序信息") {
                infoRow("person", "作者", "m0ba")
                repoRow
                infoRow("doc.text", "许可", "App MIT · Laya/Laya-MLX Apache-2.0")
            }

            infoSection("本机数据") {
                infoRow("folder", "目录", state.dataDir.path)
                Text("模型、缓存和日志都保存在这里，不会散落到其他目录。")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("快捷操作")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    quickAction("复制地址", "doc.on.doc") {
                        copyToPasteboard(repositoryURL.absoluteString)
                    }
                    quickAction("复制版本", "info.circle") {
                        copyToPasteboard("Laya Local \(versionText) · https://github.com/m0ba/laya-local-app")
                    }
                }

                HStack(spacing: 8) {
                    quickAction("数据目录", "folder") {
                        state.openDataFolder()
                    }
                    quickAction("查看日志", "doc.text.magnifyingglass") {
                        state.openLogs()
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 390)
    }

    private var versionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.7.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        if let build, !build.isEmpty {
            return "\(short) (\(build))"
        }
        return short
    }

    private func quickAction(
        _ title: String,
        _ icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 10, weight: .medium))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.regular)
    }

    private var repoRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: "link")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 14)
            Text("仓库")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(width: 36, alignment: .leading)
            Link("github.com/m0ba/laya-local-app", destination: repositoryURL)
                .font(.system(size: 9.5, design: .monospaced))
                .lineLimit(1)
            Spacer(minLength: 0)
            Button {
                NSWorkspace.shared.open(repositoryURL)
            } label: {
                Label("打开", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
    }

    private func infoSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.18), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func infoRow(_ icon: String, _ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 14)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(width: 36, alignment: .leading)
            Text(value)
                .font(.system(size: 9.5, design: .monospaced))
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }

    private func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

private struct RecommendedModel: Identifiable {
    let id: String
    let repoID: String
    let name: String
    let sourceLabel: String
    let sizeLabel: String
    let contextLabel: String
    let languageLabel: String
    let summary: String
}

private enum RecommendedModels {
    static let all: [RecommendedModel] = [
        RecommendedModel(
            id: "multilingual",
            repoID: "aac6fef/laya-multilingual-mlx",
            name: "Laya 多语言",
            sourceLabel: "官方",
            sizeLabel: "约 678 MB",
            contextLabel: "1024 tokens",
            languageLabel: "多语言",
            summary: "通用决策，适合中文、英文和多语言工单分类"
        ),
        RecommendedModel(
            id: "chinese",
            repoID: "ZLHAOOO/laya-mlx-zh",
            name: "Laya 中文微调",
            sourceLabel: "社区",
            sizeLabel: "约 678 MB",
            contextLabel: "1024 tokens",
            languageLabel: "中文 / 英文",
            summary: "中文场景增强，适合中文退款、意图和分类任务"
        ),
        RecommendedModel(
            id: "typed",
            repoID: "aac6fef/laya-typed-decisions-mlx",
            name: "Laya 类型化决策",
            sourceLabel: "官方",
            sizeLabel: "约 846 MB",
            contextLabel: "1024 tokens",
            languageLabel: "英文",
            summary: "类型化选择、打分、布尔决策，适合结构化路由"
        ),
        RecommendedModel(
            id: "base",
            repoID: "aac6fef/laya-mlx",
            name: "Laya 英文基础",
            sourceLabel: "官方",
            sizeLabel: "约 850 MB",
            contextLabel: "512 tokens",
            languageLabel: "英文",
            summary: "英文基础版，上下文较短，适合轻量英文场景"
        ),
    ]
}

private extension View {
    func compactCard() -> some View {
        self
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06))
            }
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        Text(state.isServiceRunning ? "服务运行中" : "服务未启动")
        Divider()
        Button {
            state.isServiceRunning ? state.stopService() : state.startService()
        } label: {
            Label(
                state.isServiceRunning ? "停止服务" : "启动服务",
                systemImage: state.isServiceRunning ? "stop.fill" : "play.fill"
            )
        }
        Button {
            state.openDataFolder()
        } label: {
            Label("打开数据目录", systemImage: "folder")
        }
        Divider()
        Button("退出 Laya Local", systemImage: "power") {
            state.stopService()
            NSApplication.shared.terminate(nil)
        }
    }
}
