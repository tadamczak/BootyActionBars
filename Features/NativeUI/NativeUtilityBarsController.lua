local Bars = BootyActionBars
local Utility = {}
Bars.Modules.NativeUtilityBars = Utility
local UI, Layout = Bars.UI.ComponentsAPI, Bars.Services.UtilityLayout
local state = {active = false, nativeHidden = false, editing = false, showAnchors = false, groups = {}}
local parentLease, failureObserver, notifyingFailure
local ApplyGroup, EditGroup, ReleaseGroups, Notify, Commit, ExperienceChanged
local DragStartScript, DragStopScript, DragHiddenScript

local function Enabled(value) return value ~= nil and value ~= false and value ~= 0 end
local function Global(name) return type(getglobal) == "function" and getglobal(name) or _G[name] end
local function Failure(message) if not state.failure then state.failure = tostring(message) end end
local function Call(callback, owner, first, second, third, fourth, fifth)
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ok, failure = pcall(callback, owner, first, second, third, fourth, fifth)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ok then Failure(failure) end
    return ok, failure
end
local function Field(frame, name) return frame[name] end
local function Assign(frame, name, value) frame[name] = value end
local function OwnsLevel(record)
    local current=record.frame:GetFrameLevel()
    if current==record.assignedLevel then return true end
    local parentLevel=record.target:GetFrameLevel()
    -- A native hierarchy shift moves both parent and child. Preserve the
    -- leased relative level; a child-only change still belongs to another owner.
    if record.assignedParentLevel and record.frame:GetParent()==record.target
        and current-record.assignedLevel==parentLevel-record.assignedParentLevel then
        record.assignedLevel,record.assignedParentLevel=current,parentLevel
        return true
    end
    return false
end
local function RestoreSlot(record, name, original, guard, script)
    local getter = script and record.getScript or Field
    local inspected, current = Call(getter, record.frame, name)
    if not inspected then return false end
    if current == original then return true end
    if current ~= guard then Failure("Native " .. record.name .. " " .. name .. " has another owner."); return false end
    local restored
    if script then restored = Call(record.setScript, record.frame, name, original)
    else restored = Call(Assign, record.frame, name, original) end
    local read, actual = Call(getter, record.frame, name)
    if read and actual ~= original then Failure("Native " .. record.name .. " " .. name .. " restoration was declined.") end
    return restored and read and actual == original
end
local function Points(frame)
    local points = {}
    for index = 1, frame:GetNumPoints() do
        local point, owner, relative, x, y = frame:GetPoint(index)
        points[index] = {point, owner, relative, x, y}
    end
    return points
end
local function Remember(record, point, owner, relative, x, y)
    local index = record.pointCount + 1
    for old = 1, record.pointCount do if record.points[old][1] == point then index = old; break end end
    local value = record.points[index]
    if not value then value = {}; record.points[index] = value end
    value[1], value[2], value[3], value[4], value[5] = point, owner, relative, x, y
    record.pointCount = math.max(record.pointCount, index)
end
local function Capture(frame, name, target, anchored)
    for _, method in ipairs({"GetParent", "SetParent", "GetNumPoints", "GetPoint", "SetPoint", "ClearAllPoints",
        "GetWidth", "GetHeight", "GetScale", "SetScale", "SetWidth", "SetHeight", "GetFrameLevel", "SetFrameLevel"}) do
        if type(frame[method]) ~= "function" then error("Native " .. name .. " lacks " .. method .. ".") end
    end
    local record = {frame = frame, name = name, parent = frame:GetParent(), target = target,
        points = Points(frame), level=frame:GetFrameLevel(), width = frame:GetWidth(), height = frame:GetHeight(), scale = frame:GetScale(),
        setParent = frame.SetParent, setPoint = frame.SetPoint, clear = frame.ClearAllPoints,
        setWidth = frame.SetWidth, setHeight = frame.SetHeight, setScale = frame.SetScale, anchored = anchored}
    record.pointCount = table.getn(record.points)
    record.pointGuard = function(owner, point, relative, relativePoint, x, y)
        if not record.enabled or owner ~= record.frame then return record.setPoint(owner, point, relative, relativePoint, x, y) end
        Remember(record, point, relative, relativePoint, x, y)
    end
    record.clearGuard = function(owner)
        if not record.enabled or owner ~= record.frame then return record.clear(owner) end
        record.pointCount = 0
    end
    if name == "KeyRingButton" then
        for _, method in ipairs({"Show", "Hide", "IsShown", "GetScript", "SetScript"}) do
            if type(frame[method]) ~= "function" then error("Native keyring lacks " .. method .. ".") end
        end
        record.show, record.hide, record.isShown = frame.Show, frame.Hide, frame.IsShown
        record.getScript, record.setScript, record.onHide = frame.GetScript, frame.SetScript, frame:GetScript("OnHide")
        record.latestShown = Enabled(frame:IsShown())
        record.showGuard = function(owner)
            if owner ~= record.frame then return record.show(owner) end
            if record.visibilityEnabled then record.latestShown = true end
            return record.show(owner)
        end
        record.hideGuard = function(owner)
            if owner ~= record.frame or not record.visibilityEnabled then return record.hide(owner) end
            record.latestShown = false
        end
        record.onHideGuard = function()
            if not record.visibilityEnabled then if record.onHide then return record.onHide() end; return end
            if record.revealing then return end
            record.latestShown, record.revealing = false, true
            local previousThis, previousEvent, previousArg = this, event, arg1
            local ok, failure = pcall(record.show, record.frame)
            if ok then
                local read, shown = pcall(record.isShown, record.frame)
                if not read then ok, failure = false, shown
                elseif not Enabled(shown) then ok, failure = false, "Native keyring rejected its visibility lease." end
            end
            record.revealing = nil
            if not ok then
                local initial = tostring(failure)
                Utility.Release(); state.failure = initial
                Notify(initial)
            end
            this, event, arg1 = previousThis, previousEvent, previousArg
            if not ok then error(state.failure or failure, 0) end
        end
    end
    return record
end
local function Restore(record)
    record.enabled = false
    local frame = record.frame
    local restored = true
    local anchorsOwned = not record.anchored or ((frame.SetPoint == record.pointGuard or frame.SetPoint == record.setPoint)
        and (frame.ClearAllPoints == record.clearGuard or frame.ClearAllPoints == record.clear))
    if not anchorsOwned then record.foreignAnchors = true end
    if record.visibilityTouched then
        record.visibilityEnabled = false
        if not RestoreSlot(record, "Show", record.show, record.showGuard) then restored = false end
        if not RestoreSlot(record, "Hide", record.hide, record.hideGuard) then restored = false end
        if not RestoreSlot(record, "OnHide", record.onHide, record.onHideGuard, true) then restored = false end
    end
    if record.anchored then
        if not RestoreSlot(record, "SetPoint", record.setPoint, record.pointGuard) then restored = false end
        if not RestoreSlot(record, "ClearAllPoints", record.clear, record.clearGuard) then restored = false end
    end
    local parent = frame:GetParent()
    if parent ~= record.target and parent ~= record.parent then
        Failure("Native " .. record.name .. " has another parent owner.")
        return false
    end
    -- Check before SetParent: the native client can change the child's level
    -- as a consequence of restoring its original parent.
    local ownedLevel=record.assignedLevel and (OwnsLevel(record) or frame:GetFrameLevel()==record.level)
    if not Call(record.setParent, frame, record.parent) then restored = false end
    -- Parent, anchors and our assigned frame level are leased. Native size/scale updates
    -- continue to own their fields; a foreign anchor must keep its geometry.
    if record.anchored and not record.foreignAnchors then
        if not Call(record.clear, frame) then restored = false end
        for index = 1, record.pointCount do
            local point = record.points[index]
            if not Call(record.setPoint, frame, point[1], point[2], point[3], point[4], point[5]) then restored = false end
        end
    end
    if record.assignedLevel then
        if ownedLevel then
            if not Call(frame.SetFrameLevel,frame,record.level) then restored=false end
        else Failure("Native "..record.name.." has another frame-level owner.");restored=false end
        if restored then record.assignedLevel,record.assignedParentLevel=nil,nil end
    end
    if record.visibilityTouched then
        if not Call(record.latestShown and record.show or record.hide, frame) then restored = false end
        record.visibilityTouched = not restored
    end
    record.touched = not restored
    return restored
end
local function ReleaseGroup(group)
    -- Construction failed before any native lease was acquired. The screen
    -- retains and hides its partial resources for a bounded retry.
    if not group.screen then return end
    group.screen:DetachObservers()
    if group.drag then Call(group.screen.StopMoving, group.screen); group.drag = nil end
    Call(group.screen.HideHandle, group.screen)
    group.screen:HideArtwork()
    if group.records then
        for _, record in ipairs(group.records) do
            if record.touched then
                local ok, failure = pcall(Restore, record)
                if not ok then Failure(failure) end
            end
        end
    end
    group.leased = false
    Call(group.screen:GetFrame().Hide, group.screen:GetFrame())
end
ReleaseGroups = function()
    for _, id in ipairs(Layout.Keys) do
        local group = state.groups[id]
        if group then
            local ok, failure = pcall(ReleaseGroup, group)
            if not ok then Failure(failure) end
        end
    end
end
Notify = function(failure)
    if not failureObserver or notifyingFailure then return end
    notifyingFailure = true
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ran, ok, reason = pcall(failureObserver, failure)
    this, event, arg1 = previousThis, previousEvent, previousArg
    notifyingFailure = nil
    if not ran then reason = ok end
    if not ran or ok == false then state.failure = tostring(failure) .. " Failure observer: " .. tostring(reason) end
end
local function Parent(wanted)
    if not wanted then
        local record = parentLease
        if not record or not record.touched then return true end
        record.enabled = false
        local frame = record.frame
        local restored = true
        if not RestoreSlot(record, "Show", record.show, record.guard) then restored = false end
        if not RestoreSlot(record, "Hide", record.hide, record.hideGuard) then restored = false end
        if not RestoreSlot(record, "OnShow", record.originalOnShow, record.onShow, true) then restored = false end
        if not Call(record.shown and record.show or record.hide, frame) then restored = false end
        local read, visible = Call(record.isShown, frame)
        if not read then restored = false
        elseif Enabled(visible) ~= record.shown then Failure("Native menu visibility restoration was declined."); restored = false end
        record.touched = not restored
        return restored, state.failure
    end
    if parentLease and parentLease.touched and not parentLease.enabled then
        local restored, failure = Parent(false)
        if not restored then return false, failure end
    end
    if parentLease and parentLease.enabled then
        if parentLease.frame.Show ~= parentLease.guard or parentLease.frame.Hide ~= parentLease.hideGuard or
            parentLease.getScript(parentLease.frame, "OnShow") ~= parentLease.onShow then
            return false, "Native menu visibility has another owner."
        end
        return not Enabled(parentLease.isShown(parentLease.frame)), "The native menu visibility lease was declined."
    end
    local frame = Global("MainMenuBar")
    if not frame then return false, "Native MainMenuBar is unavailable." end
    for _, method in ipairs({"Show", "Hide", "IsShown", "GetScript", "SetScript"}) do
        if type(frame[method]) ~= "function" then return false, "Native MainMenuBar lacks " .. method .. "." end
    end
    local record = {frame = frame, name = "MainMenuBar", show = frame.Show, hide = frame.Hide, isShown = frame.IsShown,
        getScript = frame.GetScript, setScript = frame.SetScript, originalOnShow = frame:GetScript("OnShow"), shown = Enabled(frame:IsShown())}
    record.guard = function(owner)
        if owner ~= record.frame or not record.enabled then return record.show(owner) end
        record.shown = true
    end
    record.hideGuard = function(owner)
        if owner == record.frame and record.enabled then record.shown = false end
        return record.hide(owner)
    end
    record.onShow = function()
        if not record.enabled then if record.originalOnShow then return record.originalOnShow() end; return end
        if record.hiding then return end
        record.shown = true
        record.hiding = true
        local previousThis, previousEvent, previousArg = this, event, arg1
        local ok, failure = pcall(record.hide, record.frame)
        if ok then
            local read, shown = pcall(record.isShown, record.frame)
            if not read then ok, failure = false, shown
            elseif Enabled(shown) then ok, failure = false, "The native menu rejected its visibility lease." end
        end
        record.hiding = nil
        if not ok then
            local initial = tostring(failure)
            Utility.Release(); state.failure = initial
            Notify(initial)
        end
        this, event, arg1 = previousThis, previousEvent, previousArg
        if not ok then error(state.failure or failure, 0) end
    end
    parentLease, record.enabled, record.touched = record, true, true
    frame.Show, frame.Hide = record.guard, record.hideGuard; record.setScript(frame, "OnShow", record.onShow)
    record.hide(frame)
    if frame.Show ~= record.guard or frame.Hide ~= record.hideGuard or record.getScript(frame, "OnShow") ~= record.onShow or Enabled(record.isShown(frame)) then
        return false, "The native menu rejected its visibility lease."
    end
    return true
end
local function Ensure(id)
    local group = state.groups[id]
    if group and group.screen then return group end
    group = group or {id = id}; state.groups[id] = group
    group.screen = Bars.APIs.NativeUtilityScreen.Create({id = id, failure = Failure,
        nativeLevel = function()
            local level = 0
            for _, record in ipairs(group.records or {}) do level = math.max(level, record.frame:GetFrameLevel()) end
            return level
        end,
        dragStart = function() return DragStartScript(id) end,
        dragStop = function() return DragStopScript(id) end,
        dragHidden = function() return DragHiddenScript(id) end,
        experienceChanged = function() return ExperienceChanged(id) end})
    return group
end
local function ExperienceState()
    local xp, reputation = Global("MainMenuExpBar"), Global("ReputationWatchBar")
    if xp and type(xp.IsShown) ~= "function" or reputation and type(reputation.IsShown) ~= "function" then
        error("Native experience-bar visibility is unavailable.")
    end
    return xp and Enabled(xp:IsShown()) or false, reputation and Enabled(reputation:IsShown()) or false
end
local function Geometry(group, preferences)
    if group.id == "experience" then group.experienceXP, group.experienceReputation = ExperienceState() end
    group.width, group.height = group.screen:SetGeometry(preferences, group.experienceXP, group.experienceReputation)
    group.preferences = preferences
end
local function Lease(group)
    if group.leased then
        for _, record in ipairs(group.records) do
            if record.assignedLevel and not OwnsLevel(record) then error("Native "..record.name.." has another frame-level owner.") end
            if record.frame:GetParent() ~= record.target or record.anchored and
                (record.frame.SetPoint ~= record.pointGuard or record.frame.ClearAllPoints ~= record.clearGuard) then
                error("Native " .. record.name .. " has another layout owner.")
            end
            if record.visibilityTouched and (record.frame.Show ~= record.showGuard or record.frame.Hide ~= record.hideGuard or
                record.getScript(record.frame, "OnHide") ~= record.onHideGuard) then
                error("Native " .. record.name .. " has another visibility owner.")
            end
        end
        return
    end
    if group.records then
        for _, record in ipairs(group.records) do
            if record.touched then
                ReleaseGroup(group)
                break
            end
        end
        for _, record in ipairs(group.records) do
            if record.touched then error("Native utility restoration is still incomplete.") end
        end
    end
    local definition, records = Layout.Definition(group.id), {}
    -- Validate every target before moving the first native control.
    for _, name in ipairs(definition.names) do
        local frame = Global(name)
        if not frame then
            group.available, group.failure = false, "Native " .. name .. " is unavailable."
            error(group.failure)
        end
        records[table.getn(records) + 1] = Capture(frame, name, group.screen:GetFrame(), name ~= "ExhaustionTick")
    end
    group.records = records
    for _, record in ipairs(records) do
        if record.name == "ExhaustionTick" then record.target = records[1].frame end
        record.touched = true
        record.setParent(record.frame, record.target)
        if record.anchored then
            record.enabled = true
            record.frame.SetPoint, record.frame.ClearAllPoints = record.pointGuard, record.clearGuard
        end
        if record.name == "KeyRingButton" then
            record.visibilityTouched, record.visibilityEnabled = true, true
            record.frame.Show, record.frame.Hide = record.showGuard, record.hideGuard
            record.setScript(record.frame, "OnHide", record.onHideGuard)
            record.show(record.frame)
            if not Enabled(record.isShown(record.frame)) then error("Native keyring rejected its visibility lease.") end
        end
    end
    group.leased, group.available, group.failure = true, true, nil
end
local function Position(group)
    local definition, preferences = Layout.Definition(group.id), group.preferences
    for index, record in ipairs(group.records) do
        local level=group.screen:GetFrame():GetFrameLevel()+1
        record.assignedLevel,record.assignedParentLevel=level,record.target:GetFrameLevel()
        if record.frame:GetFrameLevel()~=level then
            if record.frame:SetFrameLevel(level)==false then error("Native utility frame level was declined.") end
        end
        if record.anchored then
            local x, y = 0, 0
            if group.id == "experience" then y = index == 2 and group.experienceXP and -definition.rowHeight or 0
            elseif group.id == "latency" then x, y = definition.offsetX, definition.offsetY
            else
                local row = math.floor((index - 1) / preferences.columns)
                local column = index - 1 - row * preferences.columns
                x, y = column * ((definition.visualWidth or definition.width) + preferences.spacing) + (definition.offsetX or 0), -row * ((definition.visualHeight or definition.height) + preferences.spacing) + (definition.offsetY or 0)
            end
            record.clear(record.frame); record.setPoint(record.frame, "TOPLEFT", group.screen:GetFrame(), "TOPLEFT", x, y)
        end
    end
end
local function CancelDrag(group)
    if not group.drag then return end
    group.drag = nil; group.screen:StopMoving()
    local preferences, failure = Layout.Read(state.store and state.store.utilityLayouts, group.id)
    if not preferences then error(failure) end
    Geometry(group, preferences)
end
local function DragStart(id)
    local group = state.groups[id]
    if not group or not state.editing or group.drag then return end
    local screenWidth, screenHeight = UI.GetFrameSpan(UIParent)
    group.drag = {store = state.store, saved = state.store.utilityLayouts,
        original = state.store.utilityLayouts and state.store.utilityLayouts[group.id],
        snapshot = state.store.utilityLayouts and assert(Layout.Copy(state.store.utilityLayouts)),
        width = screenWidth, height = screenHeight, scale = UIParent:GetEffectiveScale()}
    group.screen:StartMoving()
end
local function DragStop(id)
    local group = state.groups[id]
    if not group or not group.drag then return end
    group.screen:StopMoving()
    local drag = group.drag
    local width, height = UI.GetFrameSpan(UIParent)
    if not state.editing or drag.store ~= state.store or drag.saved ~= state.store.utilityLayouts or
        drag.original ~= (state.store.utilityLayouts and state.store.utilityLayouts[group.id]) or
        not Layout.Equal(drag.saved, drag.snapshot) or
        width ~= drag.width or height ~= drag.height or UIParent:GetEffectiveScale() ~= drag.scale then CancelDrag(group); return end
    local x, y = group.screen:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    local positionX, positionY = Bars.Services.BarLayout.Capture(x, y, group.screen:GetEffectiveScale(), drag.scale, parentX, parentY)
    if not positionX then CancelDrag(group); error(positionY) end
    group.drag = nil
    local preferences, failure = Layout.Patch(state.store.utilityLayouts, group.id, "x", positionX)
    if not preferences then error(failure) end
    preferences.y = positionY
    local drawing = assert(Layout.Resolve(preferences, group.width, group.height, width, height))
    preferences.x, preferences.y = drawing.x, drawing.y
    local ok, reason = Commit(group.id, preferences)
    if not ok then error(reason, 0) end
end
local function DragHidden(id)
    local group = state.groups[id]
    if group then CancelDrag(group) end
end
local function RefreshExperience(group)
    local xp, reputation = ExperienceState()
    if xp == group.experienceXP and reputation == group.experienceReputation then return end
    CancelDrag(group)
    ApplyGroup("experience")
    if Bars.APIs.BarGroups then
        local ok, failure = Bars.APIs.BarGroups.Refresh()
        if ok == false then error(failure) end
    end
end
ExperienceChanged = function(id)
    local group = state.groups[id]
    if not group or not state.active or not group.leased or group.experienceUpdating then return end
    local oldThis, oldEvent, oldArg = this, event, arg1
    group.experienceUpdating = true
    local ok, failure = pcall(RefreshExperience, group)
    group.experienceUpdating = nil
    this, event, arg1 = oldThis, oldEvent, oldArg
    if not ok then
        local initial = tostring(failure)
        local ran, restored, detail = pcall(Utility.Release)
        state.failure = initial .. ((not ran or restored == false) and " Restoration: " .. tostring(not ran and restored or detail) or "")
        Notify(state.failure)
        this, event, arg1 = oldThis, oldEvent, oldArg
        error(state.failure, 0)
    end
end
local function ObserveExperience(group)
    if group.id == "experience" then return group.screen:ObserveExperience(group.records[1].frame, group.records[2].frame) end
end
EditGroup = function(group)
    local primary = Bars.Services.BarMerging.Read(state.store.barMerges, group.id)
    local wanted = primary == group.id and state.editing and (state.active and Bars.Services.BarMerging.Shown(state.store, group.id) or state.showAnchors)
    if not wanted then CancelDrag(group) end
    return group.screen:SetEditing(wanted, state.showAnchors or not group.leased, group.leased)
end
ApplyGroup = function(id, preferences)
    local failure
    if not preferences then preferences, failure = Layout.Read(state.store and state.store.utilityLayouts, id) end
    if not preferences then error(failure) end
    local effective; effective, failure = Layout.ReadEffective(state.store, id, preferences)
    if not effective then error(failure) end
    preferences = effective
    local primary = Bars.Services.BarMerging.Read(state.store.barMerges, id)
    local wanted = state.active and (primary == id and preferences.shown or primary ~= id and Bars.Services.BarMerging.Shown(state.store, id))
    local group = state.groups[id]
    if not wanted and not (state.editing and state.showAnchors) and not group then return end
    group = group or Ensure(id)
    if not wanted and group.leased then ReleaseGroup(group) end
    Geometry(group, preferences)
    if wanted then Lease(group); Position(group); group.screen:GetFrame():Show(); ObserveExperience(group) end
    group.screen:Paint(wanted)
    EditGroup(group)
end
function Utility.Configure(store)
    if type(store) ~= "table" then return false, "Utility-bar settings are unavailable." end
    local valid, failure = Layout.Validate(store.utilityLayouts)
    if not valid then return false, failure end
    if state.store ~= store then
        for _, group in pairs(state.groups) do CancelDrag(group) end
    end
    state.store = store
    return true
end
function Utility.Sync(active, nativeHidden)
    if type(active) ~= "boolean" or type(nativeHidden) ~= "boolean" then return false, "Expected explicit utility and native visibility." end
    if not state.store then return false, "Utility-bar settings are unavailable." end
    state.failure = nil
    state.active, state.nativeHidden = active, nativeHidden
    if not active then
        state.editing, state.showAnchors = false, false
        ReleaseGroups()
    end
    for _, id in ipairs(Layout.Keys) do
        local ok, failure = pcall(ApplyGroup, id)
        if not ok then Failure(failure) end
    end
    local ran, ok, failure = pcall(Parent, nativeHidden)
    if not ran then failure, ok = ok, false end
    if ok == false then Failure(failure) end
    if state.failure then
        local initial = state.failure
        local restored, failure = Utility.Release()
        state.failure = restored and initial or initial .. " Restoration: " .. tostring(failure)
        return false, state.failure
    end
    return true
end
function Utility.CancelPending()
    for _, group in pairs(state.groups) do CancelDrag(group) end
    return true
end
function Utility.SetEditing(editing, showAnchors)
    state.failure = nil
    state.editing, state.showAnchors = editing == true, showAnchors == true
    for _, id in ipairs(Layout.Keys) do
        local ok, failure = pcall(ApplyGroup, id)
        if not ok then Failure(failure) end
    end
    return state.failure == nil, state.failure
end
function Utility.GetLayout(id) return Layout.Read(state.store and state.store.utilityLayouts, id) end
function Utility.GetView(id) return Bars.Services.DiagnosticSnapshot.Copy(state.groups[id]) end
function Utility.GetLayoutSurface(id) local group = state.groups[id]; return group and group.screen:GetLayoutSurface() end
Commit = function(id, preferences)
    local owner, saved = state.store, state.store.utilityLayouts
    local snapshot = saved and assert(Layout.Copy(saved))
    local group = state.groups[id]
    if group then CancelDrag(group) end
    state.failure = nil
    local unchanged = state.store == owner and owner.utilityLayouts == saved and Layout.Equal(saved, snapshot)
    local ok, reason = true, nil
    if unchanged then ok, reason = pcall(ApplyGroup, id, preferences) end
    unchanged = unchanged and state.store == owner and owner.utilityLayouts == saved and Layout.Equal(saved, snapshot)
    if not ok or state.failure or not unchanged then
        local initial = state.failure or (not unchanged and "Utility-bar settings ownership changed while applying the layout.") or tostring(reason)
        group = state.groups[id]
        state.failure = nil
        if group then
            local released, failure = pcall(ReleaseGroup, group)
            if not released then Failure(failure) end
        end
        local repaired, failure = pcall(ApplyGroup, id)
        if not repaired then Failure(failure) end
        state.failure = state.failure and initial .. " Restoration: " .. state.failure or initial
        return false, state.failure
    end
    if not saved then saved = {}; owner.utilityLayouts = saved end
    saved[id] = preferences
    return true
end
function Utility.SetPreference(id, key, value)
    if not state.store then return false, "Utility-bar settings are unavailable." end
    local preferences, failure = Layout.Patch(state.store.utilityLayouts, id, key, value)
    if not preferences then return false, failure end
    return Commit(id, preferences)
end
function Utility.Reset(id)
    if not Layout.ValidID(id) or not state.store then return false, "Choose a listed utility bar." end
    local preferences = assert(Layout.Read(nil, id))
    preferences.shown = assert(Utility.GetLayout(id)).shown
    return Commit(id, preferences)
end
function Utility.OnContextChanged()
    state.failure = nil
    for _, id in ipairs(Layout.Keys) do
        local group = state.groups[id]
        if group then
            local cancelled, failure = pcall(CancelDrag, group)
            if not cancelled then Failure(failure) end
            local refreshed, reason = pcall(ApplyGroup, id)
            if not refreshed then Failure(reason) end
        end
    end
    return state.failure == nil, state.failure
end
function Utility.Release()
    state.failure = nil
    state.active, state.nativeHidden, state.editing, state.showAnchors = false, false, false, false
    ReleaseGroups()
    local ran, ok, failure = pcall(Parent, false)
    if not ran then failure, ok = ok, false end
    if ok == false then Failure(failure) end
    return state.failure == nil, state.failure
end
function Utility.SetFailureObserver(callback)
    if callback ~= nil and type(callback) ~= "function" then return false, "Expected a utility failure observer or nil." end
    failureObserver = callback; return true
end
function Utility.SetDecorationGroup(group, descriptor) return group.screen:SetDecorationGroup(descriptor) end
function Utility.GetState() return Bars.Services.DiagnosticSnapshot.Copy(state) end
local function Boundary(callback)
    return function(first, second, third)
        local previousThis, previousEvent, previousArg = this, event, arg1
        local ran, ok, failure = pcall(callback, first, second, third)
        this, event, arg1 = previousThis, previousEvent, previousArg
        if not ran then Failure(ok); return false, state.failure end
        return ok, failure
    end
end
Utility.Configure = Boundary(Utility.Configure)
Utility.Sync = Boundary(Utility.Sync)
Utility.SetEditing = Boundary(Utility.SetEditing)
Utility.CancelPending = Boundary(Utility.CancelPending)
Utility.SetPreference = Boundary(Utility.SetPreference)
Utility.Reset = Boundary(Utility.Reset)
Utility.Release = Boundary(Utility.Release)
Utility.OnContextChanged = Boundary(Utility.OnContextChanged)
local function InputBoundary(callback)
    return function(id)
        local previousThis, previousEvent, previousArg = this, event, arg1
        local group = state.groups[id]
        local ok, failure = pcall(callback, id)
        if not ok and group and group.drag then
            local restored, reason = pcall(CancelDrag, group)
            if not restored then failure = tostring(failure) .. " Restoration: " .. tostring(reason) end
        end
        this, event, arg1 = previousThis, previousEvent, previousArg
        if not ok then state.failure = tostring(failure); error(failure, 0) end
    end
end
DragStartScript, DragStopScript, DragHiddenScript = InputBoundary(DragStart), InputBoundary(DragStop), InputBoundary(DragHidden)

Bars.APIs = Bars.APIs or {}
Bars.APIs.NativeUtilityBars = {
    Configure = Utility.Configure,
    Sync = Utility.Sync,
    CancelPending = Utility.CancelPending,
    SetEditing = Utility.SetEditing,
    GetLayout = Utility.GetLayout,
    GetLayoutSurface = Utility.GetLayoutSurface,
    SetPreference = Utility.SetPreference,
    Reset = Utility.Reset,
    OnContextChanged = Utility.OnContextChanged,
    Release = Utility.Release,
    SetFailureObserver = Utility.SetFailureObserver,
}
