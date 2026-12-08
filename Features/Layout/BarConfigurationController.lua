local Bars = BootyActionBars
local Controller = {}
Bars.Modules.BarConfiguration = Controller

function Controller.Create(dependencies)
    local api = {}
    local syncing = false
    local RefreshGroups = dependencies.refreshGroups
    local RefreshView = dependencies.Settings.Refresh
    local CallLifecycle = dependencies.call

    local SyncNative = dependencies.NativeVisibility.Sync
    local function SyncSpecial(active)
        local controller = Bars.APIs.SpecialBars
        if not controller then return true end
        if active then return controller.Enable() end
        return controller.Disable()
    end
    local function EngineActivity(active)
        -- Native ownership and layout cleanup must both run even if one fails.
        local specialOK, specialFailure = CallLifecycle(SyncSpecial, active)
        local nativeOK, nativeFailure = CallLifecycle(SyncNative)
        local editorOK, editorFailure = CallLifecycle(Bars.APIs.Editor.OnActivity, active)
        local utilities = Bars.APIs.NativeUtilityBars
        if utilities and not active then
            local ended, reason = CallLifecycle(utilities.SetEditing, false, false)
            if not ended and editorOK then editorOK, editorFailure = false, reason end
        end
        if not specialOK then return false, specialFailure end
        if not editorOK then return false, editorFailure end
        -- A rejected native lease is already reported and leaves valid trial bars
        -- usable. Restoration errors still fail inactive cleanup.
        if not nativeOK and (not active or dependencies.NativeVisibility.GetUtilityFailure()) then return false, nativeFailure end
        return true
    end
    local function SyncEngineBody()
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        dependencies.Lifecycle.AcceptStore(store)
        dependencies.Layout.ConfigureStore(store)
        dependencies.NativeVisibility.ConfigureStore(store)
        if Bars.APIs.BarGroups then
            local ok, reason = Bars.APIs.BarGroups.Configure(store)
            if not ok then return false, reason end
            ok, reason = Bars.APIs.BarGroups.Release()
            if not ok then return false, reason end
        end
        if Bars.APIs.Engine.ConfigureGroupVisibility then
            local visibility = {}
            for _, id in ipairs(Bars.Services.BarConfig.OrdinaryIDs) do
                local primary = Bars.Services.BarMerging.Read(store.barMerges, id)
                if primary ~= id then visibility[id] = Bars.Services.BarMerging.Shown(store, id) end
            end
            Bars.APIs.Engine.ConfigureGroupVisibility(visibility)
        end
        if Bars.APIs.Engine.ConfigureMainFollowing then
            local configured, reason = Bars.APIs.Engine.ConfigureMainFollowing(store.mainBarFollowClient ~= false)
            if not configured then return false, reason end
        elseif store.mainBarFollowClient == false then
            return false, "Main action bar following is unavailable in the current engine."
        end
        if Bars.APIs.BehaviorEditor then
            local configured, reason = Bars.APIs.BehaviorEditor.Configure(store)
            if not configured then return false, reason end
            configured, reason = Bars.APIs.Engine.ConfigureBehaviors(store.barBehaviors)
            if not configured then return false, reason end
        end
        local layoutOK, layoutFailure = Bars.APIs.Editor.Configure(store)
        if not layoutOK then return false, layoutFailure end
        if Bars.APIs.Engine.ConfigureMerges then
            local configured, reason = Bars.APIs.Engine.ConfigureMerges(store.barMerges, store.mergeStyleOverrides, store.mergeSides)
            if not configured then return false, reason end
        end
        local options = store.editorOptions or {}
        if Bars.APIs.Editor.SetShowGrid then
            layoutOK, layoutFailure = Bars.APIs.Editor.SetShowGrid(options.showGrid == true)
            if not layoutOK then return false, layoutFailure end
            layoutOK, layoutFailure = Bars.APIs.Editor.SetShowAnchors(options.showAnchors == true)
            if not layoutOK then return false, layoutFailure end
        end
        local configured, reason
        if Bars.APIs.Engine.ConfigureMainVisibility then
            configured, reason = Bars.APIs.Engine.ConfigureMainVisibility(store.mainBarShown ~= false)
            if not configured then return false, reason end
        end
        configured, reason = Bars.APIs.Engine.ConfigureCustomBars(store.customBars)
        if not configured then return false, reason end
        if Bars.APIs.SpecialBars then
            local special = {}
            if Bars.Services.BarMerging.Shown(store, 7) then special.pet = true end
            if Bars.Services.BarMerging.Shown(store, 8) then special.stance = true end
            configured, reason = Bars.APIs.SpecialBars.Configure(special)
            if not configured then
                store.trialBarEnabled = false
                local stopped, cleanupFailure = CallLifecycle(Bars.APIs.Engine.Disable)
                if not stopped then reason = tostring(reason) .. " Cleanup: " .. tostring(cleanupFailure) end
                return false, reason
            end
        end
        if dependencies.Lifecycle.IsStopped() or not store.trialBarEnabled then
            local ok, reason = Bars.APIs.Engine.Disable()
            if not ok then return false, reason end
            return SyncNative()
        end
        local ok, failure = Bars.APIs.Engine.Enable(store.customBars)
        if not ok then
            store.trialBarEnabled = false
            Bars.APIs.Engine.Disable()
            BootyLib.Print("BootyActionBars: " .. tostring(failure))
        else
            local specialOK, specialFailure = CallLifecycle(SyncSpecial, Bars.APIs.Engine.IsActive())
            if not specialOK then
                store.trialBarEnabled = false
                Bars.APIs.Engine.Disable()
                return false, specialFailure
            end
            local nativeOK, nativeFailure = SyncNative()
            if not nativeOK and dependencies.NativeVisibility.GetUtilityFailure() then return false, nativeFailure end
            local applied, reason = CallLifecycle(Bars.APIs.Editor.OnActivity, Bars.APIs.Engine.IsActive())
            if not applied then
                store.trialBarEnabled = false
                Bars.APIs.Engine.Disable()
                BootyLib.Print("BootyActionBars: " .. tostring(reason))
                return false, reason
            end
        end
        if ok then ok, failure = dependencies.Layout.RestoreLayoutUnlock() end
        return ok, failure
    end
    function api.Sync()
        if syncing then return true end
        syncing = true
        local ok, failure = CallLifecycle(SyncEngineBody)
        syncing = false
        if ok then ok, failure = RefreshGroups() end
        return ok, failure
    end
    function api.RefreshGroups()
        if syncing or not Bars.APIs.BarGroups then return true end
        return Bars.APIs.BarGroups.Refresh()
    end
    function api.FinishLayout(ok, failure)
        if ok then
            local store = dependencies.Lifecycle.GetStore()
            if store and store.barMerges and next(store.barMerges) then ok, failure = api.Sync()
            else ok, failure = api.RefreshGroups() end
        end
        RefreshView(); return ok, failure
    end
    api.OnActivity = EngineActivity
    return api
end
