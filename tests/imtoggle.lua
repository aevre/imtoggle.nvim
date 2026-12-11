package.path = "./lua/?.lua;" .. package.path

local real_vim = vim
local real_ffi = package.loaded.ffi
local state
local checks = 0

local function equal(actual, expected)
    assert(real_vim.deep_equal(actual, expected), vim.inspect(actual) .. " ~= " .. vim.inspect(expected))
    checks = checks + 1
end

local function reset(os, binaries)
    state = { os = os, binaries = binaries or {}, calls = {}, notices = {}, current = "chinese", callbacks = {} }
    _G.vim = {
        env = { LC_ALL = "zh_CN.UTF-8" },
        fn = {
            has = function(name)
                return name == state.os and 1 or 0
            end,
            executable = function(name)
                return state.binaries[name] and 1 or 0
            end,
            system = function(cmd)
                table.insert(state.calls, cmd)
                vim.v.shell_error = state.exit_code or 0
                return state.current
            end,
        },
        api = {
            nvim_create_augroup = function(name, opts)
                equal(name, "imtoggle")
                equal(opts.clear, true)
                state.callbacks = {}
                return 1
            end,
            nvim_create_autocmd = function(events, opts)
                equal(events, { "InsertLeave", "CmdlineLeave" })
                equal(opts.group, 1)
                equal(
                    opts.desc,
                    vim.env.LC_ALL == "en_US.UTF-8" and "Switch to English input" or "切换到英文输入状态"
                )
                table.insert(state.callbacks, opts.callback)
            end,
        },
        v = { shell_error = 0 },
        log = real_vim.log,
        notify = function(message, level)
            equal(level, vim.log.levels.WARN)
            table.insert(state.notices, message)
        end,
        trim = real_vim.trim,
        deepcopy = real_vim.deepcopy,
        list_extend = real_vim.list_extend,
        inspect = real_vim.inspect,
        validate = real_vim.validate,
    }
end

local function fire()
    equal(#state.callbacks, 1)
    state.callbacks[1]()
end

local function fails(opts, pattern)
    local ok, err = pcall(require("imtoggle").setup, opts)
    equal(ok, false)
    assert(tostring(err):find(pattern, 1, true), tostring(err))
    equal(#state.callbacks, 0)
end

local function test()
    local i18n = require("imtoggle.i18n")
    local home = real_vim.fn.tempname()
    real_vim.fn.mkdir(home .. "/.config", "p")
    local file = assert(io.open(home .. "/.config/locale.conf", "w"))
    file:write('# user locale\nLANG="zh_CN.UTF-8"\n')
    file:close()
    equal(i18n.language({ LANG = "en_US.UTF-8" }, home), "zh_cn")
    equal(i18n.language({ LC_MESSAGES = "en_US.UTF-8", LANG = "zh_CN.UTF-8" }, home), "en")
    equal(i18n.language({ LC_ALL = "zh_CN.UTF-8", LC_MESSAGES = "en_US.UTF-8" }, home), "zh_cn")
    equal(i18n.language({ LC_ALL = "", LC_MESSAGES = "", LANG = "" }, home), "zh_cn")
    equal(i18n.language({ LANG = "ja_JP.UTF-8" }, nil, "/no/such/locale.conf"), "en")
    equal(i18n.get("en", "command_invalid"), "command must be an executable string or non-empty argument list")
    equal(i18n.get("zh_cn", "unsupported_backend", "xyz"), "不支持的 backend: xyz")
    local system_file = real_vim.fn.tempname()
    file = assert(io.open(system_file, "w"))
    file:write("LC_MESSAGES=zh_CN.UTF-8\nLANG=en_US.UTF-8\n")
    file:close()
    equal(i18n.language({}, nil, system_file), "zh_cn")
    os.remove(system_file)
    os.remove(home .. "/.config/locale.conf")
    real_vim.fn.delete(home, "rf")
    local plugin = require("imtoggle")

    for _, case in ipairs({
        { os = "macunix", binary = "macism", query = { "macism" }, switch = { "macism", "com.apple.keylayout.ABC" } },
        { os = "wsl", binary = "im-select.exe", query = { "im-select.exe" }, switch = { "im-select.exe", "1033" } },
        {
            os = "unix",
            binary = "fcitx5-remote",
            query = { "fcitx5-remote", "-n" },
            switch = { "fcitx5-remote", "-s", "keyboard-us" },
        },
        { os = "unix", binary = "ibus", query = { "ibus", "engine" }, switch = { "ibus", "engine", "xkb:us::eng" } },
    }) do
        reset(case.os, { [case.binary] = true })
        plugin.setup()
        fire()
        equal(state.calls, { case.query, case.switch })
        state.calls = {}
        state.current = case.switch[#case.switch]
        fire()
        equal(state.calls, { case.query })
    end

    reset("win32", { ["im-select.exe"] = true })
    plugin.setup({ backend = "im-select" })
    fire()
    equal(state.calls, { { "im-select.exe" }, { "im-select.exe", "1033" } })

    reset("unix", { ["fcitx-remote"] = true })
    plugin.setup()
    state.current = "2\n"
    fire()
    equal(state.calls, { { "fcitx-remote" }, { "fcitx-remote", "-c" } })
    state.calls = {}
    state.current = "0"
    fire()
    equal(state.calls, { { "fcitx-remote" } })
    plugin.setup({ default_im = "2" })
    state.calls = {}
    state.current = "1"
    fire()
    equal(state.calls, { { "fcitx-remote" }, { "fcitx-remote", "-o" } })

    reset("unix", { ["fcitx5-remote"] = true, ibus = true, ["/tmp/tool with spaces"] = true })
    local cmd = { "/tmp/tool with spaces", "--flag" }
    plugin.setup({ backend = "fcitx5", command = cmd, default_im = "english" })
    fire()
    equal(
        state.calls,
        { { "/tmp/tool with spaces", "--flag", "-n" }, { "/tmp/tool with spaces", "--flag", "-s", "english" } }
    )
    equal(cmd, { "/tmp/tool with spaces", "--flag" })
    plugin.setup({ backend = "ibus" })
    state.calls = {}
    fire()
    equal(state.calls, { { "ibus", "engine" }, { "ibus", "engine", "xkb:us::eng" } })
    plugin.setup()
    state.calls = {}
    fire()
    equal(state.calls[1], { "fcitx5-remote", "-n" })

    reset("macunix", { ["/tmp/macism"] = true })
    plugin.setup({ command = "/tmp/macism" })
    for _, output in ipairs({ "", "  \n" }) do
        state.current = output
        state.calls = {}
        fire()
        equal(state.calls, { { "/tmp/macism" } })
    end
    state.exit_code = 1
    state.current = "command failed"
    state.calls = {}
    fire()
    equal(#state.calls, 1)
    equal(#state.notices, 1)

    reset("unix")
    fails(nil, "未找到 Linux 输入法工具")
    fails({ backend = "other" }, "不支持的 backend")
    fails({ backend = "windows-ime" }, "仅支持原生 Windows")
    fails({ backend = "macism" }, "找不到可执行文件")
    fails({ backend = "macism", command = {} }, "command 必须")
    fails({ backend = "macism", command = { 42 } }, "command 参数")
    reset("macunix", { macism = true, ["fcitx-remote"] = true })
    fails({ default_im = 1033 }, "default_im 必须")
    fails({ backend = "fcitx", default_im = "invalid" }, "只能是")

    -- 真实 FFI 解析声明；模拟 DLL，避免测试环境依赖 Windows。
    local ffi = require("ffi")
    local null = ffi.cast("void*", 0)
    local mode, written = 1025, nil
    ---@type any
    local hwnd = 42
    local locale, posted = 1033, nil
    local foreground = 0
    package.loaded.ffi = {
        NULL = null,
        cdef = ffi.cdef,
        cast = ffi.cast,
        load = function(name)
            if name == "imm32.dll" then
                return {
                    ImmGetDefaultIMEWnd = function(window)
                        equal(window, foreground)
                        return hwnd
                    end,
                }
            end
            equal(name, "user32.dll")
            return {
                GetForegroundWindow = function()
                    foreground = foreground + 1
                    return foreground
                end,
                GetWindowThreadProcessId = function(window)
                    equal(window, foreground)
                    return 1
                end,
                GetKeyboardLayout = function(thread)
                    equal(thread, 1)
                    return ffi.cast("void*", locale or 1033)
                end,
                PostMessageA = function(window, message, wparam, value)
                    equal(window, foreground)
                    equal(message, 0x50)
                    equal(wparam, 0)
                    posted = tonumber(value)
                    return 1
                end,
                SendMessageA = function(window, message, operation, value)
                    equal(window, hwnd)
                    equal(message, 0x283)
                    if operation == 1 then
                        equal(value, 0)
                        return mode
                    end
                    equal(operation, 2)
                    written = value
                end,
            }
        end,
    }
    reset("win32")
    plugin.setup()
    fire()
    equal(written, 1024)
    mode, written = 0, nil
    fire()
    equal(written, nil)
    mode = 1
    fire()
    equal(written, 0)
    hwnd, written = null, nil
    fire()
    equal(written, nil)
    -- 不同后端均不依赖旧模块名。
    reset("win32")
    hwnd = 42
    plugin.setup({ backend = "windows-layout", default_im = "2052" })
    fire()
    equal(posted, 2052)
    foreground, posted = 0, nil
    locale = 2052
    fire()
    equal(posted, nil)
    locale = 1033
    foreground, posted = 0, nil
    fire()
    equal(posted, 2052)
    reset("win32")
    local function fails_windows_layout(opts, pattern)
        local ok, err = pcall(plugin.setup, opts)
        equal(ok, false)
        assert(tostring(err):find(pattern, 1, true), tostring(err))
        equal(#state.callbacks, 0)
    end
    reset("win32")
    fails_windows_layout({ backend = "windows-layout", default_im = "invalid" }, "十进制")
    fails_windows_layout({ backend = "windows-layout", default_im = "0" }, "1 到 65535")
    -- FFI 声明和自动命令均支持重复初始化。
    plugin.setup({ backend = "windows-ime" })
    equal(#state.callbacks, 1)

    reset("unix")
    vim.env.LC_ALL = "en_US.UTF-8"
    local english = dofile("./lua/imtoggle/init.lua")
    local ok, err = pcall(english.setup, { backend = "macism" })
    equal(ok, false)
    assert(tostring(err):find("executable not found: macism", 1, true), tostring(err))
end

local ok, err = xpcall(test, debug.traceback)
_G.vim = real_vim
package.loaded.ffi = real_ffi
if not ok then
    error(err)
end
print("imtoggle: " .. checks .. " checks passed")
