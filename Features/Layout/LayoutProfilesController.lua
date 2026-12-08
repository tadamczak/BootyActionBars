local Bars = BootyActionBars
local Controller = {}
Bars.Modules.LayoutProfileCommands = Controller

function Controller.Create(dependencies)
    local api, state = {}, {}
    local RefreshView = dependencies.Settings.Refresh
    local CallLifecycle = dependencies.call
    local SyncEngine = dependencies.synchronize

    function api.SaveLayoutProfile(name, replace)
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        local ok, result = Bars.Services.LayoutProfiles.Save(store, name, replace)
        if ok then state.profileRevision = (state.profileRevision or 0) + 1 end
        RefreshView()
        return ok, result
    end

    function api.DeleteLayoutProfile(name)
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        local ok, result = Bars.Services.LayoutProfiles.Delete(store, name)
        if ok then state.profileRevision = (state.profileRevision or 0) + 1 end
        RefreshView()
        return ok, result
    end
    local function OwnsBehaviors(store, reference, snapshot)
        local current = store.barBehaviors
        if current ~= reference then return false end
        local valid = Bars.Services.BehaviorService.Validate(current)
        return valid and Bars.Services.BehaviorService.Equal(current, snapshot)
    end
    local function OwnsUtilities(store, reference, snapshot)
        if store.utilityLayouts ~= reference then return false end
        local service = Bars.Services.UtilityLayout
        return not service or service.Validate(reference) and service.Equal(reference, snapshot)
    end
    local function OwnsMerges(store, reference, snapshot)
        if store.barMerges ~= reference then return false end
        local service = Bars.Services.BarMerging
        return not service or service.Equal(reference, snapshot)
    end
    local function ApplyLayoutSnapshot(snapshot)
        if not dependencies.Lifecycle.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        local prepared, reason = Bars.Services.LayoutProfiles.Prepare(snapshot, store.barLayouts, store.globalLayout, store.barBehaviors)
        if not prepared then return false, reason end
        local ended, endFailure = Bars.APIs.Editor.End()
        if not ended then return false, endFailure end
        if Bars.APIs.NativeUtilityBars then
            ended, endFailure = CallLifecycle(Bars.APIs.NativeUtilityBars.SetEditing, false, false)
            if not ended then return false, endFailure end
        end
        if Bars.APIs.BindingEditor then
            ended, endFailure = Bars.APIs.BindingEditor.Cancel()
            if not ended then return false, endFailure end
        end
        local oldLayouts, oldCustom, oldSpecial = store.barLayouts, store.customBars, store.specialBars
        local oldGlobal, oldMain, oldFollowing = store.globalLayout, store.mainBarShown, store.mainBarFollowClient
        local expectedFollowing = prepared.mainBarFollowClient
        if expectedFollowing == nil then expectedFollowing = oldFollowing end
        local oldBehaviors, oldUtilities = store.barBehaviors, store.utilityLayouts
        local oldSides = store.mergeSides
        local sideValues = Bars.Services.BarMerging.CopySides(oldSides)
        local expectedSides = prepared.replaceMergeSides and prepared.mergeSides or oldSides
        local expectedSideValues = Bars.Services.BarMerging.CopySides(expectedSides)
        local oldMerges, oldMergeStyles = store.barMerges, store.mergeStyleOverrides
        local mergeStyleValues = Bars.Services.BarMerging.CopyOverrides(oldMergeStyles)
        local expectedMergeStyles = prepared.replaceMergeStyles and prepared.mergeStyleOverrides or oldMergeStyles
        local preparedMergeStyleValues = Bars.Services.BarMerging.CopyOverrides(expectedMergeStyles)
        local mergeValues = Bars.Services.BarMerging and Bars.Services.BarMerging.Copy(oldMerges)
        local preparedMerges = prepared.replaceMerges and Bars.Services.BarMerging.Copy(prepared.barMerges) or nil
        local utilityValues = Bars.Services.UtilityLayout and Bars.Services.UtilityLayout.Copy(oldUtilities)
        local preparedUtilities = prepared.replaceUtilities and Bars.Services.UtilityLayout.Copy(prepared.utilityLayouts) or nil
        local oldBehaviorValues = Bars.Services.BehaviorService.Copy(oldBehaviors)
        local preparedBehaviors = prepared.replaceBehaviors and Bars.Services.BehaviorService.Copy(prepared.barBehaviors) or nil
        local enabled = store.trialBarEnabled
        local stopped, stopFailure = CallLifecycle(Bars.APIs.Engine.Disable)
        if not stopped then return false, stopFailure end
        if BootyActionBarsDB ~= store or store.mainBarFollowClient ~= oldFollowing or not OwnsBehaviors(store, oldBehaviors, oldBehaviorValues)
            or not OwnsUtilities(store, oldUtilities, utilityValues) or not OwnsMerges(store, oldMerges, mergeValues)
            or store.mergeStyleOverrides ~= oldMergeStyles or not Bars.Services.BarMerging.EqualOverrides(oldMergeStyles, mergeStyleValues)
            or store.mergeSides ~= oldSides or not Bars.Services.BarMerging.EqualSides(oldSides, sideValues) then
            local restored, restoration = CallLifecycle(SyncEngine)
            local ownershipFailure = "Layout settings ownership changed before loading."
            if not restored then ownershipFailure = ownershipFailure .. " Resynchronization: " .. tostring(restoration) end
            return false, ownershipFailure
        end
        store.barLayouts, store.customBars, store.specialBars = prepared.barLayouts, prepared.customBars, prepared.specialBars
        if prepared.replaceGlobal then store.globalLayout = prepared.globalLayout end
        if prepared.mainBarShown ~= nil then store.mainBarShown = prepared.mainBarShown end
        if prepared.mainBarFollowClient ~= nil then store.mainBarFollowClient = prepared.mainBarFollowClient end
        if prepared.replaceBehaviors then store.barBehaviors = prepared.barBehaviors end
        if prepared.replaceUtilities then store.utilityLayouts = prepared.utilityLayouts end
        if prepared.replaceMerges then store.barMerges = prepared.barMerges end
        if prepared.replaceMergeStyles then store.mergeStyleOverrides = prepared.mergeStyleOverrides end
        if prepared.replaceMergeSides then store.mergeSides = prepared.mergeSides end
        Bars.APIs.Engine.MarkLayoutChanged()
        local ok, message = CallLifecycle(SyncEngine)
        local owned = BootyActionBarsDB == store and store.barLayouts == prepared.barLayouts
            and store.customBars == prepared.customBars and store.specialBars == prepared.specialBars
            and (not prepared.replaceGlobal or store.globalLayout == prepared.globalLayout)
            and (prepared.mainBarShown == nil or store.mainBarShown == prepared.mainBarShown)
            and store.mainBarFollowClient == expectedFollowing
            and (not prepared.replaceBehaviors or OwnsBehaviors(store, prepared.barBehaviors, preparedBehaviors))
            and (not prepared.replaceUtilities or OwnsUtilities(store, prepared.utilityLayouts, preparedUtilities))
            and (not prepared.replaceMerges or OwnsMerges(store, prepared.barMerges, preparedMerges))
            and store.mergeStyleOverrides == expectedMergeStyles and Bars.Services.BarMerging.EqualOverrides(expectedMergeStyles, preparedMergeStyleValues)
            and store.mergeSides == expectedSides and Bars.Services.BarMerging.EqualSides(expectedSides, expectedSideValues)
        if ok and owned then return true end
        local firstFailure = message or "Layout settings ownership changed while loading."
        local cleaned, cleanupFailure = CallLifecycle(Bars.APIs.Engine.Disable)
        if not cleaned then firstFailure = tostring(firstFailure) .. " Cleanup: " .. tostring(cleanupFailure) end
        if BootyActionBarsDB == store then
            if store.barLayouts == prepared.barLayouts then store.barLayouts = oldLayouts end
            if store.customBars == prepared.customBars then store.customBars = oldCustom end
            if store.specialBars == prepared.specialBars then store.specialBars = oldSpecial end
            if prepared.replaceGlobal and store.globalLayout == prepared.globalLayout then store.globalLayout = oldGlobal end
            if prepared.mainBarShown ~= nil and store.mainBarShown == prepared.mainBarShown then store.mainBarShown = oldMain end
            if prepared.mainBarFollowClient ~= nil and store.mainBarFollowClient == prepared.mainBarFollowClient then store.mainBarFollowClient = oldFollowing end
            if prepared.replaceBehaviors and OwnsBehaviors(store, prepared.barBehaviors, preparedBehaviors) then store.barBehaviors = oldBehaviors end
            if prepared.replaceUtilities and OwnsUtilities(store, prepared.utilityLayouts, preparedUtilities) then store.utilityLayouts = oldUtilities end
            if prepared.replaceMerges and OwnsMerges(store, prepared.barMerges, preparedMerges) then store.barMerges = oldMerges end
            if prepared.replaceMergeStyles and store.mergeStyleOverrides == expectedMergeStyles
                and Bars.Services.BarMerging.EqualOverrides(expectedMergeStyles, preparedMergeStyleValues) then store.mergeStyleOverrides = oldMergeStyles end
            if prepared.replaceMergeSides and store.mergeSides == expectedSides
                and Bars.Services.BarMerging.EqualSides(expectedSides, expectedSideValues) then store.mergeSides = oldSides end
            -- Keep native ownership refusals; a profile must not undo conflict policy.
            store.trialBarEnabled = enabled
            local restored, restoreFailure = CallLifecycle(SyncEngine)
            if not restored then firstFailure = tostring(firstFailure) .. " Restoration: " .. tostring(restoreFailure) end
        end
        return false, firstFailure
    end

    function api.LoadLayoutProfile(name)
        local normalized, reason = Bars.Services.LayoutProfiles.Name(name)
        if not normalized then return false, reason end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        local snapshot = store.layoutProfiles and store.layoutProfiles[normalized]
        if not snapshot then return false, "Choose an existing layout profile." end
        local previous, why = Bars.Services.LayoutProfiles.Capture(store)
        if not previous then return false, why end
        local ok, message = ApplyLayoutSnapshot(snapshot)
        if ok then state.layoutUndo, state.loadedLayoutProfile = previous, normalized end
        RefreshView()
        return ok, message
    end

    function api.UndoLayoutProfile()
        if not state.layoutUndo then return false, "No loaded layout can be undone in this session." end
        local ok, failure = ApplyLayoutSnapshot(state.layoutUndo)
        if ok then state.layoutUndo, state.loadedLayoutProfile = nil, nil end
        RefreshView()
        return ok, failure
    end
    function api.GetRevision() return state.profileRevision or 0 end
    function api.HasUndo() return state.layoutUndo ~= nil end
    return api
end
