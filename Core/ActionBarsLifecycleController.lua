local Bars = BootyActionBars
local Controller = {}
Bars.Core.Lifecycle = Controller

function Controller.Call(callback, first, second, third, fourth)
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ran, ok, failure = pcall(callback, first, second, third, fourth)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ran then return false, tostring(ok) end
    if ok == false then return false, failure or "Action bar layout could not be updated." end
    return true
end

function Controller.Create(dependencies)
    local api = {}
    local state = {initialized = false, stopped = false, batchDepth = 0}
    function api.Initialize()
        if state.initialized then return true end
        local store, failure = Bars.Database.Ensure()
        if not store then state.failure = failure; return false, failure end
        state.initialized, state.failure, state.store = true, nil, store
        dependencies.initialize(store)
        dependencies.synchronize()
        return true
    end
    function api.AcceptStore(store) state.store = store end
    function api.GetStore() return state.store end
    function api.GetFailure() return state.failure end
    function api.IsStopped() return state.stopped == true end
    function api.IsAvailable() return state.initialized and not state.stopped end
    function api.OnHostReady(host)
        local ok, failure = api.Initialize()
        if not ok then return false, failure end
        dependencies.hostReady(host); return true
    end
    function api.SettingsChanged()
        if state.batchDepth > 0 then state.batchDirty = true; return end
        if state.stopped then return end
        dependencies.synchronize(); dependencies.settingsChanged()
    end
    function api.BeginSettingsBatch() state.batchDepth = state.batchDepth + 1 end
    function api.EndSettingsBatch(success)
        state.batchDepth = math.max(0, state.batchDepth - 1)
        if state.batchDepth == 0 then
            local dirty = state.batchDirty; state.batchDirty = nil
            if success ~= false and dirty then api.SettingsChanged() end
        end
    end
    function api.OnSettingsProfileApplied() api.SettingsChanged() end
    function api.Stop()
        state.stopped = true
        local ok, failure = dependencies.deactivate()
        dependencies.hideView(); return ok, failure
    end
    function api.Start()
        local ok, failure = api.Initialize()
        if not ok then return false, failure end
        state.stopped = false; return dependencies.synchronize()
    end
    function api.IsBusy() return false end
    function api.GetStatus()
        return {initialized = state.initialized, stopped = state.stopped, batchDepth = state.batchDepth,
            batchDirty = state.batchDirty, failure = state.failure}
    end
    return api
end
