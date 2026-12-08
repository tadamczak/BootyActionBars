local Bars = BootyActionBars
local APIs = Bars.Core.Composition.Create()
local Runtime = Bars.Core.Compatibility.Create(APIs)
Bars.Core.Runtime = Runtime
Bars.IsNativeBarGuard = Bars.APIs.NativeBar.IsGuardScript

function Bars.GetQuickMenu(host)
    return {{text = "Action Bars", icon = "list", enabled = Runtime.IsAvailable(),
        action = function() return host.OpenView("actionbars") end}}
end

-- Explicit inspection only. The optional observer owns wrapping and timing;
-- asking for targets never creates gameplay frames or activates the engine.
function Bars.GetProfilingTargets()
    return APIs.Engine.GetProfilingTargets(Bars.version, APIs.Lifecycle.IsStopped())
end

Bars.Product = {
    id = "actionbars", name = "BootyActionBars", title = "BootyActionBars",
    version = Bars.version, apiVersion = Bars.API_VERSION, namespace = Bars,
    Initialize = Runtime.Initialize, OnHostReady = Runtime.OnHostReady,
    GetDatabase = Bars.Database.Ensure,
    views = {{id = "actionbars", label = "Action Bars", icon = "list",
        create = Runtime.CreateView, IsAvailable = Runtime.IsAvailable,
        width = 560, height = 520, minWidth = 350, minHeight = 480}},
    GetQuickMenu = Bars.GetQuickMenu, GetSettings = Bars.GetSettings,
    GetProfilingTargets = Bars.GetProfilingTargets,
    BeginSettingsBatch = Runtime.BeginSettingsBatch, EndSettingsBatch = Runtime.EndSettingsBatch,
    OnSettingsProfileApplied = Runtime.OnSettingsProfileApplied,
    Stop = Runtime.Stop, Start = Runtime.Start, IsBusy = Runtime.IsBusy,
}
local registered, failure = BootyLib.RegisterProduct(Bars.Product)
if not registered then BootyLib.Print(failure) end
SlashCmdList = SlashCmdList or {}
SLASH_BOOTYACTIONBARS1, SLASH_BOOTYACTIONBARS2 = "/bab", "/bootyactionbars"
SlashCmdList.BOOTYACTIONBARS = function(command)
    command = string.lower(string.gsub(string.gsub(command or "", "^%s+", ""), "%s+$", ""))
    return Runtime.Open(command)
end
