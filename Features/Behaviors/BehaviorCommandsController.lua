local Bars = BootyActionBars
local Controller = {}
Bars.Modules.BehaviorCommands = Controller

-- Bind once at startup; runtime methods retain their original identities and state.
function Controller.Attach(Runtime, context)
    local state = context.state
    local RefreshView = context.RefreshView
    local CallLifecycle = context.CallLifecycle
    local SyncEngine = context.SyncEngine

    function Runtime.GetMainBarFollowClient()
        local store, failure = Bars.Database.Ensure()
        if not store then return nil, failure end
        return store.mainBarFollowClient ~= false
    end
    local function SetMainBarFollowClient(value)
        if not Runtime.IsAvailable() or type(value) ~= "boolean" then
            return false, "Choose whether Main Action Bar follows client pages and forms."
        end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        if Runtime.GetMergeOwner(1) ~= 1 then return false, "Main Action Bar uses its merge owner's settings." end
        if (store.mainBarFollowClient ~= false) == value then return true end
        if type(Bars.Core.Engine.ConfigureMainFollowing) ~= "function" then return false, "Main action bar following is unavailable." end
        local previous, enabled = store.mainBarFollowClient, store.trialBarEnabled
        local ended, reason = CallLifecycle(Bars.Modules.Editor.End)
        if not ended then return false, reason end
        if Bars.Modules.BindingEditor then
            ended, reason = CallLifecycle(Bars.Modules.BindingEditor.Cancel)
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
    function Runtime.SetMainBarFollowClient(value)
        if state.mainFollowingBusy then return false, "Main action bar following is already being changed." end
        state.mainFollowingBusy = true
        local ok, failure = CallLifecycle(SetMainBarFollowClient, value)
        state.mainFollowingBusy = nil
        return ok, failure
    end
    function Runtime.GetBarBehaviors(id)
        if not Runtime.IsAvailable() then return nil, "BootyActionBars is stopped or waiting for login." end
        return Bars.Modules.BehaviorEditor.GetRules(id)
    end
    function Runtime.GetBehaviorCatalog()
        if not Runtime.IsAvailable() then return nil, "BootyActionBars is stopped or waiting for login." end
        return Bars.Modules.BehaviorEditor.ReadCatalog()
    end
    function Runtime.CaptureBarBehaviors(id)
        if not Runtime.IsAvailable() then return nil, "BootyActionBars is stopped or waiting for login." end
        return Bars.Modules.BehaviorEditor.Capture(id)
    end
    function Runtime.ValidateBarBehaviorCapture(id, token)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        return CallLifecycle(Bars.Modules.BehaviorEditor.ValidateCapture, token, id)
    end
    local function CompleteBehavior(callback, id, index, value, token)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local capture = token
        if callback == Bars.Modules.BehaviorEditor.Remove then capture = value end
        if capture ~= nil then
            local current, reason = Runtime.ValidateBarBehaviorCapture(id, capture)
            -- A stale modal cannot run the defaults pipeline indirectly through a
            -- UI refresh. The third result tells the caller to report only.
            if not current then return false, reason, true end
        end
        local owner = BootyActionBarsDB
        local ok, failure = CallLifecycle(callback, id, index, value, token)
        if not ok and capture ~= nil then
            local current = Runtime.ValidateBarBehaviorCapture(id, capture)
            if not current then return false, failure, true end
        end
        if not ok and BootyActionBarsDB ~= owner then
            local restored, reason = CallLifecycle(SyncEngine)
            if not restored then failure = tostring(failure) .. " Resynchronization: " .. tostring(reason) end
        end
        RefreshView()
        return ok, failure
    end
    function Runtime.SetBarBehavior(id, index, rule, token)
        return CompleteBehavior(Bars.Modules.BehaviorEditor.Update, id, index, rule, token)
    end
    function Runtime.RemoveBarBehavior(id, index, token)
        return CompleteBehavior(Bars.Modules.BehaviorEditor.Remove, id, index, token)
    end
    function Runtime.MoveBarBehavior(id, index, destination, token)
        return CompleteBehavior(Bars.Modules.BehaviorEditor.Move, id, index, destination, token)
    end
end
