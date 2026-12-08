local Bars = BootyActionBars
local Profiling = {}
Bars.Modules.ActionBarsProfiling = Profiling

-- The observer receives scalar status and existing model references through
-- owner queries. No action cache/view/state table crosses this contract.
function Profiling.Create(options)
    local api = {}
    function api.GetTargets(productVersion, runtimeStopped)
        local active, requested, subscribed, revision, configuredCount, activeCount = options.getStatus()
        local Engine = options.owner
        local targets = {{kind = "function", owner = Engine, key = "HandleEvent",
            name = "Action bar events", parameters = 2, results = 0}}
        local initialized = false
        local configured, specialConfigured = configuredCount or 0, 0
        local store = BootyActionBarsDB
        if type(store) == "table" then
            configured = 0
            for _, id in ipairs(Bars.Services.BarConfig.CustomIDs) do if Bars.Services.BarMerging.Shown(store, id) then configured = configured + 1 end end
            for _, id in ipairs({7, 8}) do if Bars.Services.BarMerging.Shown(store, id) then specialConfigured = specialConfigured + 1 end end
        end
        for _, barId in ipairs(Bars.Services.BarConfig.OrdinaryIDs) do
            if options.hasView(barId) then
                initialized = true
                for index = 1, 12 do
                    local model = options.getModel(barId, index)
                    if model then
                        local name = barId == 1 and "Cooldown " .. index or "Bar " .. Bars.Services.BarConfig.Page(barId) .. " cooldown " .. index
                        targets[table.getn(targets) + 1] = {kind = "script", frame = model,
                            script = "OnUpdateModel", name = name, parameters = 0, results = 0}
                    end
                end
            end
        end
        return {contractVersion = 1, productVersion = productVersion,
            active = active == true, requested = requested == true,
            subscribed = subscribed == true, framesInitialized = initialized,
            customRevision = revision or 0,
            customConfiguredCount = configured,
            customActiveCount = activeCount or 0,
            specialConfiguredCount = specialConfigured,
            runtimeStopped = runtimeStopped == true,
            settingsEnabled = type(BootyActionBarsDB) == "table" and BootyActionBarsDB.trialBarEnabled == true,
            targets = targets}
    end

    return api
end
Bars.APIs = Bars.APIs or {}
Bars.APIs.ActionBarsProfiling = {Create = Profiling.Create}
