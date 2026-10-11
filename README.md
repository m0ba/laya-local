# Laya Local

<img src="docs/icon.png" width="96" alt="Laya Local icon">

一个给 Apple Silicon Mac 使用的原生本地决策模型 App。安装后只需要三步：
输入 Hugging Face 模型地址、点击下载、点击启动服务。

![Laya Local](docs/screenshot.png)

推荐模型卡片会显示模型大小、上下文长度、语言和适用场景：

![推荐模型](docs/recommend-models.png)

帮助页可以查看版本、作者、仓库、许可证和本机数据目录：

![帮助页](docs/help.png)

窗口是紧凑的单列布局，实际大小固定为约 `10cm × 16cm`，不占桌面空间。

## 给小白的使用步骤

1. 打开 `LayaLocal.app`。
2. 点击模型区域的 `+`。
3. 选择“网络”，地址保持默认：`aac6fef/laya-multilingual-mlx`。
4. 国内网络建议保留“使用 hf-mirror.com”勾选，然后点击“下载”。
5. 也可以选择“本地”，导入已经存在的本地模型文件夹。
6. 回到主界面，选中模型，点击“启动服务”。
7. 点击“复制给 AI”，把完整 MCP 配置、工具说明和技能规则直接发给 AI 客户端。

本地 MCP 地址：

```text
http://127.0.0.1:8742/mcp
```

## 文件都在哪里

模型、下载缓存、日志和临时文件全部隔离在：

```text
~/Library/Application Support/LayaLocal/
├── models/
├── cache/
├── logs/
└── tmp/
```

不会把模型散落到 `~/.cache/huggingface`。点击 App 里的“打开数据目录”可以
直接看到。卸载模型只删除该模型目录。

## Features

- Add a network model from a Hugging Face repository ID, URL, or archive.
- Import a local Laya-MLX model folder with validation.
- Keep multiple models and remember the selected one.
- Show download progress with a cancel button.
- Run a built-in model speed and health check.
- Detect port conflicts and let the user change the MCP port.
- Show model details, file counts, and required components.
- Copy a complete AI handoff prompt with MCP config and skill rules.
- Export logs and clean download caches.
- Show a curated list of compatible Laya decision models with size, context,
  language, source, and use-case details.
- Start and stop the local MCP service.
- Menu bar controls.

## Requirements

- Apple Silicon Mac (M1 or newer)
- macOS 14 or newer
- Xcode Command Line Tools or Xcode for Swift builds
- `uv`

Intel Macs are not supported for local MLX inference.

## 本机构建（不需要签名或公证）

```bash
cd apps/laya-local-app
./scripts/build-local.sh
./scripts/verify-local.sh
```

Outputs:

```text
build/LayaLocal.app
build/LayaLocal.dmg
```

本机构建使用 ad-hoc 签名，不需要 Developer ID，也不需要 Apple 公证。
如果 App 在另一台 Mac 上被 Gatekeeper 拦截，右键点击 App 选择“打开”，
或者执行：

```bash
xattr -cr /Applications/LayaLocal.app
```

## 用 GitHub Actions 打包

把本目录推到私有仓库后，`.github/workflows/build-macos.yml` 会在
`macos-15` Apple Silicon runner 上自动完成：

1. 安装 `uv`
2. 冻结 Python sidecar
3. 编译 Swift App
4. 组装 `.app` 和 `.dmg`
5. 验证签名、sidecar 和 DMG
6. 上传 `LayaLocal-macos-arm64` artifact

如果本机已经有 `GH_TOKEN`，可以直接创建私有仓库并推送：

```bash
GH_TOKEN=你的_GitHub_Token ./scripts/publish-github.sh
```

默认仓库名是 `m0ba/laya-local-app`，也可以用
`LAYALOCAL_REPO=owner/name` 覆盖。不要把 Token 写进文件。

## 发布到 GitHub Release

推送 `v*` 标签后，`.github/workflows/release-macos.yml` 会自动构建并把
DMG 上传到 GitHub Release：

```bash
GH_TOKEN=你的_GitHub_Token ./scripts/release-github.sh 1.0.0
```

这会创建 `v1.0.0` 标签，Actions 跑完后 Release 里会出现：

```text
LayaLocal-1.0.0.dmg
```

## 模型地址

默认模型：

```text
aac6fef/laya-multilingual-mlx
```

也支持：

```text
https://huggingface.co/aac6fef/laya-multilingual-mlx
```

还可以输入直接指向 zip 或 tar.gz 的 HTTP(S) 地址；压缩包解压后必须包含
`model.safetensors`。

## MCP

服务启动后，可以在 Codex 中注册：

```bash
codex mcp add laya-local-app --url http://127.0.0.1:8742/mcp
```

可用工具：

```text
laya_decide
laya_triage
laya_guard
laya_moderate
laya_email
```

## Licensing

The app code is MIT. Laya and Laya-MLX are Apache-2.0. See
`THIRD_PARTY_LICENSES.md`. The app downloads model files at the user's request
and stores them in Application Support.
