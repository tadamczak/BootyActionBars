local Bars = BootyActionBars
local Runtime = {}
Bars.Core.Runtime = Runtime
local state = {initialized = false, stopped = false, batchDepth = 0}
local function RefreshGroups()
    if state.syncingEngine or not Bars.Modules.BarGroups then return true end
    return Bars.Modules.BarGroups.Refresh()
end
local function RefreshView()
    if state.view then state.view:Refresh() end
end
local function CallLifecycle(callback, first, second, third, fourth)
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ran, ok, failure = pcall(callback, first, second, third, fourth)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ran then return false, tostring(ok) end
    if ok == false then return false, failure or "Action bar layout could not be updated." end
    return true
end

local SyncEngineBody
local function SyncEngine()
    if state.syncingEngine then return true end
    state.syncingEngine = true
    local ok, failure = CallLifecycle(SyncEngineBody)
    state.syncingEngine = nil
    if ok then ok, failure = RefreshGroups() end
    return ok, failure
end
local function FinishLayout(ok, failure)
    if ok then
        if state.store and state.store.barMerges and next(state.store.barMerges) then ok, failure = SyncEngine()
        else ok, failure = RefreshGroups() end
    end
    RefreshView(); return ok, failure
end

-- The lifecycle owns the shared state and failure boundary. Feature controllers
-- bind their commands once; they do not install another event/update route.
local context = {state = state, RefreshGroups = RefreshGroups, RefreshView = RefreshView,
    CallLifecycle = CallLifecycle, SyncEngine = SyncEngine, FinishLayout = FinishLayout}
local native = Bars.Modules.NativeVisibility.Attach(Runtime, context)
context.native = native
local actions = Bars.Modules.ActionBarsRuntime.Attach(Runtime, context)
SyncEngineBody = actions.Sync
local SyncNative = native.Sync
Bars.Modules.PetStanceCommands.Attach(Runtime, context)
Bars.Modules.LayoutCommands.Attach(Runtime, context)
Bars.Modules.LayoutProfileCommands.Attach(Runtime, context)
Bars.Modules.BehaviorCommands.Attach(Runtime, context)
Bars.Modules.BindingCommands.Attach(Runtime, context)
Bars.Modules.ActionBarsCommands.Attach(Runtime, context)

function Runtime.Initialize()
    if state.initialized then return true end
    local store, failure = Bars.Database.Ensure()
    if not store then state.failure = failure; return false, failure end
    state.initialized, state.failure = true, nil
    state.store = store
    if type(store.lastNativeFailure)=="string" then state.nativeFailure=string.sub(store.lastNativeFailure,1,2048) end
    if Bars.Modules.NativeBar.SetFailureObserver then
        Bars.Modules.NativeBar.SetFailureObserver(native.OnLeaseFailure)
    end
    if Bars.Modules.NativeSpecialBars and Bars.Modules.NativeSpecialBars.SetFailureObserver then
        Bars.Modules.NativeSpecialBars.SetFailureObserver(native.OnLeaseFailure)
    end
    if Bars.Modules.NativeUtilityBars and Bars.Modules.NativeUtilityBars.SetFailureObserver then
        Bars.Modules.NativeUtilityBars.SetFailureObserver(native.OnLeaseFailure)
    end
    if Bars.Modules.SpecialBars and Bars.Modules.SpecialBars.SetVisibilityObserver then
        Bars.Modules.SpecialBars.SetVisibilityObserver(native.OnSpecialVisibility)
    end
    if Bars.Core.Engine.SetVisibilityObserver then
        Bars.Core.Engine.SetVisibilityObserver(native.OnOrdinaryVisibility)
    end
    Bars.Core.Engine.SetActivityObserver(actions.OnActivity)
    SyncEngine()
    return true
end

function Runtime.OnHostReady(host)
    local ok, failure = Runtime.Initialize()
    if not ok then return false, failure end
    state.host = host
    return true
end

function Runtime.IsAvailable()
    return state.initialized and not state.stopped
end

function Runtime.SettingsChanged()
    if state.batchDepth > 0 then state.batchDirty = true; return end
    if state.stopped then return end
    SyncEngine()
    if state.host and state.host.ApplySettings then state.host.ApplySettings() end
    if state.view then state.view:Refresh() end
end

function Runtime.BeginSettingsBatch()
    state.batchDepth = state.batchDepth + 1
end

function Runtime.EndSettingsBatch(success)
    state.batchDepth = math.max(0, state.batchDepth - 1)
    if state.batchDepth == 0 then
        local dirty = state.batchDirty
        state.batchDirty = nil
        if success ~= false and dirty then Runtime.SettingsChanged() end
    end
end

function Runtime.OnSettingsProfileApplied()
    Runtime.SettingsChanged()
end

function Runtime.CreateView(parent, host)
    -- Hosts pool this factory result. No runtime frames exist before opening.
    if not state.view then state.view = Bars.Modules.Overview.Create(parent, host) end
    return state.view
end

function Runtime.Stop()
    state.stopped = true
    local groupOK, groupFailure = true, nil
    if Bars.Modules.BarGroups then
        groupOK, groupFailure = CallLifecycle(Bars.Modules.BarGroups.Release)
    end
    local ok, failure = Bars.Core.Engine.Disable()
    if not groupOK then ok, failure = false, failure and tostring(groupFailure) .. "; " .. tostring(failure) or groupFailure end
    local restored, reason = CallLifecycle(SyncNative)
    if not restored then ok, failure = false, failure and tostring(failure) .. "; " .. tostring(reason) or reason end
    if state.view then state.view:Hide() end
    return ok, failure
end

function Runtime.Start()
    local ok, failure = Runtime.Initialize()
    if not ok then return false, failure end
    state.stopped = false
    return SyncEngine()
end

function Runtime.IsBusy() return false end
function Runtime.GetState() return state end
