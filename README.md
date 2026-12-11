# imtoggle.nvim

Automatically switch to English input when leaving Insert or Command-line mode in Neovim. Supports Windows, macOS, and Linux.

[简体中文](README.zh-CN.md)

## Platforms and requirements

| Platform | Default backend                               | External dependency                                      |
| -------- | --------------------------------------------- | -------------------------------------------------------- |
| Windows  | `windows-ime` (Microsoft IME conversion mode) | None; `windows-layout` is also built in                  |
| macOS    | `macism`                                      | Install `macism` separately                              |
| Linux    | Detects Fcitx5, IBus, or Fcitx                | Install and run the corresponding input method framework |
| WSL      | `im-select`                                   | An `im-select.exe` executable accessible from WSL        |

## Installation

```lua
{
    "aevre/imtoggle.nvim",
    config = function()
        require("imtoggle").setup()
    end,
}
```

## Windows

Native Windows defaults to `windows-ime`. This preserves the original behavior: it switches Microsoft IME between Chinese and English conversion modes without changing the selected input method. No external binary is needed.

To switch Windows keyboard layouts, use the built-in LuaJIT FFI backend:

```lua
require("imtoggle").setup({
    backend = "windows-layout",
    default_im = "1033", -- English (United States) Windows language ID
})
```

The target layout must already be installed. This backend sends a Win32 layout-change request using the language ID; it cannot distinguish layouts sharing an ID or select a full IME ID. It does not switch Microsoft IME's internal Chinese/English conversion mode. `1033` is English (United States).

For full input method IDs, install [im-select.exe](https://github.com/daipeihust/im-select) yourself and provide its path:

```lua
require("imtoggle").setup({
    backend = "im-select",
    command = "C:/Tools/im-select.exe",
    default_im = "1033",
})
```

The plugin does not download `im-select.exe`. Native Windows layout switching is built in; selecting a full IME ID still requires the external tool. WSL defaults to `im-select` and requires the executable to be accessible from WSL.

## macOS

macOS **requires `macism` to be installed separately**. The plugin does not bundle or download it. With Homebrew:

```sh
brew tap laishulu/homebrew
brew install macism
macism
macism com.apple.keylayout.ABC
```

The default English input source is `com.apple.keylayout.ABC`. Set `default_im` to the ID reported by `macism` if your system uses another input source:

```lua
require("imtoggle").setup({ default_im = "com.apple.keylayout.ABC" })
```

## Linux

Install and run an input method framework. Automatic detection checks Fcitx5, IBus, then Fcitx. Select `backend` explicitly if you have more than one installed.

| `backend` | Required command | Default `default_im` | Behavior                               |
| --------- | ---------------- | -------------------- | -------------------------------------- |
| `fcitx5`  | `fcitx5-remote`  | `keyboard-us`        | Switch to the US keyboard input method |
| `ibus`    | `ibus`           | `xkb:us::eng`        | Switch to the US English engine        |
| `fcitx`   | `fcitx-remote`   | `1`                  | Disable the input method               |

```lua
require("imtoggle").setup() -- or { backend = "fcitx5" }
```

## Configuration

- `backend`: `windows-ime`, `windows-layout`, `im-select`, `macism`, `fcitx5`, `ibus`, or `fcitx`. Native Windows defaults to `windows-ime`; macOS to `macism`; Linux auto-detects; WSL defaults to `im-select`.
- `default_im`: English input source/layout ID as a string. See platform defaults above.
- `command`: override an external command with an executable path or an argument list, for example `{ "/usr/bin/ibus", "engine" }`. The IBus command must include `engine`. The built-in Windows backends do not use this option.

The plugin switches on `InsertLeave` and `CmdlineLeave`. It does not restore the previous input method when entering Insert mode.

## Localization

Error messages and autocmd descriptions are available in Simplified Chinese and English. Locale selection checks Neovim's `LC_ALL`, `LC_MESSAGES`, `~/.config/locale.conf`, `LANG`, then `/etc/locale.conf`. A `zh_*` locale selects Simplified Chinese; other locales use English. Restart Neovim after changing the locale.

## Development

```sh
make check
```

Use `.luarc.json.example` as the LuaLS configuration template. The machine-specific `.luarc.json` is ignored by Git.
