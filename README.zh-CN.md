# imtoggle.nvim

Neovim 在离开插入模式或命令行模式时自动切换到英文输入，支持 Windows、macOS 和 Linux。

[English](README.md)

| 平台    | 默认后端                                  | 是否需要额外工具                    |
| ------- | ----------------------------------------- | ----------------------------------- |
| Windows | `windows-ime`（仅切微软拼音的中英文状态） | 不需要；`windows-layout` 同样内置   |
| macOS   | `macism`                                  | **需要另外安装** `macism`           |
| Linux   | 自动检测 `fcitx5`、`ibus`、`fcitx`        | 需要安装并运行对应输入法框架        |
| WSL     | `im-select`                               | 需要可从 WSL 运行的 `im-select.exe` |

## 安装

```lua
{
    "aevre/imtoggle.nvim",
    config = function()
        require("imtoggle").setup()
    end,
}
```

## Windows

Windows 默认 `windows-ime`，保留原有行为：直接控制微软输入法中英文状态，不切换已选输入法，不需要额外程序。

如需切换不同的**键盘布局**（例如英语 US 键盘和另一套布局），使用 LuaJIT FFI 调用 Win32 API，Neovim 自带的 LuaJIT 即可，无需安装或下载 exe：

```lua
require("imtoggle").setup({
    backend = "windows-layout",
    default_im = "1033", -- 英语（美国）布局的十进制 Windows 语言 ID
})
```

目标键盘布局须已安装；此后端按语言 ID 发送切换请求，不能区分共享同一语言 ID 的不同布局或完整 IME ID，也不会切换微软拼音内部的中英文模式。布局语言 ID 可在 Windows 的语言设置中查看；`1033` 是英语（美国）。

如果需要按完整的输入法 ID 切换、而不仅是布局 ID，可以安装 [im-select.exe](https://github.com/daipeihust/im-select)，设置：

```lua
require("imtoggle").setup({
    backend = "im-select",
    command = "C:/Tools/im-select.exe",
    default_im = "1033",
})
```

原生 Windows 不会自动安装或下载 `im-select.exe`，因为常见切换需求可由系统 API 满足；复杂输入法的完整 ID 选择仍依赖此工具。

## macOS

macOS **需要额外安装** [macism](https://github.com/laishulu/macism)，插件不内置也不下载它。确保 Neovim 能在 `PATH` 中找到 `macism`：

```sh
brew tap laishulu/homebrew
brew install macism
macism
macism com.apple.keylayout.ABC
```

默认输入源为 `com.apple.keylayout.ABC`。其它英语输入源可将 `macism` 输出的 ID 配置为 `default_im`：

```lua
require("imtoggle").setup({ default_im = "com.apple.keylayout.ABC" })
```

## Linux

需先安装并运行一种输入法框架。自动检测顺序为 Fcitx5、IBus、Fcitx；有多个框架时请用 `backend` 指定实际使用的框架。

| `backend` | 依赖命令        | 默认 `default_im` | 行为                         |
| --------- | --------------- | ----------------- | ---------------------------- |
| `fcitx5`  | `fcitx5-remote` | `keyboard-us`     | 切到英语键盘输入法           |
| `ibus`    | `ibus`          | `xkb:us::eng`     | 切到英语键盘引擎             |
| `fcitx`   | `fcitx-remote`  | `1`               | 关闭输入法，进入直接输入状态 |

```lua
require("imtoggle").setup() -- 也可以明确指定 { backend = "fcitx5" }
```

## 配置

- `backend`：`windows-ime`、`windows-layout`、`im-select`、`macism`、`fcitx5`、`ibus` 或 `fcitx`。原生 Windows 默认 `windows-ime`，macOS 默认 `macism`，Linux 自动检测；WSL 默认 `im-select`。
- `default_im`：要切换至的英文输入法/布局 ID，字符串。各后端的默认值见上表及平台说明。
- `command`：覆盖外部工具命令，可为路径字符串或参数列表，例如 `{ "/usr/bin/ibus", "engine" }`。`ibus` 命令需要包含 `engine` 参数。内置的 `windows-ime`、`windows-layout` 不使用此项。

插件仅在 `InsertLeave` 和 `CmdlineLeave` 切换输入状态，不在进入插入模式时恢复上一个输入法。

## 语言

报错和警告支持简体中文、英文。依次读取 Neovim 进程的 `LC_ALL`、`LC_MESSAGES`、用户的 `~/.config/locale.conf`、`LANG`，最后读取 `/etc/locale.conf`。`zh_*` 使用简体中文，其他语言使用英文。更改系统语言后重新启动 Neovim 即可生效。

## 开发

```sh
make check
```

LuaLS 配置参考的 `.luarc.json.example`；本地 `.luarc.json` 默认由 Git 忽略，可按本机 Neovim runtime 路径调整。
