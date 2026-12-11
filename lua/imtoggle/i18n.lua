local M = {}

local messages = {
    en = {
        invalid_options = "setup options must be a table",
        unsupported_backend = "unsupported backend: %s",
        windows_only = "backend %s is only available on native Windows",
        default_im_decimal = "default_im must be a decimal Windows language ID string",
        default_im_range = "default_im must be between 1 and 65535",
        windows_switch_failed = "Windows input method switch request failed",
        missing_linux_tool = "no Linux input method tool found; install fcitx5-remote, ibus, or fcitx-remote",
        command_invalid = "command must be an executable string or non-empty argument list",
        command_arg_invalid = "command arguments must be non-empty strings",
        executable_missing = "executable not found: %s",
        default_im_invalid = "default_im must be a non-empty string",
        fcitx_default_invalid = "Fcitx default_im must be 1 (disabled) or 2 (enabled)",
        command_failed = "command failed: %s\n%s",
        switch_to_english = "Switch to English input",
    },
    zh_cn = {
        invalid_options = "setup 参数必须是 table",
        unsupported_backend = "不支持的 backend: %s",
        windows_only = "%s 后端仅支持原生 Windows",
        default_im_decimal = "default_im 必须是十进制 Windows 语言 ID 字符串",
        default_im_range = "default_im 必须在 1 到 65535 之间",
        windows_switch_failed = "Windows 输入法切换请求失败",
        missing_linux_tool = "未找到 Linux 输入法工具，请安装 fcitx5-remote、ibus 或 fcitx-remote",
        command_invalid = "command 必须是命令字符串或非空参数列表",
        command_arg_invalid = "command 参数必须是非空字符串",
        executable_missing = "找不到可执行文件: %s",
        default_im_invalid = "default_im 必须是非空字符串",
        fcitx_default_invalid = "Fcitx 的 default_im 只能是 1（关闭）或 2（激活）",
        command_failed = "命令执行失败: %s\n%s",
        switch_to_english = "切换到英文输入状态",
    },
}

local function from_file(path)
    if not path then
        return nil
    end
    local file = io.open(path, "r")
    if not file then
        return nil
    end
    local values = {}
    for line in file:lines() do
        local key, value = line:match("^%s*(L[A-Z_]+)%s*=%s*[\"']?([^\"'%s#]+)")
        if key then
            values[key] = value
        end
    end
    file:close()
    return values.LC_ALL or values.LC_MESSAGES or values.LANG
end

function M.language(env, home, system_path)
    local locale = (env.LC_ALL ~= "" and env.LC_ALL)
        or (env.LC_MESSAGES ~= "" and env.LC_MESSAGES)
        or from_file(home and (home .. "/.config/locale.conf"))
        or (env.LANG ~= "" and env.LANG)
        or from_file(system_path or "/etc/locale.conf")
    return type(locale) == "string" and locale:lower():match("^zh") and "zh_cn" or "en"
end

function M.get(language, key, ...)
    local message = messages[language][key]
    if select("#", ...) > 0 then
        return message:format(...)
    end
    return message
end

return M
