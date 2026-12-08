local Bars = BootyActionBars
local Controller = {}
Bars.Modules.BehaviorCommands = Controller

function Controller.Create(dependencies)
    local api, state = {}, {}
    local RefreshView = dependencies.Settings.Refresh
    local CallLifecycle = dependencies.call
    local SyncEngine = dependencies.synchronize

    function api.GetMainBarFollowClient()
        local store, failure = Bars.Database.Ensure()
        if not store then return nil, failure end
        return store.mainBarFollowClient ~= false
    end
    local function SetMainBarFollowClient(value)
        if not dependencies.Lifecycle.IsAvailable() or type(value) ~= "boolean" then
            return false, "Choose whether Main Action Bar follows client pages and forms."
        end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        if dependencies.Layout.GetMergeOwner(1) ~= 1 then return false, "Main Action Bar uses its merge owner's settings." end
        if (store.mainBarFollowClient ~= false) == value then return true end
        if type(Bars.APIs.Engine.ConfigureMainFollowing) ~= "function" then return false, "Main action bar following is unavailable." end
        local previous, enabled = store.mainBarFollowClient, store.trialBarEnabled
        local ended, reason = CallLifecycle(Bars.APIs.Editor.End)
        if not ended then return false, reason end
        if Bars.APIs.BindingEditor then
            ended, reason = CallLifecycle(Bars.APIs.BindingEditor.Cancel)
            if not ended then return false, reason end
        end
        if BootyActionBarsDB ~= store or store.mainBarFollowClient ~= previous or store.trialBarEnabled ~= enabled then
            return false, "Main action bar following changed while cancelling input."
        end
        store.mainBarFollowClient = value
        local ok, message = CallLifecycle(SyncEngine)
        local owned = BootyActionBarsDB == store and store.mainBarFollowClient == value
        if not ok or not owned then
            message = message or "Main action bar following changed while applying."
            if owned then store.mainBarFollowClient, store.trialBarEnabled = previous, enabled end
            local restored, restoration = CallLifecycle(SyncEngine)
            if not restored then message = tostring(message) .. " Restoration: " .. tostring(restoration) end
            RefreshView(); return false, message
        end
        RefreshView(); return true
    end
    function api.SetMainBarFollowClient(value)
        if state.mainFollowingBusy then return false, "Main action bar following is already being changed." end
        state.mainFollowingBusy = true
        local ok, failure = CallLifecycle(SetMainBarFollowClient, value)
        state.mainFollowingBusy = nil
        return ok, failure
    end
    function api.GetBarBehaviors(id)
        if not dependencies.Lifecycle.IsAvailable() then return nil, "BootyActionBars is stopped or waiting for login." end
        return Bars.APIs.BehaviorEditor.GetRules(id)
    end
    function api.GetBehaviorCatalog()
        if not dependencies.Lifecycle.IsAvailable() then return nil, "BootyActionBars is stopped or waiting for login." end
        return Bars.APIs.BehaviorEditor.ReadCatalog()
    end
    function api.CaptureBarBehaviors(id)
        if not dependencies.Lifecycle.IsAvailable() then return nil, "BootyActionBars is stopped or waiting for login." end
        return Bars.APIs.BehaviorEditor.Capture(id)
    end
    function api.ValidateBarBehaviorCapture(id, token)
        if not dependencies.Lifecycle.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        return CallLifecycle(Bars.APIs.BehaviorEditor.ValidateCapture, token, id)
    end
    local function CompleteBehavior(callback, id, index, value, token)
        if not dependencies.Lifecycle.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local capture = token
        if callback == Bars.APIs.BehaviorEditor.Remove then capture = value end
        if capture ~= nil then
            local current, reason = api.ValidateBarBehaviorCapture(id, capture)
            -- A stale modal cannot run the defaults pipeline indirectly through a
            -- UI refresh. The third result tells the caller to report only.
            if not current then return false, reason, true end
        end
        local owner = BootyActionBarsDB
        local ok, failure = CallLifecycle(callback, id, index, value, token)
        if not ok and capture ~= nil then
            local current = api.ValidateBarBehaviorCapture(id, capture)
            if not current then return false, failure, true end
        end
        if not ok and BootyActionBarsDB ~= owner then
            local restored, reason = CallLifecycle(SyncEngine)
            if not restored then failure = tostring(failure) .. " Resynchronization: " .. tostring(reason) end
        end
        RefreshView()
        return ok, failure
    end
    function api.SetBarBehavior(id, index, rule, token)
        return CompleteBehavior(Bars.APIs.BehaviorEditor.Update, id, index, rule, token)
    end
    function api.RemoveBarBehavior(id, index, token)
        return CompleteBehavior(Bars.APIs.BehaviorEditor.Remove, id, index, token)
    end
    function api.MoveBarBehavior(id, index, destination, token)
        return CompleteBehavior(Bars.APIs.BehaviorEditor.Move, id, index, destination, token)
    end
    return api
end
