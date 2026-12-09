local Bars = BootyActionBars
local Layout, UI = Bars.Services.BarLayout, Bars.UI.ComponentsAPI
local Config = Bars.Services.BarConfig
local Editor = {}
Bars.Modules.Editor = Editor
local state = {active = false, editing = false, subscribed = false, handles = {}, drags = {}, handleFailures = {},
    anchors = {}, anchorFailures = {}, showAnchors = false, showGrid = false}
local CancelDrag, EnsureHandle, ContextEvent
local function MergeOwner(id)
    if not Config.ValidOrdinaryID(id) or not Bars.Services.BarMerging then return id, Layout.SlotCount(id) end
    local store = state.store or {}
    local groups, failure = state.ordinaryGroups
    if not groups then groups, failure = Bars.Services.BarMerging.OrdinaryGroups(store.barMerges, store.mergeStyleOverrides, store.mergeSides) end
    if not groups then return nil, failure end
    return Bars.Services.BarMerging.Read(groups, id)
end
local function Slots(id)
    local _, count = MergeOwner(id)
    return count
end
local function Independent(id)
    local store = state.store or {}
    if Bars.Services.BarMerging.StyleOwner(store, id) ~= id then return false, "Turn off Use group settings to customize this bar." end
    return true
end

local function Run(callback, first, second, third, fourth)
    local oldThis, oldEvent, oldArg = this, event, arg1
    local ran, result, detail, extra = pcall(callback, first, second, third, fourth)
    this, event, arg1 = oldThis, oldEvent, oldArg
    if not ran then return false, tostring(result) end
    return true, result, detail, extra
end
local function Try(callback, first, second, third, fourth)
    local ran, result, detail = Run(callback, first, second, third, fourth)
    if not ran then return false, result end
    if result == false then return false, detail or "Action bar editing could not be completed." end
    return true, result, detail
end
local function Report(failure)
    failure = tostring(failure)
    if state.failure ~= failure then BootyLib.Print("BootyActionBars: " .. failure) end
    state.failure = failure
end
local function LiveView(id)
    if id == 7 or id == 8 then return Bars.APIs.SpecialBars and Bars.APIs.SpecialBars.GetLayoutSurface(id) end
    return Bars.APIs.Engine.GetLayoutSurface(id)
end
local function View(id)
    if MergeOwner(id) ~= id then return nil end
    local live = LiveView(id)
    if live and not live:IsPreview() and live.frame:IsVisible() then return live end
    local anchor = state.anchors[id]
    if state.editing and state.showAnchors and anchor and anchor.frame:IsVisible() then return anchor end
    return live
end
local function Screen(withCenter)
    local width, height = UI.GetFrameSpan(UIParent)
    local scale = UIParent:GetEffectiveScale()
    if not Layout.Finite(width) or width <= 0 or not Layout.Finite(height) or height <= 0
        or not Layout.Finite(scale) or scale <= 0 then error("Action bar screen context is unavailable.") end
    local context = {width = width, height = height, scale = scale}
    if withCenter then
        context.x, context.y = UIParent:GetCenter()
        if not Layout.Finite(context.x) or not Layout.Finite(context.y) then error("The screen center is unavailable.") end
    end
    return context
end
local function SameContext(first, second)
    return first and second and first.width == second.width and first.height == second.height
        and first.scale == second.scale and first.x == second.x and first.y == second.y
end
local function Drawing(view, value, repair, geometry)
    local frame = view.frame
    if geometry ~= false then
        frame:SetScale(value.scale)
        local actual = frame:GetScale()
        if not Layout.Finite(actual) or math.abs(actual - value.scale) > 0.0001 then error("The client declined the action bar scale.") end
        local arranged, failure = view:SetGrid(value)
        if arranged == false then error(failure or "The client declined the action bar grid.") end
    end
    local displayed, displayFailure = view:SetDisplay(value, repair)
    if displayed == false then error(displayFailure or "The client declined the action bar display settings.") end
    if geometry ~= false then
        frame:ClearAllPoints(); frame:SetPoint("CENTER", UIParent, "CENTER", value.anchorX, value.anchorY)
        if frame.SetUserPlaced then frame:SetUserPlaced(false) end
    end
    return true
end
local function ApplyRecord(view, record, force)
    local context = Screen(false)
    local value, failure = Layout.Resolve(view.id, record, context.width, context.height, Slots(view.id))
    if not value then return false, failure end
    value.parentScale = context.scale
    local previous = view:GetDrawing()
    if not force and view:IsDisplayReady() and Layout.EqualDrawing(previous, value) then return true end
    local geometry = force == true or not Layout.EqualGeometry(previous, value)
    local ok, reason = Try(Drawing, view, value, false, geometry)
    if not ok then
        if previous then
            local restored, restoreFailure = Try(Drawing, view, previous, true, geometry)
            if not restored then
                view:InvalidateDrawing()
                reason = reason .. " Restoration: " .. tostring(restoreFailure)
            end
        end
        return false, reason
    end
    view:SetDrawing(value)
    return true
end
function Editor.Configure(store)
    if type(store) ~= "table" then return false, "Action bar layout settings are unavailable." end
    local ok, failure = Layout.ValidateLayouts(store.barLayouts)
    if not ok then return false, failure end
    ok, failure = Layout.ValidateGlobal(store.globalLayout)
    if not ok then return false, failure end
    local groups; groups, failure = Bars.Services.BarMerging.OrdinaryGroups(store.barMerges, store.mergeStyleOverrides, store.mergeSides)
    if not groups then return false, failure end
    state.ordinaryGroups = groups
    state.store = store
    return true
end
function Editor.GetLayout(id)
    if not Layout.ValidID(id) then return nil, "Choose an action bar." end
    id = MergeOwner(id)
    if not state.store then return Layout.Read(nil, id, nil, Slots(id)) end
    return Layout.ReadEffective(state.store, id, Slots(id))
end
function Editor.GetGlobalLayout() return Layout.ReadGlobal(state.store and state.store.globalLayout) end
function Editor.ApplyView(view, force)
    if view and view.GetLayoutSurface then view = view:GetLayoutSurface() end
    if not view or not Layout.ValidID(view.id) then return false, "Action bar view identity is unavailable." end
    if MergeOwner(view.id) ~= view.id then return true end
    local record, failure = Editor.GetLayout(view.id)
    if not record then return false, failure end
    local ran, ok, reason = Run(ApplyRecord, view, record, force)
    if not ran then return false, ok end
    return ok, reason
end
local function Owner()
    local store, failure = Bars.Database.Ensure()
    if not store then return nil, failure or "Action bar layout settings are unavailable." end
    if store ~= state.store then return nil, "Action bar saved layout ownership changed." end
    local ok, reason = Layout.ValidateLayouts(store.barLayouts)
    if not ok then return nil, reason end
    ok, reason = Layout.ValidateGlobal(store.globalLayout)
    if not ok then return nil, reason end
    if Bars.Services.BarMerging then
        ok, reason = Bars.Services.BarMerging.Validate(store.barMerges)
        if not ok then return nil, reason end
    end
    return store
end
local function SameMerges(store, reference, snapshot)
    return store.barMerges == reference and (not Bars.Services.BarMerging or Bars.Services.BarMerging.Equal(reference, snapshot))
end
local function Equal(first, second)
    return Layout.EqualShared(first, second) and first.x == second.x and first.y == second.y
        and first.useGlobalLayout == second.useGlobalLayout and first.localLayoutSaved == second.localLayoutSaved
end
local function Copy(value)
    local result = {}
    for key, item in pairs(value or {}) do result[key] = item end
    return result
end
local function Same(first, second)
    for key, value in pairs(first or {}) do if not second or second[key] ~= value then return false end end
    for key, value in pairs(second or {}) do if not first or first[key] ~= value then return false end end
    return true
end
local function LocalRecord(id, value, original)
    local record = Copy(original)
    record.scalePct, record.x, record.y = value.scalePct, value.x, value.y
    for _, key in ipairs(Layout.GlobalKeys) do
        if key ~= "scalePct" then
            if not Layout.ExplicitKeys[key] and value[key] == Layout.DefaultValue(key, id) then record[key] = nil else record[key] = value[key] end
        end
    end
    record.useGlobalLayout, record.localLayoutSaved = value.useGlobalLayout, value.localLayoutSaved
    return record
end
local function Commit(id, candidate, reset, expected, positionOnly, rawCandidate)
    local independent, detail = Independent(id)
    if not independent then return false, detail end
    local store, failure = Owner()
    if not store then return false, failure end
    local layouts, original = store.barLayouts, store.barLayouts and store.barLayouts[id]
    local global, beforeGlobal = store.globalLayout, Copy(store.globalLayout)
    local merges = store.barMerges
    local beforeMerges = Bars.Services.BarMerging and Bars.Services.BarMerging.Copy(merges)
    local beforeRecord = Copy(original)
    local previous, reason = Layout.Read(layouts, id, global, Slots(id))
    if not previous then return false, reason end
    if expected and (store ~= expected.store or layouts ~= expected.layouts or original ~= expected.record
        or not Equal(previous, expected.original)) then return false, "Action bar layout changed while dragging." end
    local changed = not Equal(previous, candidate)
    if reset and original == nil and not changed then return true end
    if rawCandidate and not Same(rawCandidate, original) then changed = true end
    if not changed and not expected then return true end
    local record
    if positionOnly then
        record = Copy(original)
        if not original then
            record.scalePct, record.useGlobalLayout, record.localLayoutSaved = 100, true, false
        end
        record.x, record.y = candidate.x, candidate.y
    else record = rawCandidate or LocalRecord(id, candidate, original) end
    local view = View(id)
    -- Cancel held input as before, while pure styling preserves the pointer
    -- state so the new hover style can repaint immediately.
    if view then
        local preserveHover = not reset and Layout.EqualGeometry(previous, candidate)
            and previous.x == candidate.x and previous.y == candidate.y
        local ok, message = Try(view.CancelInput, view, false, preserveHover)
        if not ok then return false, message end
    end
    -- Profiling must also see attempted geometry changes which are rolled
    -- back after a native setter failure.
    Bars.APIs.Engine.MarkLayoutChanged()
    if view and view.frame:IsVisible() then
        local ok, message = ApplyRecord(view, candidate, false)
        if not ok then return false, message end
    end
    local current, message = Owner()
    local after = Layout.Read(store.barLayouts, id, store.globalLayout, Slots(id))
    if current ~= store or store.barLayouts ~= layouts or (layouts and layouts[id]) ~= original
        or store.globalLayout ~= global or not Same(global, beforeGlobal) or not Same(original, beforeRecord)
        or not Equal(after, previous) or not SameMerges(store, merges, beforeMerges) then
        -- The later saved value wins. Refresh it without writing our candidate.
        local rejected = message or "Action bar saved layout ownership changed during editing."
        if view and current == store then
            local restored, repairFailure = Editor.ApplyView(view, false)
            if not restored then rejected = rejected .. " Restoration: " .. tostring(repairFailure) end
        end
        return false, rejected
    end
    if not changed then return true end
    if not layouts then layouts = {}; store.barLayouts = layouts end
    layouts[id] = record
    state.failure = nil
    return true
end
local function LocalSettings(id)
    local independent, reason = Independent(id)
    if not independent then return nil, reason end
    local record, failure = Editor.GetLayout(id)
    if not record then return nil, failure end
    if record.useGlobalLayout then return nil, "Turn off Use global settings before changing this bar's local settings." end
    return record
end
local function Capture(view, context)
    local x, y = view.frame:GetCenter()
    return Layout.Capture(x, y, view.frame:GetEffectiveScale(), context.scale, context.x, context.y)
end
local function SetScale(id, percent)
    if not Layout.ValidID(id) or not Layout.ValidScale(percent) then return false, "Choose an action bar and an integer scale from 25 to 500." end
    local cancelled, failure = CancelDrag(id)
    if not cancelled then return false, failure end
    local record, reason = LocalSettings(id)
    if not record then return false, reason end
    if record.scalePct == percent then return true end
    local view = View(id)
    if view and view.frame:IsVisible() then
        local context = Screen(true)
        local x, y = Capture(view, context)
        if x == nil then return false, y end
        record.x, record.y = x, y
    end
    record.scalePct = percent
    return Commit(id, record, false)
end
function Editor.SetScale(id, percent)
    local ran, ok, failure = Run(SetScale, id, percent)
    if not ran then return false, ok end
    return ok, failure
end
local function SetGrid(id, columns, spacing)
    if not Layout.ValidID(id) or not Layout.ValidColumns(columns) or not Layout.ValidSpacing(spacing) then
        return false, "Choose a valid bar, column count and spacing from 0 to 20."
    end
    if columns > Slots(id) then return false, "The column count exceeds this bar's slots." end
    local record, failure = LocalSettings(id)
    if not record then return false, failure end
    if record.columns == columns and record.spacing == spacing then return true end
    local cancelled, reason = CancelDrag(id)
    if not cancelled then return false, reason end
    record, failure = LocalSettings(id)
    if not record then return false, failure end
    local view = View(id)
    if view then
        if view.frame:IsVisible() then
            local context = Screen(true)
            local x, y = Capture(view, context)
            if x == nil then return false, y end
            record.x, record.y = x, y
        end
    end
    record.columns, record.spacing = columns, spacing
    return Commit(id, record, false)
end
function Editor.SetGrid(id, columns, spacing)
    local ran, ok, failure = Run(SetGrid, id, columns, spacing)
    if not ran then return false, ok end
    return ok, failure
end
local function SetDisplay(id, key, value)
    if not Layout.ValidID(id) or not Layout.ValidDisplayKey(key) or type(value) ~= "boolean" then
        return false, "Choose an action bar and a true or false display setting."
    end
    local record, failure = LocalSettings(id)
    if not record then return false, failure end
    if record[key] == value then return true end
    local cancelled, reason = CancelDrag(id)
    if not cancelled then return false, reason end
    record, failure = LocalSettings(id)
    if not record then return false, failure end
    record[key] = value
    if key == "nativeTexture" then record.nativeBackground, record.nativeBorder = value, value end
    return Commit(id, record, false)
end
function Editor.SetDisplay(id, key, value)
    local ran, ok, failure = Run(SetDisplay, id, key, value)
    if not ran then return false, ok end
    return ok, failure
end
local function SetAppearance(id, key, value)
    if not Layout.ValidID(id) or not Layout.ValidAppearance(key, value) then return false, "Invalid action bar appearance value." end
    local cancelled, failure = CancelDrag(id)
    if not cancelled then return false, failure end
    local record, reason = LocalSettings(id)
    if not record then return false, reason end
    if record[key] == value then return true end
    local view = View(id)
    if key == "buttonSize" and view and view.frame:IsVisible() then
        local context = Screen(true)
        local x, y = Capture(view, context)
        if x == nil then return false, y end
        record.x, record.y = x, y
    end
    record[key] = value
    if key=="gryphons" then Layout.ApplyLegacySideChoice(record,value) end
    if key == "labelFontSize" then for _, prefix in ipairs({"hotkey","count","macro"}) do record[prefix .. "FontSize"] = value end end
    if key == "hoverMode" then
        record.hoverBackgroundShadow, record.hoverBorderShadow, record.hoverBorder = value == "shadow", value == "default", value == "border"
    elseif key == "hoverSize" or key == "hoverRadius" then
        local suffix = key == "hoverSize" and "Size" or "Radius"
        for _, prefix in ipairs({"hoverBackground", "hoverShadow", "hoverOutline"}) do record[prefix .. suffix] = value end
    end
    return Commit(id, record, false)
end
function Editor.SetAppearance(id, key, value)
    local ran, ok, failure = Run(SetAppearance, id, key, value)
    if not ran then return false, ok end
    return ok, failure
end
local function SetColor(id, group, rgba)
    if not Layout.ValidID(id) then return false, "Choose an action bar." end
    local patch, reason = Layout.ColorPatch(group, rgba)
    if not patch then return false, reason end
    local cancelled, failure = CancelDrag(id)
    if not cancelled then return false, failure end
    local record, message = LocalSettings(id)
    if not record then return false, message end
    for key, value in pairs(patch) do record[key] = value end
    if group == "hover" then
        for _, prefix in ipairs({"hoverBackground", "hoverShadow", "hoverOutline"}) do
            for _, channel in ipairs({"R", "G", "B", "A"}) do record[prefix .. channel] = patch["hover" .. channel] end
        end
    end
    return Commit(id, record, false)
end
function Editor.SetColor(id, group, rgba)
    local ran, ok, failure = Run(SetColor, id, group, rgba)
    if not ran then return false, ok end
    return ok, failure
end
local function SetPosition(id, x, y)
    if not Layout.ValidID(id) or not Layout.Finite(x) or not Layout.Finite(y) then return false, "Invalid action bar position." end
    local cancelled, failure = CancelDrag(id)
    if not cancelled then return false, failure end
    local record, reason = Editor.GetLayout(id)
    if not record then return false, reason end
    record.x, record.y = x, y
    return Commit(id, record, false, nil, true)
end
function Editor.SetPosition(id, x, y)
    local ran, ok, failure = Run(SetPosition, id, x, y)
    if not ran then return false, ok end
    return ok, failure
end
local function Reset(id)
    if not Layout.ValidID(id) then return false, "Choose an action bar." end
    local ok, failure = CancelDrag(id)
    if not ok then return false, failure end
    local current, reason = Editor.GetLayout(id)
    if not current then return false, reason end
    local localRecord = Layout.ReadLocal(nil, id)
    localRecord.useGlobalLayout, localRecord.localLayoutSaved = current.useGlobalLayout, current.localLayoutSaved
    local candidate = Layout.Read({[id] = localRecord}, id, state.store.globalLayout, Slots(id))
    return Commit(id, candidate, true, nil, false, LocalRecord(id, localRecord, state.store.barLayouts and state.store.barLayouts[id]))
end
function Editor.Reset(id)
    local ran, ok, failure = Run(Reset, id)
    if not ran then return false, ok end
    return ok, failure
end
CancelDrag = function(id)
    local drag = state.drags[id]
    if not drag then return true end
    state.drags[id] = nil
    local frame, firstFailure = drag.view.frame, nil
    local ok, reason = Try(frame.StopMovingOrSizing, frame)
    if not ok then firstFailure = reason end
    if frame.SetUserPlaced then
        ok, reason = Try(frame.SetUserPlaced, frame, false)
        if not ok and not firstFailure then firstFailure = reason end
    end
    ok, reason = Editor.ApplyView(drag.view, true)
    if not ok and not firstFailure then firstFailure = reason end
    return firstFailure == nil, firstFailure
end
local function CancelAll()
    local firstFailure
    for _, id in ipairs(Config.LayoutIDs) do
        local ok, failure = CancelDrag(id)
        if not ok and not firstFailure then firstFailure = failure end
    end
    return firstFailure == nil, firstFailure
end
local function SetUseGlobalLayout(id, enabled)
    if not Layout.ValidID(id) or type(enabled) ~= "boolean" then return false, "Choose an action bar and whether to use global settings." end
    local independent, detail = Independent(id)
    if not independent then return false, detail end
    local cancelled, failure = CancelDrag(id)
    if not cancelled then return false, failure end
    local store, reason = Owner()
    if not store then return false, reason end
    local effective = Layout.Read(store.barLayouts, id, store.globalLayout, Slots(id))
    if effective.useGlobalLayout == enabled then return true end
    local localValue = Layout.ReadLocal(store.barLayouts, id)
    if not enabled and not localValue.localLayoutSaved then
        for _, key in ipairs(Layout.GlobalKeys) do localValue[key] = effective[key] end
    end
    localValue.useGlobalLayout, localValue.localLayoutSaved = enabled, true
    local raw = LocalRecord(id, localValue, store.barLayouts and store.barLayouts[id])
    local proposed = Copy(store.barLayouts); proposed[id] = raw
    local candidate = Layout.Read(proposed, id, store.globalLayout, Slots(id))
    return Commit(id, candidate, false, nil, false, raw)
end
function Editor.SetUseGlobalLayout(id, enabled)
    local ran, ok, failure = Run(SetUseGlobalLayout, id, enabled)
    if not ran then return false, ok end
    return ok, failure
end
local function CopyGlobalSettings(id)
    if not Layout.ValidID(id) then return false, "Choose an action, pet or form bar." end
    local independent, reason = Independent(id)
    if not independent then return false, reason end
    local cancelled, failure = CancelDrag(id)
    if not cancelled then return false, failure end
    local store; store, failure = Owner()
    if not store then return false, failure end
    local value = Layout.ReadLocal(store.barLayouts, id)
    local global; global, failure = Layout.ReadGlobal(store.globalLayout)
    if not global then return false, failure end
    for _, key in ipairs(Layout.GlobalKeys) do value[key] = global[key] end
    value.useGlobalLayout, value.localLayoutSaved = false, true
    local raw = LocalRecord(id, value, store.barLayouts and store.barLayouts[id])
    local proposed = Copy(store.barLayouts); proposed[id] = raw
    local candidate; candidate, failure = Layout.Read(proposed, id, store.globalLayout, Slots(id))
    if not candidate then return false, failure end
    return Commit(id, candidate, false, nil, false, raw)
end
function Editor.CopyGlobalSettings(id)
    local ran, ok, failure = Run(CopyGlobalSettings, id)
    if not ran then return false, ok end
    return ok, failure
end
local function SetGlobalPatch(patch)
    for key, value in pairs(patch) do
        if not Layout.ValidGlobalValue(key, value) then return false, "Invalid global action bar setting." end
    end
    local store, reason = Owner()
    if not store then return false, reason end
    local current = Layout.ReadGlobal(store.globalLayout)
    local changed = false
    for key, value in pairs(patch) do if current[key] ~= value then changed = true end end
    if not changed then return true end
    local cancelled, failure = CancelAll()
    if not cancelled then return false, failure end
    store, reason = Owner()
    if not store then return false, reason end
    local layouts, global = store.barLayouts, store.globalLayout
    local merges = store.barMerges
    local beforeMerges = Bars.Services.BarMerging and Bars.Services.BarMerging.Copy(merges)
    local beforeGlobal, beforeLayouts, records = Copy(global), Copy(layouts), {}
    for _, id in ipairs(Config.LayoutIDs) do records[id] = Copy(layouts and layouts[id]) end
    local proposed = Copy(global)
    for key in pairs(Layout.ExplicitKeys) do proposed[key] = current[key] end
    for key, value in pairs(patch) do
        if not Layout.ExplicitKeys[key] and value == Layout.DefaultValue(key) then proposed[key] = nil else proposed[key] = value end
    end
    Layout.ApplyLegacySideChoice(proposed,patch.gryphons)
    local function Owned()
        local owner = Owner()
        if owner ~= store or store.barLayouts ~= layouts or store.globalLayout ~= global
            or not Same(global, beforeGlobal) or not Same(layouts, beforeLayouts) or not SameMerges(store, merges, beforeMerges) then return false end
        for _, id in ipairs(Config.LayoutIDs) do if not Same(layouts and layouts[id], records[id]) then return false end end
        return true
    end
    local function Repair(message)
        -- Repair from the current owner, including a later hook's values. A
        -- replacement store belongs to Runtime's lifecycle, not this editor.
        local owner = Owner()
        if owner == store then
            for _, id in ipairs(Config.LayoutIDs) do
                local view = View(id)
                if view and view.frame:IsVisible() then
                    local ok, failure = Try(Editor.ApplyView, view, false)
                    if not ok then message = tostring(message) .. " Restoration: " .. tostring(failure) end
                end
            end
        end
        return false, message
    end
    for _, id in ipairs(Config.LayoutIDs) do
        local view = View(id)
        if view then
            local previous = Layout.Read(layouts, id, global, Slots(id))
            local candidate = Layout.Read(layouts, id, proposed, Slots(id))
            if not previous or not candidate then return false, "Global action bar geometry is unavailable." end
            local ok, message = Try(view.CancelInput, view, false, Layout.EqualGeometry(previous, candidate))
            if not ok then return false, message end
        end
    end
    if not Owned() then return Repair("Global action bar settings ownership changed while cancelling input.") end
    Bars.APIs.Engine.MarkLayoutChanged()
    local firstFailure
    for _, id in ipairs(Config.LayoutIDs) do
        local view = View(id)
        if view and view.frame:IsVisible() then
            local candidate, message = Layout.Read(layouts, id, proposed, Slots(id))
            local ok
            if candidate then ok, message = Try(ApplyRecord, view, candidate, false) else ok = false end
            if not ok then firstFailure = message; break end
            if not Owned() then firstFailure = "Global action bar settings ownership changed while drawing."; break end
        end
    end
    if not firstFailure and not Owned() then firstFailure = "Global action bar settings ownership changed before saving." end
    if firstFailure then return Repair(firstFailure) end
    store.globalLayout = proposed
    state.failure = nil
    return true
end
function Editor.SetGlobalLayout(key, value)
    if not Layout.ValidGlobalValue(key, value) then return false, "Invalid global action bar setting." end
    local patch = {[key] = value}
    if key == "labelFontSize" then for _, prefix in ipairs({"hotkey","count","macro"}) do patch[prefix .. "FontSize"] = value end end
    if key == "nativeTexture" then patch.nativeBackground, patch.nativeBorder = value, value end
    if key == "hoverMode" then
        patch.hoverBackgroundShadow, patch.hoverBorderShadow, patch.hoverBorder = value == "shadow", value == "default", value == "border"
    elseif key == "hoverSize" or key == "hoverRadius" then
        local suffix = key == "hoverSize" and "Size" or "Radius"
        for _, prefix in ipairs({"hoverBackground", "hoverShadow", "hoverOutline"}) do patch[prefix .. suffix] = value end
    end
    local ran, ok, failure = Run(SetGlobalPatch, patch)
    if not ran then return false, ok end
    return ok, failure
end
function Editor.SetGlobalColor(group, rgba)
    local ran, patch, reason = Run(Layout.ColorPatch, group, rgba)
    if not ran then return false, patch end
    if not patch then return false, reason end
    if group == "hover" then
        for _, prefix in ipairs({"hoverBackground", "hoverShadow", "hoverOutline"}) do
            for _, channel in ipairs({"R", "G", "B", "A"}) do patch[prefix .. channel] = patch["hover" .. channel] end
        end
    end
    local ok, failure
    ran, ok, failure = Run(SetGlobalPatch, patch)
    if not ran then return false, ok end
    return ok, failure
end
local function ApplyGameButtonDefaults(id)
    local patch = Layout.GameButtonDefaults()
    if id == "global" then return SetGlobalPatch(patch) end
    if not Layout.ValidID(id) then return false, "Choose an action, pet or form bar." end
    local cancelled, failure = CancelDrag(id)
    if not cancelled then return false, failure end
    local record, reason = LocalSettings(id)
    if not record then return false, reason end
    for key,value in pairs(patch) do record[key]=value end
    return Commit(id,record,false)
end
function Editor.ApplyGameButtonDefaults(id)
    local ran,ok,failure=Run(ApplyGameButtonDefaults,id)
    if not ran then return false,ok end
    return ok,failure
end
local function DragStart(id)
    local view = View(id)
    if not state.editing or not state.active or not view or not view.frame:IsVisible() then return false, "Action bar editing is inactive." end
    local store, failure = Owner()
    if not store then return false, failure end
    local ok, reason = CancelAll()
    if not ok then return false, reason end
    local context, original = Screen(true), Layout.Read(store.barLayouts, id, store.globalLayout, Slots(id))
    ok, reason = Try(view.CancelInput, view)
    if not ok then return false, reason end
    state.drags[id] = {view = view, store = store, layouts = store.barLayouts,
        record = store.barLayouts and store.barLayouts[id], original = original, context = context}
    Bars.APIs.Engine.MarkLayoutChanged()
    ok, reason = Try(view.frame.StartMoving, view.frame)
    if not ok then CancelDrag(id); return false, reason end
    return true
end
local function DragStop(id)
    local drag = state.drags[id]
    if not drag then return true end
    local ok, failure = Try(drag.view.frame.StopMovingOrSizing, drag.view.frame)
    if not ok then CancelDrag(id); return false, failure end
    if not state.editing or not state.active or not drag.view.frame:IsVisible() then return CancelDrag(id) end
    local context = Screen(true)
    if not SameContext(context, drag.context) then return CancelDrag(id) end
    local x, y = Capture(drag.view, context)
    if x == nil then CancelDrag(id); return false, y end
    local candidate = {}
    -- Moving changes only the position of the normalized durable layout.
    for key, value in pairs(drag.original) do candidate[key] = value end
    candidate.x, candidate.y = x, y
    local committed, reason = Commit(id, candidate, false, drag, true)
    if not committed then CancelDrag(id); return false, reason end
    state.drags[id] = nil
    return true
end
local function Start()
    local ran, ok, failure = Run(DragStart, this.editBarId)
    if not ran then ok, failure = false, ok end
    if not ok then Report(failure); CancelAll() end
end
local function Stop()
    local ran, ok, failure = Run(DragStop, this.editBarId)
    if not ran then ok, failure = false, ok end
    if not ok then Report(failure); CancelAll() end
end
local function Hidden()
    local ok, failure = CancelDrag(this.editBarId)
    if not ok then Report(failure) end
end
local function CreateHandle(view)
    local name = "BootyActionBarsBar" .. view.id .. "MoveHandle"
    if _G[name] then error("An action bar editing handle already owns this name.") end
    local drawing = view:GetDrawing()
    if not drawing then error("Action bar geometry is unavailable for its editing handle.") end
    -- A transparent hit target intercepts the whole bar while its live icons
    -- and cooldowns remain visible below it. The existing outline owns gold.
    local handle = UI.CreateControl(name, view.frame)
    state.handles[view.id] = handle
    handle:Hide()
    handle:SetWidth(drawing.barWidth); handle:SetHeight(drawing.barHeight)
    handle:EnableMouse(true)
    handle.editBarId = view.id; handle:SetAllPoints(view.frame)
    handle:SetFrameLevel(view.frame:GetFrameLevel() + 10)
    UI.SetProjectButtonOutline(handle, true)
    handle:RegisterForDrag("LeftButton"); handle:Hide()
    return handle
end
EnsureHandle = function(view)
    local id = view.id
    if state.handleFailures[id] then return false, state.handleFailures[id] end
    local handle = state.handles[id]
    if not handle then
        local ran, created = Run(CreateHandle, view)
        if not ran then
            -- Native named frames survive a failed Lua styling factory. Keep
            -- only our own partial control so End can hide/detach it; do not
            -- allocate another handle on the next attempt.
            local partial = _G["BootyActionBarsBar" .. id .. "MoveHandle"]
            if partial and type(partial.GetParent) == "function" then
                local inspected, parent = Run(partial.GetParent, partial)
                if inspected and parent == view.frame then state.handles[id] = partial end
            end
            state.handleFailures[id] = created
            return false, created
        end
        handle, state.handles[id] = created, created
    end
    if handle:GetParent() ~= view.frame then
        local cancelled, failure = CancelDrag(id)
        if not cancelled then return false, failure end
        handle:SetScript("OnHide", nil); handle:Hide()
        handle:SetParent(view.frame); handle:SetAllPoints(view.frame)
        handle:SetFrameLevel(view.frame:GetFrameLevel() + 10)
        UI.SetProjectButtonOutline(handle, true)
    end
    handle:SetScript("OnDragStart", Start); handle:SetScript("OnDragStop", Stop); handle:SetScript("OnHide", Hidden)
    handle:Show()
    return true
end
local function Detach(id)
    local firstFailure
    local view, handle = View(id), state.handles[id]
    if handle then
        for _, name in ipairs({"OnDragStart", "OnDragStop", "OnHide"}) do
            local ok, reason = Try(handle.SetScript, handle, name, nil)
            if not ok and not firstFailure then firstFailure = reason end
        end
        local ok, reason = Try(handle.Hide, handle)
        if not ok and not firstFailure then firstFailure = reason end
    end
    if view then
        if view.SetEditing then
            local ok, reason = Try(view.SetEditing, view, false)
            if not ok and not firstFailure then firstFailure = reason end
        end
        local ok, reason = Try(view.CancelInput, view)
        if not ok and not firstFailure then firstFailure = reason end
    end
    local live = LiveView(id)
    if live and live ~= view then
        if live.SetEditing then
            local ok, reason = Try(live.SetEditing, live, false)
            if not ok and not firstFailure then firstFailure = reason end
        end
        local ok, reason = Try(live.CancelInput, live)
        if not ok and not firstFailure then firstFailure = reason end
    end
    local anchor = state.anchors[id]
    if anchor then
        local ok, reason = Try(anchor.frame.Hide, anchor.frame)
        if not ok and not firstFailure then firstFailure = reason end
    end
    return firstFailure == nil, firstFailure
end
function Editor.CancelPending()
    return CancelAll()
end
function Editor.End()
    state.editing = false
    local ok, firstFailure = CancelAll()
    if Bars.APIs.SpecialBars then
        local ended, failure = Try(Bars.APIs.SpecialBars.SetEditing, false, false)
        if not ended and not firstFailure then firstFailure = failure end
    end
    for _, id in ipairs(Config.LayoutIDs) do
        local detached, failure = Detach(id)
        if not detached and not firstFailure then firstFailure = failure end
    end
    if state.grid then
        local hidden, failure = Try(state.grid.frame.Hide, state.grid.frame)
        if not hidden and not firstFailure then firstFailure = failure end
    end
    return firstFailure == nil, firstFailure
end
function Editor.OnBarHidden(id)
    if id == 1 and MergeOwner(id) == id then return Editor.End() end
    local ok, firstFailure = CancelDrag(id)
    local detached, failure = Detach(id)
    if not detached and not firstFailure then firstFailure = failure end
    return firstFailure == nil, firstFailure
end
local function CreateAnchor(id)
    local name = "BootyActionBarsBar" .. id .. "LayoutAnchor"
    if _G[name] then error("An action bar layout anchor already owns this name.") end
    local frame = UI.CreateContainer(name, UIParent)
    local view = {id = id, frame = frame, geometryAnchor = true, displayReady = true}
    frame:Hide(); frame:SetMovable(true)
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    if frame.SetUserPlaced then frame:SetUserPlaced(false) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    local text = Config.Name(id)
    view.label = UI.CreateComponentLabel(frame, text, "gold")
    view.label:SetPoint("CENTER", frame, "CENTER", 0, 0)
    function view:SetGrid(value)
        self.frame:SetWidth(value.barWidth); self.frame:SetHeight(value.barHeight)
        self.label:SetWidth(math.max(1, value.barWidth - 8)); self.label:SetHeight(math.max(16, value.barHeight - 4))
        return true
    end
    function view:SetDisplay() self.displayReady = true; return true end
    function view:CancelInput() return true end
    local surface = Bars.APIs.BarSurface.Create({id = id, frame = frame, geometryAnchor = true,
        setGrid = function(value) return view:SetGrid(value) end,
        setDisplay = function(value, repair) return view:SetDisplay(value, repair) end,
        cancelInput = function() return true end})
    state.anchors[id] = surface
    return surface
end
local function Anchor(id)
    if state.anchorFailures[id] then return nil, state.anchorFailures[id] end
    if state.anchors[id] then return state.anchors[id] end
    local ran, view = Run(CreateAnchor, id)
    if not ran then state.anchorFailures[id] = view; return nil, view end
    return view
end
function Editor.GetGroupAnchor(id)
    local view, failure = Anchor(id)
    if not view then return nil, failure end
    local ok, reason = Editor.ApplyView(view)
    if not ok then return nil, reason end
    return view
end
function Editor.SetGroupExtent(id, width, height, left, top)
    local handle = state.handles[id]
    if not handle then return true end
    local view = LiveView(id) or state.anchors[id]
    if not view then return true end
    if handle:ClearAllPoints() == false or handle:SetPoint("TOPLEFT", view.frame, "TOPLEFT", left or 0, -(top or 0)) == false
        or handle:SetWidth(width) == false or handle:SetHeight(height) == false then
        return false, "Merged layout handle sizing was declined."
    end
    return true
end
function Editor.GetGroupHandle(id) return state.handles[id] end
local function GridLine(grid, list, index, vertical)
    local line = list[index]
    if not line then
        line = UI.CreateTexture(grid.frame, nil, "BACKGROUND")
        list[index] = line
        UI.SetTextureFill(line, 0.6, 0.6, 0.6)
        line:SetAlpha(0.35)
        if vertical then line:SetWidth(1) else line:SetHeight(1) end
    end
    return line
end
local function DrawGrid()
    if not state.editing or not state.showGrid then
        if state.grid then state.grid.frame:Hide() end
        return true
    end
    local context = Screen(false)
    local grid = state.grid
    if not grid then
        local frame = UI.CreateContainer("BootyActionBarsLayoutGrid", UIParent)
        grid = {frame = frame, vertical = {}, horizontal = {}}
        state.grid = grid
    end
    if not grid.ready then
        grid.frame:Hide(); grid.frame:SetAllPoints(UIParent); grid.frame:EnableMouse(false)
        grid.frame:SetFrameStrata("BACKGROUND"); grid.frame:SetFrameLevel(1)
        grid.ready = true
    end
    if grid.width ~= context.width or grid.height ~= context.height or grid.scale ~= context.scale then
        local width, height = context.width, context.height
        -- Fixed square guides for ordinary displays; cap each pooled axis at
        -- 256 textures even if a hooked API reports an unusually large span.
        local step = math.max(32, math.ceil(math.max(width, height) / 255))
        local startX, startY = math.mod(width / 2, step), math.mod(height / 2, step)
        local vertical, horizontal = math.floor((width - startX) / step) + 1, math.floor((height - startY) / step) + 1
        for index = 1, vertical do
            local line, x = GridLine(grid, grid.vertical, index, true), startX + (index - 1) * step
            line:ClearAllPoints(); line:SetPoint("TOPLEFT", grid.frame, "TOPLEFT", x, 0)
            line:SetPoint("BOTTOMLEFT", grid.frame, "BOTTOMLEFT", x, 0); line:Show()
        end
        for index = vertical + 1, table.getn(grid.vertical) do grid.vertical[index]:Hide() end
        for index = 1, horizontal do
            local line, y = GridLine(grid, grid.horizontal, index, false), startY + (index - 1) * step
            line:ClearAllPoints(); line:SetPoint("TOPLEFT", grid.frame, "TOPLEFT", 0, -y)
            line:SetPoint("TOPRIGHT", grid.frame, "TOPRIGHT", 0, -y); line:Show()
        end
        for index = horizontal + 1, table.getn(grid.horizontal) do grid.horizontal[index]:Hide() end
        grid.centres = grid.centres or {}
        local verticalCentre = GridLine(grid, grid.centres, 1, true)
        local horizontalCentre = GridLine(grid, grid.centres, 2, false)
        verticalCentre:SetWidth(3); horizontalCentre:SetHeight(3)
        verticalCentre:SetAlpha(0.7); horizontalCentre:SetAlpha(0.7)
        verticalCentre:ClearAllPoints(); verticalCentre:SetPoint("TOP", grid.frame, "TOP", 0, 0)
        verticalCentre:SetPoint("BOTTOM", grid.frame, "BOTTOM", 0, 0)
        horizontalCentre:ClearAllPoints(); horizontalCentre:SetPoint("LEFT", grid.frame, "LEFT", 0, 0)
        horizontalCentre:SetPoint("RIGHT", grid.frame, "RIGHT", 0, 0)
        verticalCentre:Show(); horizontalCentre:Show()
        grid.width, grid.height, grid.scale = width, height, context.scale
    end
    grid.frame:Show()
    return true
end
local function Sync()
    local firstFailure
    for _, id in ipairs(Config.LayoutIDs) do
        local live, view = LiveView(id), nil
        local independent = Bars.Services.BarMerging.Read(state.store and state.store.barMerges, id) == id
        if independent and live and not live:IsPreview() and live.frame:IsVisible() then view = live end
        if independent and not view and state.editing and state.showAnchors then
            local reason
            view, reason = Anchor(id)
            if not view and not firstFailure then firstFailure = reason end
        end
        local anchor = state.anchors[id]
        if anchor and anchor ~= view then
            local ok, reason = true, nil
            if state.drags[id] and state.drags[id].view == anchor then ok, reason = CancelDrag(id) end
            if not ok and not firstFailure then firstFailure = reason end
            ok, reason = Try(anchor.frame.Hide, anchor.frame)
            if not ok and not firstFailure then firstFailure = reason end
        end
        if view then
            local ok, failure = true, nil
            if view.SetEditing then ok, failure = Try(view.SetEditing, view, state.editing) end
            if ok then ok, failure = Editor.ApplyView(view) end
            if ok and view:IsGeometryAnchor() then ok, failure = Try(view.frame.Show, view.frame) end
            if ok and state.editing then ok, failure = Try(EnsureHandle, view) end
            if not ok and not firstFailure then firstFailure = failure end
        elseif state.handles[id] then
            local ok, failure = Detach(id)
            if not ok and not firstFailure then firstFailure = failure end
        end
        if live and live.SetEditing then
            local ok, reason = Try(live.SetEditing, live, state.editing)
            if not ok and not firstFailure then firstFailure = reason end
        end
    end
    local ok, failure = Try(DrawGrid)
    if not ok and not firstFailure then firstFailure = failure end
    return firstFailure == nil, firstFailure
end
function Editor.Sync()
    local ran, ok, failure = Run(Sync)
    if not ran then return false, ok end
    if ok and Bars.APIs.BarGroups then ok, failure = Bars.APIs.BarGroups.Refresh() end
    return ok, failure
end
function Editor.SetShowAnchors(value)
    if type(value) ~= "boolean" then return false, "Choose whether to show layout anchors." end
    local previous = state.showAnchors
    state.showAnchors = value
    if not state.editing then return true end
    local ok, failure = Editor.Sync()
    if not ok then
        state.showAnchors = previous
        local restored, reason = Editor.Sync()
        if not restored then failure = tostring(failure) .. " Restoration: " .. tostring(reason) end
    end
    return ok, failure
end
function Editor.SetShowGrid(value)
    if type(value) ~= "boolean" then return false, "Choose whether to show the layout grid." end
    local previous = state.showGrid
    state.showGrid = value
    local ran, ok, failure = Run(DrawGrid)
    if not ran then ok, failure = false, ok end
    if not ok then
        state.showGrid = previous
        local restored, reason = Try(DrawGrid)
        if not restored then failure = tostring(failure) .. " Restoration: " .. tostring(reason) end
    end
    return ok, failure
end
function Editor.Begin()
    if not state.active or not Bars.APIs.Engine.IsActive() then return false, "Enable and show the action bars before editing." end
    if state.editing then return true end
    state.editing = true
    for _, id in ipairs(Config.LayoutIDs) do
        local view = View(id)
        if view and view.frame:IsVisible() then
            local ok, failure = Try(view.CancelInput, view)
            if not ok then Editor.End(); return false, failure end
        end
    end
    if Bars.APIs.SpecialBars then
        local prepared, failure = Try(Bars.APIs.SpecialBars.SetEditing, true, false)
        if not prepared then Editor.End(); return false, failure end
    end
    local ok, failure = Editor.Sync()
    if not ok then Editor.End(); return false, failure end
    return true
end
function Editor.IsEditing() return state.editing end
ContextEvent = function()
    local name = type(arg1) == "string" and string.lower(arg1) or nil
    if name and name ~= "uiscale" and name ~= "useuiscale" and name ~= "gxresolution" then return end
    local ran, context = Run(Screen, true)
    if not ran then Report(context); CancelAll(); return end
    if SameContext(context, state.context) then return end
    Bars.APIs.Engine.MarkLayoutChanged()
    local ok, failure = CancelAll()
    state.context = context
    local synced, reason = Editor.Sync()
    local utilities = Bars.APIs.NativeUtilityBars
    if utilities then
        local updated, detail = Try(utilities.OnContextChanged)
        if not updated and synced then synced, reason = false, detail end
    end
    if not ok then Report(failure) elseif not synced then Report(reason) end
end
function Editor.OnActivity(active)
    state.active = active == true
    if not state.active then
        local ok, firstFailure = Editor.End()
        if state.subscribed then
            local removed, failure = Try(BootyLib.Unsubscribe, "CVAR_UPDATE", Editor)
            if removed then state.subscribed = false elseif not firstFailure then firstFailure = failure end
        end
        state.context = nil
        return firstFailure == nil, firstFailure
    end
    if not state.subscribed then
        local ok, result, reason = Run(BootyLib.Subscribe, "CVAR_UPDATE", Editor, ContextEvent)
        if not ok or result ~= true then return false, ok and (reason or "Action bar screen subscription declined.") or result end
        state.subscribed = true
    end
    local ran, context = Run(Screen, true)
    if not ran then return false, context end
    state.context = context
    return Editor.Sync()
end
function Editor.GetState() return Bars.Services.DiagnosticSnapshot.Copy(state) end

Bars.APIs = Bars.APIs or {}
Bars.APIs.Editor = {
    Configure = Editor.Configure,
    GetLayout = Editor.GetLayout,
    GetGlobalLayout = Editor.GetGlobalLayout,
    ApplyView = Editor.ApplyView,
    SetScale = Editor.SetScale,
    SetGrid = Editor.SetGrid,
    SetDisplay = Editor.SetDisplay,
    SetAppearance = Editor.SetAppearance,
    SetColor = Editor.SetColor,
    SetPosition = Editor.SetPosition,
    Reset = Editor.Reset,
    SetUseGlobalLayout = Editor.SetUseGlobalLayout,
    CopyGlobalSettings = Editor.CopyGlobalSettings,
    SetGlobalLayout = Editor.SetGlobalLayout,
    SetGlobalColor = Editor.SetGlobalColor,
    ApplyGameButtonDefaults = Editor.ApplyGameButtonDefaults,
    CancelPending = Editor.CancelPending,
    End = Editor.End,
    OnBarHidden = Editor.OnBarHidden,
    GetGroupAnchor = Editor.GetGroupAnchor,
    SetGroupExtent = Editor.SetGroupExtent,
    GetGroupHandle = Editor.GetGroupHandle,
    Sync = Editor.Sync,
    SetShowAnchors = Editor.SetShowAnchors,
    SetShowGrid = Editor.SetShowGrid,
    Begin = Editor.Begin,
    IsEditing = Editor.IsEditing,
    OnActivity = Editor.OnActivity,
}
