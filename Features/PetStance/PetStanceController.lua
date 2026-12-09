local Bars = BootyActionBars
local Special = {}
Bars.Modules.SpecialBars = Special
local state = {active = false, editing = false, configured = {}, views = {}, visibleCount = 0}
local owners = {pet = {id = 7, kind = "pet", subscriptions = {}}, stance = {id = 8, kind = "stance", subscriptions = {}}}
local kinds = {"pet", "stance"}
local availability = {
    pet = {"PLAYER_ENTERING_WORLD", "UNIT_PET", "PET_BAR_UPDATE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
        "PLAYER_FARSIGHT_FOCUS_CHANGED"},
    stance = {"PLAYER_ENTERING_WORLD", "UPDATE_SHAPESHIFT_FORMS"},
}
local transient = {
    pet = {"PET_BAR_UPDATE_COOLDOWN", "UNIT_FLAGS", "UNIT_AURA", "UPDATE_BINDINGS"},
    stance = {"SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "PLAYER_AURAS_CHANGED", "UPDATE_INVENTORY_ALERTS", "UPDATE_BINDINGS"},
}
local Sync, Refresh, StopKind, Remove
local visibilityObserver, visibilityDepth = nil, 0
local observedPet, observedStance = false, false
local function Run(callback, first, second, third, fourth)
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ran, result, failure = pcall(callback, first, second, third, fourth)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ran then return false, tostring(result) end
    if result == false then return false, failure or "A special action bar operation was declined." end
    return true, result, failure
end
local function Report(message)
    message = tostring(message)
    if state.failure ~= message then BootyLib.Print("BootyActionBars: " .. message) end
    state.failure = message
end
local function LiveVisibility(owner)
    local view = state.views[owner.id]
    return owner.visible == true and view ~= nil and not view:IsPreview()
        and view:GetCount() > 0 and view:IsVisible() and true or false
end
local function ReadLiveVisibility()
    return LiveVisibility(owners.pet), LiveVisibility(owners.stance)
end
function Special.GetLiveVisibility()
    -- Frame methods can be wrapped by other addons; the snapshot must not
    -- leak their legacy globals or turn a failed read into hidden intent.
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ok, pet, stance = pcall(ReadLiveVisibility)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ok then error(pet, 0) end
    return pet, stance
end
function Special.SetVisibilityObserver(callback)
    if callback ~= nil and type(callback) ~= "function" then return false, "Expected a visibility observer or nil." end
    local pet, stance = Special.GetLiveVisibility()
    visibilityObserver = callback
    observedPet, observedStance = pet, stance
    return true
end
local function NotifyVisibility()
    if visibilityDepth > 0 then return true end
    local pet, stance = Special.GetLiveVisibility()
    if pet == observedPet and stance == observedStance then return true end
    -- Record the transition before invoking the observer so cleanup cannot
    -- retry the same failing notification recursively.
    observedPet, observedStance = pet, stance
    if not visibilityObserver then return true end
    local ok, failure = Run(visibilityObserver, pet, stance)
    if not ok then return false, failure end
    return true
end
local function Settled(callback, first, second)
    visibilityDepth = visibilityDepth + 1
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ran, ok, failure = pcall(callback, first, second)
    this, event, arg1 = previousThis, previousEvent, previousArg
    visibilityDepth = visibilityDepth - 1
    if not ran then ok, failure = false, tostring(ok) end
    local notified, reason = Run(NotifyVisibility)
    if not notified then
        if ok then ok, failure = false, reason
        else failure = tostring(failure) .. " Visibility: " .. tostring(reason) end
    end
    return ok, failure
end
local function Hidden(owner)
    local view = state.views[owner.id]
    if owner.visible then owner.visible = false; state.visibleCount = state.visibleCount - 1 end
    local ok, failure = view:Suspend()
    local countdownHidden, countdownFailure = Run(view.SetCountdownVisible, view, false)
    if not countdownHidden and ok then ok, failure = false, countdownFailure end
    local removed, reason = Remove(owner, transient[owner.kind])
    if not removed and ok then ok, failure = false, reason end
    if Bars.APIs.Editor then
        local ended, reason = Run(Bars.APIs.Editor.OnBarHidden, view.id)
        if not ended and ok then ok, failure = false, reason end
    end
    local notified, reason = Run(NotifyVisibility)
    if not notified and ok then ok, failure = false, reason end
    if not ok then Report(failure) end
end
local function Shown(owner)
    local view = state.views[owner.id]
    if owner.syncing then return end
    if not state.active or not state.configured[owner.kind] then view:Hide(); return end
    local ok, failure = Run(Sync, owner)
    if not ok then StopKind(owner, true); Report(failure) end
end
local function Create(owner)
    if state.views[owner.id] then return state.views[owner.id] end
    local view = Bars.APIs.PetStanceScreen.Create({id = owner.id, kind = owner.kind, service = owner.service,
        report = Report, isEditing = function() return state.editing end,
        isAvailable = function() return state.active and state.configured[owner.kind] and owner.visible end,
        refresh = function(category) return Refresh(owner, category) end,
        hidden = function() return Hidden(owner) end, shown = function() return Shown(owner) end})
    state.views[owner.id] = view
    return view
end
Remove = function(owner, list)
    local firstFailure
    for _, name in ipairs(list) do
        if owner.subscriptions[name] then
            local ok, failure = Run(BootyLib.Unsubscribe, name, owner)
            if ok then owner.subscriptions[name] = nil elseif not firstFailure then firstFailure = failure end
        end
    end
    return firstFailure == nil, firstFailure
end
local function EventPet() Special.HandleEvent(event, arg1, "pet") end
local function EventStance() Special.HandleEvent(event, arg1, "stance") end
local function Subscribe(owner, list)
    for _, name in ipairs(list) do
        if not owner.subscriptions[name] then
            local ok, failure = Run(BootyLib.Subscribe, name, owner, owner.kind == "pet" and EventPet or EventStance)
            if not ok then return false, failure end
            owner.subscriptions[name] = true
        end
    end
    return true
end
local function StopBody(owner, all)
    local ok, firstFailure = Remove(owner, transient[owner.kind])
    if all then
        local removed, failure = Remove(owner, availability[owner.kind])
        if not removed and not firstFailure then firstFailure = failure end
    end
    if owner.visible then owner.visible = false; state.visibleCount = state.visibleCount - 1 end
    local view = state.views[owner.id]
    if view then
        local hidden, failure = Run(view.Hide, view)
        if hidden then view:SetPreview(false) end
        if not hidden and not firstFailure then firstFailure = failure end
        if Bars.APIs.Editor then
            local ended, reason = Run(Bars.APIs.Editor.OnBarHidden, owner.id)
            if not ended and not firstFailure then firstFailure = reason end
        end
    end
    return firstFailure == nil, firstFailure
end
StopKind = function(owner, all) return Settled(StopBody, owner, all) end
Refresh = function(owner, category, force)
    local view = state.views[owner.id]
    if not owner.visible or not view or not view:IsVisible() then return true end
    return view:Refresh(category, force)
end
local function SyncBody(owner)
    if not state.active or not state.configured[owner.kind] then return StopKind(owner, true) end
    -- A hidden parent already delivered OnHide. Keep the child's shown intent
    -- so its native OnShow can repair the pool when the parent returns.
    if type(UIParent.IsVisible) == "function" and not UIParent:IsVisible() then return true end
    if not owner.service then owner.service = Bars.Services.SpecialActionService.Create(owner.kind) end
    local count, reason = owner.service.GetCount()
    if count == nil then return false, reason end
    if count == 0 and (not state.editing or state.editPreviewAllowed == false) then return StopKind(owner, false) end
    if owner.creationFailure then return false, owner.creationFailure end
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ran, view = pcall(Create, owner)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ran then owner.creationFailure = tostring(view); return false, owner.creationFailure end
    local editor = Bars.APIs.Editor
    if editor then
        local layout, failure = editor.GetLayout(view.id)
        if not layout then return false, failure end
        local prepared, reason = view:SetDisplay(layout)
        if not prepared then return false, reason end
    end
    if count == 0 then
        if not view:IsPreview() then
            -- Changing availability cancels a move before showing the same
            -- retained frame as an inert layout surface.
            local stopped, failure = StopKind(owner, false)
            if not stopped then return false, failure end
            view:SetCount(0)
            view:HideButtons()
            view:SetPreview(true)
            local shown, reason = Run(view.Show, view)
            if not shown then return false, reason end
        end
        if editor and type(editor.Sync) == "function" then
            local synced, failure = Run(editor.Sync)
            if not synced then return false, failure end
        end
        return true
    end
    if view:IsPreview() and editor then
        local cancelled, failure = Run(editor.OnBarHidden, view.id)
        if not cancelled then return false, failure end
    end
    view:SetPreview(false)
    local force = not owner.visible or view:GetCount() ~= count
    if view:GetCount() ~= count then
        local ok, failure = view:Suspend()
        if not ok then return false, failure end
    end
    view:SetCount(count)
    view:RefreshButtonVisibility()
    if not owner.visible then owner.visible = true; state.visibleCount = state.visibleCount + 1 end
    -- Initial reads precede display. The controlled flag lets the same pooled
    -- path repair a view after a dismissal without starting a polling worker.
    local ok, failure
    ok, failure = view:Refresh("Read", force, true)
    if not ok then return false, failure end
    ok, failure = Run(view.Show, view)
    if not ok then return false, failure end
    if not view:IsVisible() then return StopKind(owner, false) end
    ok, failure = Subscribe(owner, transient[owner.kind])
    if not ok then return false, failure end
    if state.editing and editor and type(editor.Sync) == "function" then
        ok, failure = Run(editor.Sync)
        if not ok then return false, failure end
    end
    return true
end
Sync = function(owner)
    if owner.syncing then return true end
    owner.syncing = true
    local ok, failure = Settled(SyncBody, owner)
    owner.syncing = nil
    return ok, failure
end
function Special.Configure(config)
    if config ~= nil and type(config) ~= "table" then return false, "Invalid pet and stance bar configuration." end
    for kind, enabled in pairs(config or {}) do
        if not owners[kind] or enabled ~= true then return false, "Special bars support enabled pet and stance entries only." end
    end
    for _, kind in ipairs(kinds) do state.configured[kind] = config and config[kind] == true or nil end
    if state.active then return Special.Enable() end
    return true
end
local function Enable(config)
    if config ~= nil then
        local active = state.active; state.active = false
        local ok, failure = Special.Configure(config)
        state.active = active
        if not ok then return false, failure end
    end
    state.active = true
    for _, kind in ipairs(kinds) do
        local owner = owners[kind]
        local ok, failure = true, nil
        if state.configured[kind] then ok, failure = Subscribe(owner, availability[kind]) end
        if ok then ok, failure = Run(Sync, owner) end
        if not ok then Special.Disable(); return false, failure end
    end
    state.failure = nil; return true
end
function Special.Enable(config)
    local ok, failure = Settled(Enable, config)
    if not ok then
        local stopped, reason = Special.Disable()
        if not stopped then failure = tostring(failure) .. " Cleanup: " .. tostring(reason) end
    end
    return ok, failure
end
local function Disable()
    state.active, state.editing = false, false
    local firstFailure
    for _, kind in ipairs(kinds) do
        local ok, failure = StopKind(owners[kind], true)
        if not ok and not firstFailure then firstFailure = failure end
    end
    return firstFailure == nil, firstFailure
end
function Special.Disable() return Settled(Disable) end
function Special.SetEditing(value, preview)
    if type(value) ~= "boolean" then return false, "Expected edit mode on or off." end
    if value and not state.active then return false, "Enable the action bars before editing." end
    if preview ~= nil and type(preview) ~= "boolean" then return false, "Expected unavailable preview on or off." end
    local automatic = preview ~= false
    if state.editing == value and state.editPreviewAllowed == automatic then return true end
    state.editing = value
    state.editPreviewAllowed = automatic
    local firstFailure
    for _, kind in ipairs(kinds) do
        local owner, ok, failure = owners[kind], true, nil
        if preview == false then
            local view = state.views[owner.id]
            if view and view:IsPreview() then ok, failure = StopKind(owner, false)
            elseif view then
                ok, failure = Run(view.CancelInput, view)
                if ok then ok, failure = Run(view.SetEditing, view, value) end
            end
        else ok, failure = Run(Sync, owner) end
        if not ok and not firstFailure then firstFailure = failure end
    end
    if firstFailure then
        state.editing = false
        for _, kind in ipairs(kinds) do
            local view = state.views[owners[kind].id]
            if view and view:IsPreview() then
                local ok, failure = StopKind(owners[kind], false)
                if not ok then firstFailure = firstFailure .. " Cleanup: " .. tostring(failure) end
            end
        end
    end
    return firstFailure == nil, firstFailure
end
function Special.HandleEvent(name, unit, kind)
    local owner = owners[kind]
    if not owner or not state.active or not state.configured[kind] then return true end
    if name == "UNIT_PET" and unit ~= "player" then return true end
    if (name == "UNIT_FLAGS" or name == "UNIT_AURA") and unit ~= "pet" then return true end
    local ok, failure
    if name == "PLAYER_ENTERING_WORLD" or name == "UNIT_PET" or name == "PET_BAR_UPDATE"
        or name == "PLAYER_CONTROL_LOST" or name == "PLAYER_CONTROL_GAINED" or name == "PLAYER_FARSIGHT_FOCUS_CHANGED"
        or name == "UPDATE_SHAPESHIFT_FORMS" then
        -- Availability can replace actions without changing the slot count.
        -- A key released after that change must not use the replacement.
        local view = state.views[owner.id]
        if view then ok, failure = view:CancelInput(true) else ok = true end
        if ok then ok, failure = Run(Sync, owner) end
    elseif name == "UPDATE_BINDINGS" then ok, failure = Refresh(owner, "Binding")
    elseif name == "PET_BAR_UPDATE_COOLDOWN" or name == "SPELL_UPDATE_COOLDOWN" then ok, failure = Refresh(owner, "ReadCooldown")
    else
        ok, failure = Refresh(owner, "ReadState")
        if ok then ok, failure = Refresh(owner, "ReadCooldown") end
    end
    if not ok then StopKind(owner, true); Report(failure) end
    return ok, failure
end
function Special.UseButton(kind, index, keyState)
    local owner = owners[kind]
    local view = owner and state.views[owner.id]
    if not view then return false end
    return view:UseButton(index, keyState)
end
function Special.GetView(id) return Bars.Services.DiagnosticSnapshot.Copy(state.views[id]) end
function Special.RefreshButtonVisibility()
    local firstFailure
    for _, view in pairs(state.views) do
        local ok, failure = Run(view.RefreshButtonVisibility, view)
        if not ok and not firstFailure then firstFailure = failure end
    end
    return firstFailure == nil, firstFailure
end
function Special.GetState() return Bars.Services.DiagnosticSnapshot.Copy(state) end

function Special.GetLayoutSurface(id, mergedOwner)

    local view = state.views[id]
    return view and view.GetLayoutSurface and view:GetLayoutSurface()
end
function Special.GetBindingTarget(id, index)
    local view = state.views[id]; return view and view.GetBindingTarget and view:GetBindingTarget(index)
end
function Special.FindBindingTarget()
    for id = 7, 8 do local view = state.views[id]; local target = view and view.FindBindingTarget and view:FindBindingTarget(); if target then return target end end
end
local function VisitPresentation(operation, first)
    local failure
    for _, view in pairs(state.views) do
        local callback = view[operation]
        if callback then
            local ok, reason = Run(callback, view, first)
            if not ok then failure = failure or reason end
        end
    end
    return failure == nil, failure
end

function Special.SetViewsEditing(value) return VisitPresentation("SetEditing", value) end
function Special.CancelViewInputs() return VisitPresentation("CancelInput") end
function Special.RefreshViewBindings(saved) return VisitPresentation("RefreshBindingDraft", saved) end

Bars.APIs = Bars.APIs or {}
Bars.APIs.SpecialBars = {
    GetLiveVisibility = Special.GetLiveVisibility,
    SetVisibilityObserver = Special.SetVisibilityObserver,
    Configure = Special.Configure,
    Enable = Special.Enable,
    Disable = Special.Disable,
    SetEditing = Special.SetEditing,
    HandleEvent = Special.HandleEvent,
    UseButton = Special.UseButton,
    RefreshButtonVisibility = Special.RefreshButtonVisibility,
    GetLayoutSurface = Special.GetLayoutSurface,
    GetBindingTarget = Special.GetBindingTarget,
    FindBindingTarget = Special.FindBindingTarget,
    SetViewsEditing = Special.SetViewsEditing,
    CancelViewInputs = Special.CancelViewInputs,
    RefreshViewBindings = Special.RefreshViewBindings,
}
