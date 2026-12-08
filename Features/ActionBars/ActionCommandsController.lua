local Bars = BootyActionBars
local Controller = {}
Bars.Modules.ActionCommands = Controller

function Controller.Create(dependencies)
    local api = {}
    local RefreshView = dependencies.Settings.Refresh
    local SyncEngine = dependencies.synchronize
    function api.SetTrialEnabled(value)
        if not dependencies.Lifecycle.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local store = Bars.Database.Ensure()
        if not store then return false, "BootyActionBars settings are unavailable." end
        store.trialBarEnabled = value == true
        local ok, failure = SyncEngine()
        RefreshView()
        return ok, failure
    end
    function api.SetCustomBar(id, enabled)
        if not dependencies.Lifecycle.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        if not Bars.Services.BarConfig.ValidID(id) or type(enabled) ~= "boolean" then
            return false, "Choose an additional bar from 2 to 10 and show or hide it."
        end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        if (store.customBars[id] == true) == enabled then return true end
        -- The user's choice is durable; activation errors still stop the engine
        -- and retain that choice for repair/reload rather than reporting success.
        store.customBars[id] = enabled and true or nil
        local ok, reason = SyncEngine()
        RefreshView()
        return ok, reason
    end

    function api.SetMainBarShown(value)
        if not dependencies.Lifecycle.IsAvailable() or type(value) ~= "boolean" then
            return false, "Choose whether to show Action Bar 1."
        end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        if store.mainBarShown == value then return true end
        store.mainBarShown = value
        local ok, reason = SyncEngine()
        RefreshView()
        return ok, reason
    end

    return api
end
