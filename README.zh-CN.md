# tern-magpie

[English](README.md) · 简体中文

在 [Tern](https://build.stencil.so/tern) 侧栏查看每个 [Magpie](https://usemagpie.ai/zh/) 账号的剩余额度和重置倒计时。预付费账号还可以查看余额。

![左侧是 Tern 侧栏中的剩余额度和余额，右侧是 Magpie 设置，第二个 Codex 账号只勾选了 7 天额度](screenshots/zh.png)

每个额度周期单独显示一行。以第一行为例，`5h` 表示额度周期为 5 小时，`84%` 表示剩余额度，`3h` 表示距离重置还有 3 小时。

## 使用条件

- 额度面板仅支持 Tern 的「侧栏」布局或已开启垂直标签的布局，显示在侧栏底部。
- Magpie 已添加至少一个账号，且本地网关正在运行。

## 安装

以下两种方式任选一种。

### 在线安装（推荐）

如果已安装 Git，打开终端，运行以下命令即可。

```sh
tern plugin install github.com/xiaowine/tern-magpie
```

### 下载 ZIP 安装（无需 Git）

1. 在本项目的 GitHub 页面点击 **Code → Download ZIP**，下载后解压。
2. 打开解压后的 `tern-magpie-main` 文件夹，确认能看到 `plugin.toml` 文件。
3. 在这个文件夹里打开终端，运行下面的命令。记得保留末尾的 `.`，它代表当前文件夹。

```sh
tern plugin install .
```

## 使用

- **选择账号和周期**。点击齿轮，勾选要显示的账号和额度周期，然后点击**保存**。选择**全选**后，今后添加的账号也会自动显示。
- **刷新额度**。侧栏每 30 秒读取一次 Magpie 缓存。点击刷新按钮可强制刷新全部账号，包括已隐藏的账号。30 秒内重复刷新时，Magpie 可能沿用缓存。
- **显示或隐藏面板**。按 `Ctrl+Shift+P`（macOS 为 `⌘K`）打开命令面板，搜索 `Magpie`，选择 **Magpie · 显示或隐藏侧栏额度**。也可以在这里打开设置或刷新额度。

插件跟随系统语言，中文系统显示简体中文，其他系统显示英文。
