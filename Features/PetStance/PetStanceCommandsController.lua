local Bars = BootyActionBars
local Controller = {}
Bars.Modules.PetStanceCommands = Controller

-- Bind once at startup; runtime methods retain their original identities and state.
function Controller.Attach(Runtime, context)
    local state = context.state
    local RefreshView = context.RefreshView
    local SyncEngine = context.SyncEngine

    function Runtime.SetSpecialBar(kind, enabled)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        if (kind ~= "pet" and kind ~= "stance") or type(enabled) ~= "boolean" then return false, "Choose pet or stance and on or off." end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        if (store.specialBars[kind] == true) == enabled then return true end
        store.specialBars[kind] = enabled and true or nil
        Bars.Core.Engine.MarkLayoutChanged()
        local ok, reason = SyncEngine()
        RefreshView()
        return ok, reason
    end
end
