local Bars = BootyActionBars
local Controller = {}
Bars.Modules.LayoutCommands = Controller

-- Bind once at startup; runtime methods retain their original identities and state.
function Controller.Attach(Runtime, context)
    local state = context.state
    local RefreshGroups = context.RefreshGroups
    local RefreshView = context.RefreshView
    local CallLifecycle = context.CallLifecycle
    local SyncEngine = context.SyncEngine
    local FinishLayout = context.FinishLayout

    function Runtime.IsEditing() return Bars.Modules.Editor.IsEditing() end
    function Runtime.IsLayoutUnlocked() return state.layoutUnlocked == true end
    function Runtime.RestoreLayoutUnlock()
        if not state.layoutUnlocked or not Runtime.IsAvailable() or not Bars.Core.Engine.GetState().active
            or Bars.Modules.BindingEditor and Bars.Modules.BindingEditor.IsEditing() or state.restoringUnlock then return true end
        state.restoringUnlock = true
        local ok, failure = CallLifecycle(Bars.Modules.Editor.Begin)
        if ok and Bars.Modules.NativeUtilityBars then
            local options = state.store and state.store.editorOptions or {}
            ok, failure = CallLifecycle(Bars.Modules.NativeUtilityBars.SetEditing, true, options.showAnchors == true)
        end
        if ok then ok, failure = RefreshGroups() end
        state.restoringUnlock = nil
        if not ok then
            local ended, reason = CallLifecycle(Bars.Modules.Editor.End)
            if not ended then failure = tostring(failure) .. " Cleanup: " .. tostring(reason) end
        end
        return ok, failure
    end


    function Runtime.SetEditEnabled(enabled)
        if type(enabled) ~= "boolean" then return false, "Choose whether to edit the bar layout." end
        local ok, failure
        if enabled then
            if Bars.Modules.BindingEditor then
                ok, failure = Bars.Modules.BindingEditor.Cancel()
                if not ok then RefreshView(); return false, failure end
            end
            if not Runtime.IsAvailable() or not state.view or not state.view.frame:IsVisible() then
                return false, "Open Action Bars and enable the test bars before editing their layout."
            end
            ok, failure = Bars.Modules.Editor.Begin()
        else ok, failure = Bars.Modules.Editor.End() end
        local utilities = Bars.Modules.NativeUtilityBars
        if utilities then
            local editing = ok and enabled == true
            local anchors = state.store and state.store.editorOptions and state.store.editorOptions.showAnchors == true
            local applied, reason = CallLifecycle(utilities.SetEditing, editing, anchors == true)
            if applied then applied, reason = RefreshGroups() end
            if not applied then
                local ended, detail = CallLifecycle(Bars.Modules.Editor.End)
                ok, failure = false, reason
                if not ended then failure = tostring(failure) .. " Editor cleanup: " .. tostring(detail) end
            end
        end
        if ok then state.layoutUnlocked = enabled end
        RefreshView()
        return ok, failure
    end

    function Runtime.GetUtilityLayout(id)
        local store, failure = Bars.Database.Ensure()
        if not store then return nil, failure end
        local layout, reason = Bars.Services.UtilityLayout.ReadEffective(store, id)
        if layout then layout.shown = Bars.Services.BarMerging.Shown(store, id) end
        return layout, reason
    end
    function Runtime.SetUtilityPreference(id, key, value)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local utilities = Bars.Modules.NativeUtilityBars
        if not utilities then return false, "Utility bars are unavailable." end
        if Runtime.GetMergeOwner(id) ~= id and (key == "shown" or key == "x" or key == "y" or Runtime.GetUseGroupSettings(id)) then
            return false, "The primary bar controls movement and visibility. Turn off Use group settings to customize appearance."
        end
        local ok, failure = CallLifecycle(utilities.SetPreference, id, key, value)
        return FinishLayout(ok, failure)
    end
    function Runtime.ResetUtilityLayout(id)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local utilities = Bars.Modules.NativeUtilityBars
        if not utilities then return false, "Utility bars are unavailable." end
        if Runtime.GetMergeOwner(id) ~= id then return false, "Unmerge this bar before resetting its layout." end
        local ok, failure = CallLifecycle(utilities.Reset, id)
        return FinishLayout(ok, failure)
    end

    function Runtime.GetBarLayout(id)
        return Bars.Modules.Editor.GetLayout(id)
    end

    function Runtime.GetGlobalLayout() return Bars.Modules.Editor.GetGlobalLayout() end
    function Runtime.SetGlobalLayout(key, value)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local owner, failure = Bars.Database.Ensure()
        if not owner then return false, failure end
        local ok, reason = Bars.Modules.Editor.SetGlobalLayout(key, value)
        if not ok and BootyActionBarsDB ~= owner then
            local restored, restoreFailure = CallLifecycle(SyncEngine)
            if not restored then reason = tostring(reason) .. " Resynchronization: " .. tostring(restoreFailure) end
        end
        return FinishLayout(ok, reason)
    end
    function Runtime.ApplyGameButtonDefaults(id)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local owner,failure=Bars.Database.Ensure();if not owner then return false,failure end
        local ok,reason=Bars.Modules.Editor.ApplyGameButtonDefaults(id)
        return FinishLayout(ok,reason)
    end
    function Runtime.CopyGlobalSettings(id)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is unavailable." end
        local ok, failure = Bars.Modules.Editor.CopyGlobalSettings(id)
        return FinishLayout(ok, failure)
    end
    function Runtime.SetUseGlobalLayout(id, value)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local owner, failure = Bars.Database.Ensure()
        if not owner then return false, failure end
        local ok, failure = Bars.Modules.Editor.SetUseGlobalLayout(id, value)
        if not ok and BootyActionBarsDB ~= owner then
            local restored, restoreFailure = CallLifecycle(SyncEngine)
            if not restored then failure = tostring(failure) .. " Resynchronization: " .. tostring(restoreFailure) end
        end
        return FinishLayout(ok, failure)
    end

    function Runtime.SetGlobalColor(group, rgba)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local owner, failure = Bars.Database.Ensure()
        if not owner then return false, failure end
        local ok, reason = CallLifecycle(Bars.Modules.Editor.SetGlobalColor, group, rgba)
        if not ok and BootyActionBarsDB ~= owner then
            local restored, restoreFailure = CallLifecycle(SyncEngine)
            if not restored then reason = tostring(reason) .. " Resynchronization: " .. tostring(restoreFailure) end
        end
        return FinishLayout(ok, reason)
    end

    function Runtime.SetEditorOption(key, value)
        if (key ~= "showGrid" and key ~= "showAnchors") or type(value) ~= "boolean" then
            return false, "Choose a grid or anchor setting."
        end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        local options, previous = store.editorOptions, store.editorOptions and store.editorOptions[key]
        local setter = key == "showGrid" and Bars.Modules.Editor.SetShowGrid or Bars.Modules.Editor.SetShowAnchors
        if not setter then return false, "The layout tools are unavailable." end
        local ok, reason = CallLifecycle(setter, value)
        if ok and (BootyActionBarsDB ~= store or store.editorOptions ~= options
            or options and options[key] ~= previous) then
            ok, reason = false, "Layout tool settings ownership changed during editing."
            local restored, restoreFailure = CallLifecycle(setter, previous == true)
            if not restored then reason = reason .. " Restoration: " .. tostring(restoreFailure) end
        end
        if ok then
            if not store.editorOptions then store.editorOptions = {} end
            store.editorOptions[key] = value and true or nil
        end
        if ok and key == "showAnchors" and Bars.Modules.NativeUtilityBars then
            ok, reason = CallLifecycle(Bars.Modules.NativeUtilityBars.SetEditing, Runtime.IsEditing(), value)
            if ok then ok, reason = RefreshGroups() end
            if not ok then
                store.editorOptions[key] = previous
                local restored, detail = CallLifecycle(setter, previous == true)
                if not restored then reason = tostring(reason) .. " Restoration: " .. tostring(detail) end
                restored, detail = CallLifecycle(Bars.Modules.NativeUtilityBars.SetEditing, Runtime.IsEditing(), previous == true)
                if not restored then reason = tostring(reason) .. " Utility restoration: " .. tostring(detail) end
                restored, detail = RefreshGroups()
                if not restored then reason = tostring(reason) .. " Merge restoration: " .. tostring(detail) end
            end
        end
        RefreshView()
        return ok, reason
    end

    local function LayoutAvailable(id)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        if not Bars.Services.BarLayout.ValidID(id) then
            return false, "Choose an action bar, pet bar or form bar."
        end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        if Runtime.GetMergeOwner(id) ~= id and Runtime.GetUseGroupSettings(id) then
            return false, "Turn off Use group settings to customize this bar."
        end
        return true
    end
    function Runtime.GetMergeOwner(id)
        local service = Bars.Services.BarMerging
        if not service or not service.ValidID(id) then return id end
        return service.Read(state.store and state.store.barMerges, id)
    end
    function Runtime.GetMergeCount(id)
        if id == 7 or id == 8 then return 10 end
        if not Bars.Services.BarConfig.ValidOrdinaryID(id) then return 12 end
        local store = state.store or {}
        local groups = Bars.Services.BarMerging.OrdinaryGroups(store.barMerges, store.mergeStyleOverrides, store.mergeSides)
        local _, count = Bars.Services.BarMerging.Read(groups, id)
        return count or 12
    end
    function Runtime.GetUseGroupSettings(id)
        return not (state.store and state.store.mergeStyleOverrides and state.store.mergeStyleOverrides[id] == true)
    end
    local function SetUseGroupSettings(id, enabled)
        if not Runtime.IsAvailable() or not Bars.Services.BarMerging.ValidID(id) or type(enabled) ~= "boolean" then
            return false, "Choose whether this bar uses its group's settings."
        end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        local previous, candidate = store.mergeStyleOverrides, {}
        local before = Bars.Services.BarMerging.CopyOverrides(previous)
        for key, value in pairs(previous or {}) do candidate[key] = value end
        candidate[id] = not enabled and true or nil
        local ended, reason = CallLifecycle(Bars.Modules.Editor.End)
        if not ended then return false, reason end
        if Bars.Modules.BindingEditor then
            ended, reason = CallLifecycle(Bars.Modules.BindingEditor.Cancel)
            if not ended then return false, reason end
        end
        if BootyActionBarsDB ~= store or store.mergeStyleOverrides ~= previous
            or not Bars.Services.BarMerging.EqualOverrides(previous, before) then return false, "Group style ownership changed." end
        store.mergeStyleOverrides = candidate
        local expected = Bars.Services.BarMerging.CopyOverrides(candidate)
        Bars.Core.Engine.MarkLayoutChanged()
        local ok, message = SyncEngine()
        if not ok or BootyActionBarsDB ~= store or store.mergeStyleOverrides ~= candidate
            or not Bars.Services.BarMerging.EqualOverrides(candidate, expected) then
            if BootyActionBarsDB == store and store.mergeStyleOverrides == candidate
                and Bars.Services.BarMerging.EqualOverrides(candidate, expected) then store.mergeStyleOverrides = previous end
            local restored, detail = SyncEngine()
            message = message or "Group style ownership changed while applying."
            if not restored then message = tostring(message) .. " Restoration: " .. tostring(detail) end
            RefreshView(); return false, message
        end
        RefreshView(); return true
    end
    function Runtime.SetUseGroupSettings(id, enabled)
        if state.groupStyleBusy then return false, "Group appearance is already being changed." end
        state.groupStyleBusy = true
        local ok, failure = CallLifecycle(SetUseGroupSettings, id, enabled)
        state.groupStyleBusy = nil
        return ok, failure
    end
    function Runtime.GetMergeSide(id)
        return state.store and state.store.mergeSides and state.store.mergeSides[id]
    end
    local function SetMergeSide(id, side)
        local service = Bars.Services.BarMerging
        if not Runtime.IsAvailable() or not service.ValidID(id) or Runtime.GetMergeOwner(id) == id then
            return false, "Choose a merged member."
        end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        local previous, before = store.mergeSides, service.CopySides(store.mergeSides)
        local candidate = service.CopySides(previous); candidate[id] = side
        local valid, reason = service.ValidateSides(candidate)
        if not valid then return false, reason end
        if service.EqualSides(candidate, previous) then return true end
        local ended, detail = CallLifecycle(Bars.Modules.Editor.End)
        if not ended then return false, detail end
        if Bars.Modules.BindingEditor then
            ended, detail = CallLifecycle(Bars.Modules.BindingEditor.Cancel)
            if not ended then return false, detail end
        end
        if BootyActionBarsDB ~= store or store.mergeSides ~= previous or not service.EqualSides(previous, before) then
            return false, "Merge side ownership changed."
        end
        store.mergeSides = candidate
        local expected = service.CopySides(candidate)
        Bars.Core.Engine.MarkLayoutChanged()
        local ok, message = SyncEngine()
        local owned = BootyActionBarsDB == store and store.mergeSides == candidate and service.EqualSides(candidate, expected)
        if not ok or not owned then
            if owned then store.mergeSides = previous end
            local restored, why = SyncEngine()
            message = message or "Merge side ownership changed while applying."
            if not restored then message = tostring(message) .. " Restoration: " .. tostring(why) end
            RefreshView(); return false, message
        end
        RefreshView(); return true
    end
    function Runtime.SetMergeSide(id, side)
        if state.mergeSideBusy then return false, "Merge side is already being changed." end
        state.mergeSideBusy = true
        local ok, failure = CallLifecycle(SetMergeSide, id, side)
        state.mergeSideBusy = nil
        return ok, failure
    end
    function Runtime.SetBarMerge(id, destination)
        if not Runtime.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local store, failure = Bars.Database.Ensure()
        if not store then return false, failure end
        local service = Bars.Services.BarMerging
        local candidate, reason = service.SetDestination(store.barMerges, id, destination)
        if not candidate then return false, reason end
        if service.Equal(candidate, store.barMerges) then return true end
        local previous, before = store.barMerges, service.Copy(store.barMerges)
        local enabled = store.trialBarEnabled
        local ended, detail = CallLifecycle(Bars.Modules.Editor.End)
        if not ended then return false, detail end
        if Bars.Modules.BindingEditor then
            ended, detail = CallLifecycle(Bars.Modules.BindingEditor.Cancel)
            if not ended then return false, detail end
        end
        if BootyActionBarsDB ~= store or store.barMerges ~= previous or not service.Equal(previous, before)
            or store.trialBarEnabled ~= enabled then
            return false, "Action bar merge settings changed while cancelling input."
        end
        store.barMerges = candidate
        local expected = service.Copy(candidate)
        Bars.Core.Engine.MarkLayoutChanged()
        local ok, message = CallLifecycle(SyncEngine)
        local owned = BootyActionBarsDB == store and store.barMerges == candidate and service.Equal(candidate, expected)
        if not ok or not owned then
            message = message or "Action bar merge settings ownership changed while applying."
            if BootyActionBarsDB == store and store.barMerges == candidate and service.Equal(candidate, expected) then
                store.barMerges, store.trialBarEnabled = previous, enabled
            end
            local restored, restoration = CallLifecycle(SyncEngine)
            if not restored then message = tostring(message) .. " Restoration: " .. tostring(restoration) end
            RefreshView(); return false, message
        end
        RefreshView(); return true
    end

    function Runtime.SetBarScale(id, percent)
        local valid, reason = LayoutAvailable(id)
        if not valid then return false, reason end
        local ok, failure = Bars.Modules.Editor.SetScale(id, percent)
        return FinishLayout(ok, failure)
    end

    local function SetGridPreference(id, key, value, validator, maximum)
        if not validator(value) then return false, "Choose an integer " .. key .. " value from " .. (key == "columns" and 1 or 0) .. " to " .. maximum .. "." end
        local valid, reason = LayoutAvailable(id)
        if not valid then return false, reason end
        local layout, failure = Bars.Modules.Editor.GetLayout(id)
        if not layout then return false, failure end
        layout[key] = value
        local ok, message = Bars.Modules.Editor.SetGrid(id, layout.columns, layout.spacing)
        return FinishLayout(ok, message)
    end

    function Runtime.SetBarColumns(id, columns)
        if (id == 7 or id == 8) and type(columns) == "number" and columns > 10 then return false, "Pet and form bars support at most 10 columns." end
        local maximum = Runtime.GetMergeCount(id)
        if type(columns) == "number" and columns > maximum then return false, "The column count exceeds this bar's slots." end
        return SetGridPreference(id, "columns", columns, Bars.Services.BarLayout.ValidColumns, maximum)
    end

    function Runtime.SetBarSpacing(id, spacing)
        return SetGridPreference(id, "spacing", spacing, Bars.Services.BarLayout.ValidSpacing, 20)
    end

    function Runtime.SetBarDisplay(id, key, enabled)
        if not Bars.Services.BarLayout.ValidDisplayKey(key) or type(enabled) ~= "boolean" then
            return false, "Choose a known visibility or appearance toggle."
        end
        local valid, reason = LayoutAvailable(id)
        if not valid then return false, reason end
        local ok, failure = Bars.Modules.Editor.SetDisplay(id, key, enabled)
        return FinishLayout(ok, failure)
    end

    function Runtime.SetBarAppearance(id, key, value)
        local valid, reason = LayoutAvailable(id)
        if not valid then return false, reason end
        local ok, failure = Bars.Modules.Editor.SetAppearance(id, key, value)
        return FinishLayout(ok, failure)
    end

    function Runtime.SetBarColor(id, group, rgba)
        local valid, reason = LayoutAvailable(id)
        if not valid then return false, reason end
        local owner, failure = Bars.Database.Ensure()
        if not owner then return false, failure end
        local ok, message = CallLifecycle(Bars.Modules.Editor.SetColor, id, group, rgba)
        if not ok and BootyActionBarsDB ~= owner then
            local restored, restoreFailure = CallLifecycle(SyncEngine)
            if not restored then message = tostring(message) .. " Resynchronization: " .. tostring(restoreFailure) end
        end
        return FinishLayout(ok, message)
    end

    function Runtime.SetBarPosition(id, x, y)
        if Runtime.GetMergeOwner(id) ~= id then return false, "The primary bar controls the group's position." end
        local valid, reason = LayoutAvailable(id)
        if not valid then return false, reason end
        local ok, failure = Bars.Modules.Editor.SetPosition(id, x, y)
        return FinishLayout(ok, failure)
    end
    function Runtime.ResetBarLayout(id)
        if Runtime.GetMergeOwner(id) ~= id then return false, "Unmerge this bar before resetting its layout." end
        local valid, reason = LayoutAvailable(id)
        if not valid then return false, reason end
        local ok, failure = Bars.Modules.Editor.Reset(id)
        return FinishLayout(ok, failure)
    end
end
