local Bars = BootyActionBars
local Compatibility = {}
Bars.Core.Compatibility = Compatibility

-- Legacy command names forward to their owner; no domain state lives here.
function Compatibility.Create(APIs)
    local Runtime = {
        SetNativeEnabled = APIs.NativeVisibility.SetNativeEnabled,
        SetTrialEnabled = APIs.ActionCommands.SetTrialEnabled,
        SetCustomBar = APIs.ActionCommands.SetCustomBar,
        SetMainBarShown = APIs.ActionCommands.SetMainBarShown,
        SetSpecialBar = APIs.PetStanceCommands.SetSpecialBar,
        IsEditing = APIs.Layout.IsEditing,
        IsLayoutUnlocked = APIs.Layout.IsLayoutUnlocked,
        RestoreLayoutUnlock = APIs.Layout.RestoreLayoutUnlock,
        SetEditEnabled = APIs.Layout.SetEditEnabled,
        GetUtilityLayout = APIs.Layout.GetUtilityLayout,
        SetUtilityPreference = APIs.Layout.SetUtilityPreference,
        ResetUtilityLayout = APIs.Layout.ResetUtilityLayout,
        GetBarLayout = APIs.Layout.GetBarLayout,
        GetGlobalLayout = APIs.Layout.GetGlobalLayout,
        SetGlobalLayout = APIs.Layout.SetGlobalLayout,
        ApplyGameButtonDefaults = APIs.Layout.ApplyGameButtonDefaults,
        CopyGlobalSettings = APIs.Layout.CopyGlobalSettings,
        SetUseGlobalLayout = APIs.Layout.SetUseGlobalLayout,
        SetGlobalColor = APIs.Layout.SetGlobalColor,
        SetEditorOption = APIs.Layout.SetEditorOption,
        GetMergeOwner = APIs.Layout.GetMergeOwner,
        GetMergeCount = APIs.Layout.GetMergeCount,
        GetUseGroupSettings = APIs.Layout.GetUseGroupSettings,
        SetUseGroupSettings = APIs.Layout.SetUseGroupSettings,
        GetMergeSide = APIs.Layout.GetMergeSide,
        SetMergeSide = APIs.Layout.SetMergeSide,
        SetBarMerge = APIs.Layout.SetBarMerge,
        SetBarScale = APIs.Layout.SetBarScale,
        SetBarColumns = APIs.Layout.SetBarColumns,
        SetBarSpacing = APIs.Layout.SetBarSpacing,
        SetBarDisplay = APIs.Layout.SetBarDisplay,
        SetBarAppearance = APIs.Layout.SetBarAppearance,
        SetBarColor = APIs.Layout.SetBarColor,
        SetBarPosition = APIs.Layout.SetBarPosition,
        ResetBarLayout = APIs.Layout.ResetBarLayout,
        SaveLayoutProfile = APIs.Profiles.SaveLayoutProfile,
        DeleteLayoutProfile = APIs.Profiles.DeleteLayoutProfile,
        LoadLayoutProfile = APIs.Profiles.LoadLayoutProfile,
        UndoLayoutProfile = APIs.Profiles.UndoLayoutProfile,
        GetMainBarFollowClient = APIs.Behaviors.GetMainBarFollowClient,
        SetMainBarFollowClient = APIs.Behaviors.SetMainBarFollowClient,
        GetBarBehaviors = APIs.Behaviors.GetBarBehaviors,
        GetBehaviorCatalog = APIs.Behaviors.GetBehaviorCatalog,
        CaptureBarBehaviors = APIs.Behaviors.CaptureBarBehaviors,
        ValidateBarBehaviorCapture = APIs.Behaviors.ValidateBarBehaviorCapture,
        SetBarBehavior = APIs.Behaviors.SetBarBehavior,
        RemoveBarBehavior = APIs.Behaviors.RemoveBarBehavior,
        MoveBarBehavior = APIs.Behaviors.MoveBarBehavior,
        SetBindingEditing = APIs.Bindings.SetBindingEditing,
        Open = APIs.Commands.Open,
        Initialize = APIs.Lifecycle.Initialize,
        OnHostReady = APIs.Lifecycle.OnHostReady,
        IsAvailable = APIs.Lifecycle.IsAvailable,
        SettingsChanged = APIs.Lifecycle.SettingsChanged,
        BeginSettingsBatch = APIs.Lifecycle.BeginSettingsBatch,
        EndSettingsBatch = APIs.Lifecycle.EndSettingsBatch,
        OnSettingsProfileApplied = APIs.Lifecycle.OnSettingsProfileApplied,
        Stop = APIs.Lifecycle.Stop,
        Start = APIs.Lifecycle.Start,
        IsBusy = APIs.Lifecycle.IsBusy,
        CreateView = APIs.Settings.CreateView,
    }
    -- Compatibility inspection lends data copies, never host/view/store capabilities.
    local inspection = setmetatable({}, {__index = function(_, key)
        if key == "host" then return Bars.Services.DiagnosticSnapshot.Copy(APIs.Settings.GetHost()) end
        if key == "view" then return Bars.Services.DiagnosticSnapshot.Copy(APIs.Settings.GetView()) end
        if key == "store" then return Bars.Services.DiagnosticSnapshot.Copy(APIs.Lifecycle.GetStore()) end
        if key == "nativeFailure" then return APIs.NativeVisibility.GetFailure() end
        if key == "nativeSubscribed" then return APIs.NativeVisibility.IsSubscribed() end
        if key == "utilityFailure" then return APIs.NativeVisibility.GetUtilityFailure() end
        if key == "profileRevision" then return APIs.Profiles.GetRevision() end
        if key == "layoutUndo" then return APIs.Profiles.HasUndo() and true or nil end
        return APIs.Lifecycle.GetStatus()[key]
    end, __newindex = function() error("Runtime inspection is read-only.") end})
    function Runtime.GetState() return inspection end
    return Runtime
end
