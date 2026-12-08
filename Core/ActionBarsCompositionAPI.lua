local Bars = BootyActionBars
local Composition = {}
Bars.Core.Composition = Composition

-- Only this composition root sees all feature APIs. No feature receives another
-- feature's state; callbacks retain the existing synchronization/release order.
function Composition.Create()
    local a = Bars.APIs
    local configuration
    local Call = Bars.Core.Lifecycle.Call
    local function Synchronize() return configuration.Sync() end
    local function RefreshGroups() return configuration.RefreshGroups() end
    local function FinishLayout(ok, failure) return configuration.FinishLayout(ok, failure) end
    a.Settings = Bars.Modules.SettingsController.Create({})
    a.Lifecycle = Bars.Core.Lifecycle.Create({
        initialize = function(store)
            a.NativeVisibility.ConfigureStore(store)
            if Bars.APIs.NativeBar.SetFailureObserver then Bars.APIs.NativeBar.SetFailureObserver(a.NativeVisibility.OnLeaseFailure) end
            if Bars.APIs.NativeSpecialBars and Bars.APIs.NativeSpecialBars.SetFailureObserver then Bars.APIs.NativeSpecialBars.SetFailureObserver(a.NativeVisibility.OnLeaseFailure) end
            if Bars.APIs.NativeUtilityBars and Bars.APIs.NativeUtilityBars.SetFailureObserver then Bars.APIs.NativeUtilityBars.SetFailureObserver(a.NativeVisibility.OnLeaseFailure) end
            if Bars.APIs.SpecialBars and Bars.APIs.SpecialBars.SetVisibilityObserver then Bars.APIs.SpecialBars.SetVisibilityObserver(a.NativeVisibility.OnSpecialVisibility) end
            if Bars.APIs.Engine.SetVisibilityObserver then Bars.APIs.Engine.SetVisibilityObserver(a.NativeVisibility.OnOrdinaryVisibility) end
            Bars.APIs.Engine.SetActivityObserver(configuration.OnActivity)
        end,
        synchronize = Synchronize, hostReady = a.Settings.OnHostReady,
        settingsChanged = function() a.Settings.ApplyHostSettings(); a.Settings.Refresh() end,
        hideView = a.Settings.Hide,
        deactivate = function()
            local groupOK, groupFailure = true, nil
            if Bars.APIs.BarGroups then groupOK, groupFailure = Call(Bars.APIs.BarGroups.Release) end
            local ok, failure = Bars.APIs.Engine.Disable()
            if not groupOK then ok, failure = false, failure and tostring(groupFailure) .. "; " .. tostring(failure) or groupFailure end
            local restored, reason = Call(a.NativeVisibility.Sync)
            if not restored then ok, failure = false, failure and tostring(failure) .. "; " .. tostring(reason) or reason end
            return ok, failure
        end,
    })
    a.NativeVisibility = Bars.Modules.NativeVisibility.Create({Lifecycle = a.Lifecycle, Settings = a.Settings, call = Call, refreshGroups = RefreshGroups})
    a.Layout = Bars.Modules.LayoutCommands.Create({Lifecycle = a.Lifecycle, Settings = a.Settings, call = Call, refreshGroups = RefreshGroups, synchronize = Synchronize, finishLayout = FinishLayout})
    a.Profiles = Bars.Modules.LayoutProfileCommands.Create({Lifecycle = a.Lifecycle, Settings = a.Settings, call = Call, synchronize = Synchronize})
    a.Behaviors = Bars.Modules.BehaviorCommands.Create({Lifecycle = a.Lifecycle, Settings = a.Settings, Layout = a.Layout, call = Call, synchronize = Synchronize})
    a.Bindings = Bars.Modules.BindingCommands.Create({Lifecycle = a.Lifecycle, Settings = a.Settings})
    a.PetStanceCommands = Bars.Modules.PetStanceCommands.Create({Lifecycle = a.Lifecycle, Settings = a.Settings, synchronize = Synchronize})
    a.ActionCommands = Bars.Modules.ActionCommands.Create({Lifecycle = a.Lifecycle, Settings = a.Settings, synchronize = Synchronize})
    a.Commands = Bars.Modules.ActionBarsCommands.Create({Lifecycle = a.Lifecycle, Settings = a.Settings, Layout = a.Layout,
        Bindings = a.Bindings, PetStanceCommands = a.PetStanceCommands, ActionCommands = a.ActionCommands, NativeVisibility = a.NativeVisibility})
    configuration = Bars.Modules.BarConfiguration.Create({Lifecycle = a.Lifecycle, Settings = a.Settings, Layout = a.Layout,
        NativeVisibility = a.NativeVisibility, call = Call, refreshGroups = RefreshGroups})
    a.Configuration = configuration
    return a
end
