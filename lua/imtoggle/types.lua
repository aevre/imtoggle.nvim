---@class imtoggle.Config
---@field backend? "windows-ime"|"windows-layout"|"im-select"|"macism"|"fcitx5"|"ibus"|"fcitx" System input method backend.
---@field command? string|string[] Executable path, or command and fixed arguments for external backends.
---@field default_im? string English input source ID. On Windows windows-layout accepts a decimal Windows language ID such as "1033".

---@class imtoggle.Api
---@field setup fun(opts?: imtoggle.Config): imtoggle.Api

return {}
