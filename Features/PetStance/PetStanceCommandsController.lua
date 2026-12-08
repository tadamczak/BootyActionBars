local Bars = BootyActionBars
local Controller = {}
Bars.Modules.PetStanceCommands = Controller

function Controller.Create(dependencies)
    local api = {}
    local RefreshView = dependencies.Settings.Refresh
    local SyncEngine = dependencies.synchronize

    function api.SetSpecialBar(kind, enabled)
        if not dependencies.Lifecycle.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        if (kind ~= "pet" and kind ~= "stance") or type(enabled) ~= "boolean" then return false, "Choose pet or stance and on or off." end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        if (store.specialBars[kind] == true) == enabled then return true end
        store.specialBars[kind] = enabled and true or nil
        Bars.APIs.Engine.MarkLayoutChanged()
        local ok, reason = SyncEngine()
        RefreshView()
        return ok, reason
    end
    return api
end
