local Bars = BootyActionBars
local Controller = {}
Bars.Modules.ActionBarsRuntime = Controller

-- Bind once at startup; runtime methods retain their original identities and state.
function Controller.Attach(Runtime, context)
    local state = context.state
    local RefreshGroups = context.RefreshGroups
    local RefreshView = context.RefreshView
    local CallLifecycle = context.CallLifecycle
    local SyncEngine = context.SyncEngine

    local SyncNative = context.native.Sync
    local function SyncSpecial(active)
        local controller = Bars.Modules.SpecialBars
        if not controller then return true end
        if active then return controller.Enable() end
        return controller.Disable()
    end
    local function EngineActivity(active)
        -- Native ownership and layout cleanup must both run even if one fails.
        local specialOK, specialFailure = CallLifecycle(SyncSpecial, active)
        local nativeOK, nativeFailure = CallLifecycle(SyncNative)
        local editorOK, editorFailure = CallLifecycle(Bars.Modules.Editor.OnActivity, active)
        local utilities = Bars.Modules.NativeUtilityBars
        if utilities and not active then
            local ended, reason = CallLifecycle(utilities.SetEditing, false, false)
            if not ended and editorOK then editorOK, editorFailure = false, reason end
        end
        if not specialOK then return false, specialFailure end
        if not editorOK then return false, editorFailure end
        -- A rejected native lease is already reported and leaves valid trial bars
        -- usable. Restoration errors still fail inactive cleanup.
        if not nativeOK and (not active or state.utilityFailure) then return false, nativeFailure end
        return true
    end
    local function SyncEngineBody()
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        if state.store ~= store then state.layoutUnlocked = false end
        state.store = store
        if Bars.Modules.BarGroups then
            local ok, reason = Bars.Modules.BarGroups.Configure(store)
            if not ok then return false, reason end
            ok, reason = Bars.Modules.BarGroups.Release()
            if not ok then return false, reason end
        end
        if Bars.Core.Engine.ConfigureGroupVisibility then
            local visibility = {}
            for _, id in ipairs(Bars.Services.BarConfig.OrdinaryIDs) do
                local primary = Bars.Services.BarMerging.Read(store.barMerges, id)
                if primary ~= id then visibility[id] = Bars.Services.BarMerging.Shown(store, id) end
            end
            Bars.Core.Engine.ConfigureGroupVisibility(visibility)
        end
        if Bars.Core.Engine.ConfigureMainFollowing then
            local configured, reason = Bars.Core.Engine.ConfigureMainFollowing(store.mainBarFollowClient ~= false)
            if not configured then return false, reason end
        elseif store.mainBarFollowClient == false then
            return false, "Main action bar following is unavailable in the current engine."
        end
        if Bars.Modules.BehaviorEditor then
            local configured, reason = Bars.Modules.BehaviorEditor.Configure(store)
            if not configured then return false, reason end
            configured, reason = Bars.Core.Engine.ConfigureBehaviors(store.barBehaviors)
            if not configured then return false, reason end
        end
        local layoutOK, layoutFailure = Bars.Modules.Editor.Configure(store)
        if not layoutOK then return false, layoutFailure end
        if Bars.Core.Engine.ConfigureMerges then
            local configured, reason = Bars.Core.Engine.ConfigureMerges(store.barMerges, store.mergeStyleOverrides, store.mergeSides)
            if not configured then return false, reason end
        end
        local options = store.editorOptions or {}
        if Bars.Modules.Editor.SetShowGrid then
            layoutOK, layoutFailure = Bars.Modules.Editor.SetShowGrid(options.showGrid == true)
            if not layoutOK then return false, layoutFailure end
            layoutOK, layoutFailure = Bars.Modules.Editor.SetShowAnchors(options.showAnchors == true)
            if not layoutOK then return false, layoutFailure end
        end
        local configured, reason
        if Bars.Core.Engine.ConfigureMainVisibility then
            configured, reason = Bars.Core.Engine.ConfigureMainVisibility(store.mainBarShown ~= false)
            if not configured then return false, reason end
        end
        configured, reason = Bars.Core.Engine.ConfigureCustomBars(store.customBars)
        if not configured then return false, reason end
        if Bars.Modules.SpecialBars then
            local special = {}
            if Bars.Services.BarMerging.Shown(store, 7) then special.pet = true end
            if Bars.Services.BarMerging.Shown(store, 8) then special.stance = true end
            configured, reason = Bars.Modules.SpecialBars.Configure(special)
            if not configured then
                store.trialBarEnabled = false
                local stopped, cleanupFailure = CallLifecycle(Bars.Core.Engine.Disable)
                if not stopped then reason = tostring(reason) .. " Cleanup: " .. tostring(cleanupFailure) end
                return false, reason
            end
        end
        if state.stopped or not store.trialBarEnabled then
            local ok, reason = Bars.Core.Engine.Disable()
            if not ok then return false, reason end
            return SyncNative()
        end
        local ok, failure = Bars.Core.Engine.Enable(store.customBars)
        if not ok then
            store.trialBarEnabled = false
            Bars.Core.Engine.Disable()
            BootyLib.Print("BootyActionBars: " .. tostring(failure))
        else
            local specialOK, specialFailure = CallLifecycle(SyncSpecial, Bars.Core.Engine.GetState().active)
            if not specialOK then
                store.trialBarEnabled = false
                Bars.Core.Engine.Disable()
                return false, specialFailure
            end
            local nativeOK, nativeFailure = SyncNative()
            if not nativeOK and state.utilityFailure then return false, nativeFailure end
            local applied, reason = CallLifecycle(Bars.Modules.Editor.OnActivity, Bars.Core.Engine.GetState().active)
            if not applied then
                store.trialBarEnabled = false
                Bars.Core.Engine.Disable()
                BootyLib.Print("BootyActionBars: " .. tostring(reason))
                return false, reason
            end
        end
        if ok then ok, failure = Runtime.RestoreLayoutUnlock() end
        return ok, failure
    end
    function Runtime.SetTrialEnabled(value)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local store = Bars.Database.Ensure()
        if not store then return false, "BootyActionBars settings are unavailable." end
        store.trialBarEnabled = value == true
        local ok, failure = SyncEngine()
        if state.view then state.view:Refresh() end
        return ok, failure
    end
    function Runtime.SetCustomBar(id, enabled)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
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

    function Runtime.SetMainBarShown(value)
        if not Runtime.IsAvailable() or type(value) ~= "boolean" then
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

    return {Sync = SyncEngineBody, OnActivity = EngineActivity}
end
