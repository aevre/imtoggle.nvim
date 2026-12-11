local M = {}
local i18n = require("imtoggle.i18n")
local language = i18n.language(vim.env, vim.env.HOME)
local t = function(key, ...)
    return i18n.get(language, key, ...)
end

local function windows_layout(opts)
    local ffi = require("ffi")
    local bit = require("bit")
    ---@diagnostic disable-next-line: undefined-field
    local null = ffi.NULL
    ---@diagnostic disable-next-line: undefined-field
    local is_null = function(value)
        return value == nil or value == null
    end
    local method = opts.default_im or "1033"
    assert(type(method) == "string" and method:match("^%d+$"), t("default_im_decimal"))
    local locale = tonumber(method)
    assert(locale and locale > 0 and locale <= 65535, t("default_im_range"))
    ffi.cdef([[
        void *__stdcall GetForegroundWindow(void);
        unsigned long __stdcall GetWindowThreadProcessId(void *hwnd, unsigned long *process_id);
        void *__stdcall GetKeyboardLayout(unsigned long thread_id);
        int __stdcall PostMessageA(void *hwnd, unsigned int msg, uintptr_t wparam, intptr_t lparam);
    ]])
    local user32 = ffi.load("user32.dll")
    return function()
        local hwnd = user32.GetForegroundWindow()
        if is_null(hwnd) then
            return
        end
        local thread = user32.GetWindowThreadProcessId(hwnd, nil)
        if thread == 0 then
            return
        end
        local current = bit.band(tonumber(ffi.cast("uintptr_t", user32.GetKeyboardLayout(thread))) or 0, 0xffff)
        if current ~= locale and user32.PostMessageA(hwnd, 0x50, 0, locale) == 0 then
            vim.notify(t("windows_switch_failed"), vim.log.levels.WARN)
        end
    end
end

local function windows_ime()
    local ffi = require("ffi")
    local bit = require("bit")
    ---@diagnostic disable-next-line: undefined-field
    local null = ffi.NULL
    ---@diagnostic disable-next-line: undefined-field
    local is_null = function(value)
        return value == nil or value == null
    end
    ffi.cdef([[
        void *__stdcall GetForegroundWindow(void);
        void *__stdcall ImmGetDefaultIMEWnd(void *hwnd);
        intptr_t __stdcall SendMessageA(void *hwnd, unsigned int msg, uintptr_t wparam, intptr_t lparam);
    ]])
    local user32 = ffi.load("user32.dll")
    local imm32 = ffi.load("imm32.dll")

    return function()
        local hwnd = imm32.ImmGetDefaultIMEWnd(user32.GetForegroundWindow())
        if is_null(hwnd) then
            return
        end
        local mode = tonumber(user32.SendMessageA(hwnd, 0x283, 0x001, 0)) or 0
        -- 只清除 native 标志，保留全角、标点等其他转换状态。
        if bit.band(mode, 1) ~= 0 then
            user32.SendMessageA(hwnd, 0x283, 0x002, bit.band(mode, bit.bnot(1)))
        end
    end
end

local defaults = {
    ["im-select"] = { command = { "im-select.exe" }, method = "1033" },
    macism = { command = { "macism" }, method = "com.apple.keylayout.ABC" },
    fcitx5 = { command = { "fcitx5-remote" }, method = "keyboard-us" },
    fcitx = { command = { "fcitx-remote" }, method = "1" },
    ibus = { command = { "ibus", "engine" }, method = "xkb:us::eng" },
}

local function detect_backend()
    if vim.fn.has("win32") == 1 then
        return "windows-ime"
    elseif vim.fn.has("macunix") == 1 then
        return "macism"
    elseif vim.fn.has("wsl") == 1 then
        return "im-select"
    end
    for _, backend in ipairs({ "fcitx5", "ibus", "fcitx" }) do
        if vim.fn.executable(defaults[backend].command[1]) == 1 then
            return backend
        end
    end
    error(t("missing_linux_tool"))
end

local function command_switch(opts, backend)
    local config = defaults[backend]
    assert(config, t("unsupported_backend", backend))
    local command = opts.command or config.command
    if type(command) == "string" then
        command = { command }
    end
    assert(type(command) == "table" and #command > 0, t("command_invalid"))
    for _, arg in ipairs(command) do
        assert(type(arg) == "string" and arg ~= "", t("command_arg_invalid"))
    end
    assert(vim.fn.executable(command[1]) == 1, t("executable_missing", command[1]))
    local method = opts.default_im or config.method
    assert(type(method) == "string" and method ~= "", t("default_im_invalid"))
    if backend == "fcitx" then
        assert(method == "1" or method == "2", t("fcitx_default_invalid"))
    end

    local function run(args)
        local cmd = vim.list_extend(vim.deepcopy(command), args)
        local output = vim.fn.system(cmd)
        if vim.v.shell_error ~= 0 then
            vim.notify(t("command_failed", table.concat(cmd, " "), output), vim.log.levels.WARN)
            return nil
        end
        return vim.trim(output)
    end

    return function()
        local current = run(backend == "fcitx5" and { "-n" } or {})
        if not current or current == "" or current == method then
            return
        end
        if backend == "fcitx" then
            if current == "1" or current == "2" then
                run({ method == "1" and "-c" or "-o" })
            end
        elseif backend == "fcitx5" then
            run({ "-s", method })
        else
            run({ method })
        end
    end
end

---@param opts? imtoggle.Config
---@return imtoggle.Api
function M.setup(opts)
    opts = opts or {}
    assert(type(opts) == "table", t("invalid_options"))

    local group = vim.api.nvim_create_augroup("imtoggle", { clear = true })
    local backend = opts.backend or detect_backend()
    local switch
    if backend == "windows-ime" or backend == "windows-layout" then
        assert(vim.fn.has("win32") == 1, t("windows_only", backend))
        switch = backend == "windows-ime" and windows_ime() or windows_layout(opts)
    else
        switch = command_switch(opts, backend)
    end
    vim.api.nvim_create_autocmd({ "InsertLeave", "CmdlineLeave" }, {
        group = group,
        desc = t("switch_to_english"),
        callback = switch,
    })
    return M
end

return M
