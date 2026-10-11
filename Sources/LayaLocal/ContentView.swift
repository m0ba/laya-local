import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 300)
        } detail: {
            detail
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Laya Local")
                        .font(.headline)
                    Text("Apple Silicon 决策模型")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)

            List(selection: $state.selectedModelID) {
                Section("已安装模型") {
                    if state.models.isEmpty {
                        Text("还没有下载模型")
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(state.models) { model in
                            ModelRow(model: model)
                                .tag(model.id)
                        }
                    }
                }
            }
            .listStyle(.sidebar)

            VStack(spacing: 8) {
                Button {
                    state.refreshModels()
                } label: {
                    Label("刷新列表", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .padding(14)
        }
    }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                modelSection
                serviceSection
                logSection
            }
            .padding(28)
            .frame(maxWidth: 760, alignment: .leading)
        }
        .background(Color(nsColor: .controlBackgroundColor))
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
            Text("模型文件会从本机删除，之后可以重新下载。")
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.tint.opacity(0.12))
                    .frame(width: 56, height: 56)
                Image(systemName: "sparkles")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.tint)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("本地决策模型")
                    .font(.system(size: 24, weight: .semibold))
                Text("离线运行，模型、缓存、日志全部保存在 Application Support。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            StatusPill(running: state.isServiceRunning)
        }
    }

    private var modelSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                TextField("Hugging Face 地址或仓库 ID", text: $state.modelSource)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))

                HStack {
                    Toggle("使用 hf-mirror.com", isOn: $state.useMirror)
                        .toggleStyle(.checkbox)
                    Spacer()
                    Button {
                        state.downloadModel()
                    } label: {
                        Label("下载模型", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(state.isDownloading)

                    Button(role: .destructive) {
                        state.requestRemoveSelectedModel()
                    } label: {
                        Label("卸载", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .disabled(state.selectedModel == nil || state.isDownloading)
                }

                if state.isDownloading {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("下载中，请稍候…")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(6)
        } label: {
            Label("模型管理", systemImage: "shippingbox")
        }
    }

    private var serviceSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(state.isServiceRunning ? "服务运行中" : "服务未启动")
                            .font(.headline)
                        Text(state.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        state.isServiceRunning ? state.stopService() : state.startService()
                    } label: {
                        Label(
                            state.isServiceRunning ? "停止服务" : "启动服务",
                            systemImage: state.isServiceRunning ? "stop.fill" : "play.fill"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                }

                Divider()

                HStack(spacing: 12) {
                    Label(state.mcpEndpoint, systemImage: "link")
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        state.copyMCPConfig()
                    } label: {
                        Label("复制 MCP 配置", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                }

                HStack {
                    Button {
                        state.openDataFolder()
                    } label: {
                        Label("打开数据目录", systemImage: "folder")
                    }
                    .buttonStyle(.bordered)
                    Button {
                        state.openLogs()
                    } label: {
                        Label("查看日志", systemImage: "doc.text.magnifyingglass")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(6)
        } label: {
            Label("本地服务", systemImage: "bolt.horizontal.circle")
        }
    }

    private var logSection: some View {
        GroupBox {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(state.logs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(4)
                }
                .frame(minHeight: 120, maxHeight: 180)
                .onChange(of: state.logs.count) { _, _ in
                    if let last = state.logs.indices.last {
                        proxy.scrollTo(last, anchor: .bottom)
                    }
                }
            }
        } label: {
            Label("运行日志", systemImage: "terminal")
        }
    }
}

struct ModelRow: View {
    let model: ModelRecord

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "cube.box")
                .foregroundStyle(.tint)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.name)
                    .lineLimit(1)
                Text(model.sizeLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
    }
}

struct StatusPill: View {
    let running: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(running ? Color.green : Color.secondary.opacity(0.55))
                .frame(width: 8, height: 8)
            Text(running ? "运行中" : "未启动")
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(0.55), in: Capsule())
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
