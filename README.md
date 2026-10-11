<p align="center">
  <img src="docs/icon.png" width="88" alt="Laya Local icon">
</p>

<h1 align="center">Laya Local</h1>

<p align="center">
  在 Apple Silicon Mac 上本地运行决策模型的原生 macOS App
</p>

<p align="center">
  <code>macOS 14+</code>
  <code>Apple Silicon</code>
  <code>MCP</code>
  <code>本地推理</code>
</p>

## 简介

Laya Local 把模型下载、模型管理、本地 MCP 服务和 AI 客户端配置放进一个
约 `10cm × 16cm` 的原生窗口里。模型和推理都在本机运行，数据不会上传到
服务器。

适合这些场景：

- 客服工单分流、意图识别、退款判断和优先级判断
- 用户输入安全检查、提示注入检测
- 社区内容审核、垃圾信息识别
- 邮件分类、钓鱼邮件识别
- 给 Codex、Claude、Cursor、Cline 等客户端提供本地 MCP 工具

## 功能特性

- 网络添加模型：支持 Hugging Face 仓库 ID、模型地址和 zip/tar.gz 直链
- 本地导入模型：导入前校验 `*.safetensors`、tokenizer 和配置文件
- 多模型管理：下载、导入、切换、卸载，并记住上次选择
- 下载体验：显示进度百分比，可随时取消
- 模型测速：真实运行 5 个决策场景，返回 P50、P95 和平均延迟
- 端口管理：检测端口占用，并允许修改 MCP 端口
- 模型详情：查看路径、来源、大小、文件数和组件完整性
- 一键复制：生成包含 MCP 配置、工具说明和技能规则的完整 AI 交接文本
- 日志与缓存：导出日志、清理下载缓存，不删除模型
- 推荐模型：显示模型大小、上下文长度、语言和适用场景
- 菜单栏控制：快速启动或停止本地服务

## 界面预览

<table>
<tr>
<td align="center" width="33%">
<img src="docs/screenshot.png" width="260" alt="主界面"><br>
主界面
</td>
<td align="center" width="33%">
<img src="docs/recommend-models.png" width="260" alt="推荐模型"><br>
推荐模型
</td>
<td align="center" width="33%">
<img src="docs/help.png" width="260" alt="帮助页"><br>
帮助页
</td>
</tr>
</table>

## 快速开始

1. 从 [Releases](https://github.com/m0ba/laya-local-app/releases) 下载
   `LayaLocal-1.7.0.dmg`。
2. 打开 DMG，把 `LayaLocal.app` 拖到 `Applications`。
3. 打开 App，点击模型区域的 `+`。
4. 保持默认模型 `aac6fef/laya-multilingual-mlx`，国内网络建议勾选
   `使用 hf-mirror.com`，然后点击“下载”。
5. 回到主界面，选中模型并点击“启动服务”。
6. 点击“复制给 AI”，把完整配置和技能规则发给你的 AI 客户端。

本地 MCP 地址：

```text
http://127.0.0.1:8742/mcp
```

## 推荐模型

| 模型 | 大小 | 上下文 | 语言 | 说明 |
| --- | ---: | ---: | --- | --- |
| `aac6fef/laya-multilingual-mlx` | 约 678 MB | 1024 tokens | 多语言 | 官方多语言模型，适合中文、英文和通用工单分类 |
| `ZLHAOOO/laya-mlx-zh` | 约 678 MB | 1024 tokens | 中文 / 英文 | 社区中文微调，适合中文退款、意图和分类任务 |
| `aac6fef/laya-typed-decisions-mlx` | 约 846 MB | 1024 tokens | 英文 | 官方类型化决策，适合 choice/score/noul 路由 |
| `aac6fef/laya-mlx` | 约 850 MB | 512 tokens | 英文 | 官方英文基础版，适合轻量英文场景 |

## 数据目录

模型、下载缓存、日志和临时文件全部隔离在：

```text
~/Library/Application Support/LayaLocal/
├── models/
├── cache/
├── logs/
└── tmp/
```

不会把模型散落到 `~/.cache/huggingface`。卸载模型只删除对应的模型目录。

## MCP 工具

服务启动后，可以在 Codex 中注册：

```bash
codex mcp add laya-local-app --url http://127.0.0.1:8742/mcp
```

可用工具：

| 工具 | 用途 |
| --- | --- |
| `laya_decide` | 通用 choice、score、noul 决策 |
| `laya_triage` | 工单分流、退款请求、紧迫度和流失风险 |
| `laya_guard` | 越狱、提示注入、敏感数据和危害等级检测 |
| `laya_moderate` | 毒性、骚扰、威胁、垃圾信息和严重程度 |
| `laya_email` | 邮件分类、钓鱼、垃圾邮件、紧迫度和回复需求 |

## 本机构建

本地测试不需要签名或公证：

```bash
cd apps/laya-local-app
./scripts/build-local.sh
./scripts/verify-local.sh
```

输出：

```text
build/LayaLocal.app
build/LayaLocal.dmg
build/LayaLocal-<版本>.dmg
```

如果 App 在另一台 Mac 上被 Gatekeeper 拦截，右键点击 App 选择“打开”，
或者执行：

```bash
xattr -cr /Applications/LayaLocal.app
```

## 发布流程

推送到 `main` 会触发：

```text
.github/workflows/build-macos.yml
```

它会在 `macos-15` Apple Silicon runner 上构建、验证并上传 artifact。

推送 `v*` 标签会触发：

```text
.github/workflows/release-macos.yml
```

它会自动构建并把 DMG 上传到 GitHub Release：

```bash
GH_TOKEN=你的_GitHub_Token ./scripts/release-github.sh 1.7.0
```

Release 产物：

```text
LayaLocal-<版本>.dmg
```

## 许可证

App 代码使用 MIT License。Laya 和 Laya-MLX 使用 Apache-2.0，
详见 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。

模型文件由用户主动下载，并保存在本机 Application Support 目录。
