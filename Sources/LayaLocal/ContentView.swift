import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var state: AppState
    @State private var showAddSheet = false
    @State private var copiedConfig = false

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

            Text(state.isServiceRunning ? "服务运行中" : "服务未启动")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(state.isServiceRunning ? Color.green : Color.secondary)
        }
        .frame(height: 30)
    }

    private var serviceCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Label(
                    state.isServiceRunning ? "运行中" : "未启动",
                    systemImage: state.isServiceRunning ? "bolt.fill" : "bolt.slash"
                )
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(state.isServiceRunning ? Color.green : Color.secondary)

                Spacer(minLength: 0)

                Text(state.statusMessage)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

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
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
                .help("添加本地或网络模型")
            }

            if state.isBusy {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.mini)
                    Text(state.statusMessage)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(height: 28)
            } else if state.models.isEmpty {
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
                Text("127.0.0.1:8742")
                    .font(.system(size: 10, design: .monospaced))
                    .textSelection(.enabled)
                    .help(state.mcpEndpoint)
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
                state.copyMCPConfig()
                copiedConfig = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    copiedConfig = false
                }
            } label: {
                Label(
                    copiedConfig ? "已复制" : "复制 MCP",
                    systemImage: copiedConfig ? "checkmark" : "doc.on.doc"
                )
                .font(.system(size: 10))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Spacer(minLength: 0)

            Button {
                state.openDataFolder()
            } label: {
                Image(systemName: "folder")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("打开数据目录")

            Button {
                state.openLogs()
            } label: {
                Image(systemName: "doc.text.magnifyingglass")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("打开日志")
        }
        .frame(height: 26)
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
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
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
        .frame(width: 300)
    }

    private var networkForm: some View {
        VStack(alignment: .leading, spacing: 10) {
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

    private var localForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("选择包含 *.safetensors 的本地模型文件夹。")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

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
                    Label("导入", systemImage: "square.and.arrow.down")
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
