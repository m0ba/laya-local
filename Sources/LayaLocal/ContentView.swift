import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var state: AppState
    @State private var showSettings = false
    @State private var copiedConfig = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            serviceCard
            modelCard
            endpointCard
            footer
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(width: 170, height: 256, alignment: .top)
        .background(Color(nsColor: .windowBackgroundColor))
        .confirmationDialog(
            "确定要卸载选中的模型吗？",
            isPresented: $state.showRemoveConfirmation,
            titleVisibility: .visible
        ) {
            Button("卸载", role: .destructive) {
                state.removeSelectedModel()
                showSettings = false
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("模型文件会从本机删除，之后可以重新下载。")
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 17, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)
                .frame(width: 18)

            Text("Laya Local")
                .font(.system(size: 12, weight: .semibold))

            Spacer(minLength: 0)

            Circle()
                .fill(state.isServiceRunning ? Color.green : Color.secondary.opacity(0.5))
                .frame(width: 6, height: 6)
        }
        .frame(height: 22)
    }

    private var serviceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(state.isServiceRunning ? "服务运行中" : "服务未启动")
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 0)

                Text(state.statusMessage)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Button {
                state.isServiceRunning ? state.stopService() : state.startService()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: state.isServiceRunning ? "stop.fill" : "play.fill")
                    Text(state.isServiceRunning ? "停止服务" : "启动服务")
                }
                .font(.system(size: 11, weight: .medium))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.mini)
            .disabled(state.models.isEmpty)
        }
        .compactCard()
    }

    private var modelCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: "cube.box")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.tint)
                    .frame(width: 16)

                Text(state.selectedModel?.displayName ?? "未安装模型")
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(state.selectedModel?.id ?? "未安装模型")

                Spacer(minLength: 0)

                Button {
                    showSettings.toggle()
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("管理模型")
                .popover(isPresented: $showSettings, arrowEdge: .trailing) {
                    settingsPopover
                }
            }

            if let error = state.errorMessage, !error.isEmpty {
                Text(error)
                    .font(.system(size: 9))
                    .foregroundStyle(.red)
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 4) {
                    Text(state.selectedModel?.sizeLabel ?? "未安装")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Text(state.selectedModel == nil ? "点设置下载" : "模型已就绪")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .compactCard()
    }

    private var settingsPopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("模型管理")
                .font(.system(size: 12, weight: .semibold))

            TextField("Hugging Face 地址或仓库 ID", text: $state.modelSource)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 10, design: .monospaced))
                .controlSize(.mini)

            Toggle("使用 hf-mirror.com", isOn: $state.useMirror)
                .toggleStyle(.checkbox)
                .font(.system(size: 10))

            HStack(spacing: 6) {
                Button {
                    state.downloadModel()
                } label: {
                    Label("下载", systemImage: "arrow.down.circle")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
                .font(.system(size: 10))
                .disabled(state.isDownloading)

                Spacer(minLength: 0)

                Button(role: .destructive) {
                    state.requestRemoveSelectedModel()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(state.selectedModel == nil || state.isDownloading)
                .help("卸载模型")
            }

            Text("模型、缓存和日志只保存在 Application Support。")
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(width: 188)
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
            .controlSize(.mini)

            Spacer(minLength: 0)

            Button {
                state.openDataFolder()
            } label: {
                Image(systemName: "folder")
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .help("打开数据目录")

            Button {
                state.openLogs()
            } label: {
                Image(systemName: "doc.text.magnifyingglass")
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .help("打开日志")
        }
        .frame(height: 22)
    }

    private var endpointCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: "link")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)

                Text("127.0.0.1:8742")
                    .font(.system(size: 10, design: .monospaced))
                    .textSelection(.enabled)
                    .help(state.mcpEndpoint)

                Spacer(minLength: 0)

                Text(state.isServiceRunning ? "在线" : "离线")
                    .font(.system(size: 9))
                    .foregroundStyle(state.isServiceRunning ? Color.green : Color.secondary)
            }

            Text(state.logs.last ?? "等待操作")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .compactCard()
    }
}

private extension View {
    func compactCard() -> some View {
        self
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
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
