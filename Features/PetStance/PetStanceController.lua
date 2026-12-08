local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local Special = {}
Bars.Modules.SpecialBars = Special
local Appearance = Bars.APIs.ButtonAppearance
local function Countdown(method, first, second, third, fourth)
    local owner = Bars.APIs.CooldownText
    if owner then
        local ok, failure
        if method == "Attach" then
            ok, failure = owner.Attach(first, first.bar:GetAppearanceTarget(), first.index)
        elseif method == "ConfigureView" or method == "SetViewVisible" or method == "SuspendView" then
            ok, failure = owner[method](first:GetAppearanceTarget(), second, third, fourth)
        else ok, failure = owner[method](first, second, third, fourth) end
        if ok == false then error(failure or "Cooldown text update failed.") end
    end
    return true
end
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
local function BindingMode()
    local editor = Bars.APIs.BindingEditor
    return editor and editor.IsEditing and editor.IsEditing() or false
end
local function LayoutMode()
    local editor = Bars.APIs.Editor
    return editor and editor.IsEditing and editor.IsEditing() or false
end
local UpdateEmpty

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
    return owner.visible == true and view ~= nil and not view.editPreview
        and view.count > 0 and view.frame:IsVisible() and true or false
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
local function Press(button)
    Appearance.SetPressed(button,button.bindingSelected or button.keyHeld or button.mousePressed)
end
local function ClearTooltip(button)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end
local function Cancel(button, preserveHover)
    if button.mouseHeld then button.skipClick = true end
    button.keyHeld, button.mousePressed, button.mouseHeld = false, false, false
    button.pressFeedback:Hide()
    if not preserveHover then Appearance.Hover(button, false); ClearTooltip(button) end
    return true
end
UpdateEmpty = function(button)
    local view = button.bar
    local shown = not view.editPreview and button.index <= view.count
        and (view.showEmptyButtons or state.editing or view.editing or BindingMode() or button.hasAction)
    local wasHidden = button.emptyHidden
    button.emptyHidden = not shown
    if shown then button:Show()
    else
        if not wasHidden then Cancel(button) end
        button:Hide()
    end
end
local function VisibleSlot(button)
    local owner = owners[button.bar.kind]
    return state.active and state.configured[owner.kind] and owner.visible
        and not button.bar.editPreview and button.bar.count > 0
        and button.index <= button.bar.count and not button.emptyHidden and button.bar.frame:IsVisible()
end
local function InputAvailable(button) return VisibleSlot(button) and button.hasAction end
local function Use(button, mouseButton)
    if BindingMode() or LayoutMode() then return false end
    if not InputAvailable(button) then return false end
    this = button
    local ok, failure = button.bar.service.Use(button.index, mouseButton)
    if not ok then return false, failure end
    return Refresh(owners[button.bar.kind], "ReadState")
end
local function Click()
    if BindingMode() then
        Appearance.SetChecked(this,this.rendered.current)
        this.mousePressed, this.mouseHeld = false, false
        if not Bars.APIs.BindingEditor.CaptureMouseButton(arg1) then Bars.APIs.BindingEditor.SelectButton(this, this.bar.id, this.index) end
        return
    end
    if arg1 ~= "LeftButton" and arg1 ~= "RightButton" then return end
    if LayoutMode() then Appearance.SetChecked(this,this.rendered.current); Cancel(this); return end
    local button, mouseButton = this, arg1
    Appearance.SetChecked(button,button.rendered.current)
    button.mousePressed, button.mouseHeld = false, false; Press(button)
    local skipped = button.skipClick; button.skipClick = nil
    if skipped then return end
    local ok, failure = Run(Use, button, mouseButton)
    if not ok then Report(failure) end
end
local function MouseDown()
    if BindingMode() or LayoutMode() then return end
    if not VisibleSlot(this) then return end
    if arg1 == "LeftButton" or arg1 == "RightButton" then
        this.skipClick = nil; this.mouseHeld, this.mousePressed = true, true; Press(this)
    end
end
local function MouseUp() this.mouseHeld, this.mousePressed = false, false; Press(this) end
local function Tooltip(button)
    if BindingMode() or LayoutMode() then return true end
    if not InputAvailable(button) then return true end
    this = button
    return button.bar.service.Tooltip(button.index, button)
end
local function Enter()
    local button = this
    if not VisibleSlot(button) then return end
    Appearance.Hover(button, true)
    if BindingMode() or LayoutMode() then return end
    local ok, failure = Run(Tooltip, button)
    if not ok then Report(failure) end
end
local function Leave()
    Appearance.Hover(this, false); this.mousePressed = false; Press(this); ClearTooltip(this)
end
local function Drag(button, placing)
    if BindingMode() or LayoutMode() then return true end
    if not VisibleSlot(button) or not placing and not button.hasAction or button.bar.kind ~= "pet" then return true end
    if not placing and type(IsShiftKeyDown) == "function" then
        local shift = IsShiftKeyDown()
        if not shift or shift == 0 then return true end
    end
    button.skipClick = true; Cancel(button)
    this = button
    local service = button.bar.service
    local ok, failure
    if placing then ok, failure = service.Place(button.index) else ok, failure = service.Pickup(button.index) end
    if not ok then return false, failure end
    return Refresh(owners.pet, "Read")
end
local function Pickup() local ok, failure = Run(Drag, this, false); if not ok then Report(failure) end end
local function Place() local ok, failure = Run(Drag, this, true); if not ok then Report(failure) end end
local function Hotkey(button, key, second)
    local previousEvent, previousArg = event, arg1
    local text = key and (type(GetBindingText) == "function" and GetBindingText(key, "KEY_", 1) or key) or ""
    this, event, arg1 = button, previousEvent, previousArg
    if second then text = text .. " / " .. (type(GetBindingText) == "function" and GetBindingText(second, "KEY_", 1) or second) end
    this, event, arg1 = button, previousEvent, previousArg
    button.hotkey:SetText(text)
end
local function BindingLabel(button, force, saved)
    if saved and button.draftActive then button.bindingKey = button.draftPrimary end
    local editing = BindingMode()
    local first, second, known = button.bindingKey, nil, false
    if editing and Bars.APIs.BindingEditor.GetDraftKey then first, second, known = Bars.APIs.BindingEditor.GetDraftKey(button.bindingCommand, first) end
    local shown = editing or button.bar.showHotkeys
    if not shown and not button.bindingLabelAssign then
        if force or button.bindingLabelShown ~= false then button.hotkey:Hide(); button.bindingLabelShown = false end
        button.draftActive, button.draftPrimary = false, nil
        return true
    end
    if force or not button.bindingLabelReady or button.labelPrimary ~= first or button.labelSecondary ~= second then
        button.bindingLabelReady = false
        local ok, failure = Run(Hotkey, button, first, second)
        if not ok then return false, failure end
        button.labelPrimary, button.labelSecondary, button.bindingLabelReady = first, second, true
    end
    if force or button.bindingLabelShown ~= shown then
        if shown then button.hotkey:Show() else button.hotkey:Hide() end
        button.bindingLabelShown = shown
    end
    button.draftActive, button.draftPrimary = editing and known or false, editing and first or nil
    button.bindingLabelAssign = editing
    return true
end
local function Binding(button)
    local previousEvent, previousArg = event, arg1
    this = button
    local key = button.bar.service.GetBindingKeys(button.index)
    this, event, arg1 = button, previousEvent, previousArg
    if button.bindingKey ~= key or not button.bar.displayReady or BindingMode() then
        button.bindingKey = key
        return BindingLabel(button, not button.bar.displayReady)
    end
    return true
end
local function Render(button, data, force)
    local old = button.rendered
    if button.bindingSelected then Press(button) end
    if button.hasAction and not data.hasAction then Cancel(button) end
    local availabilityChanged = button.hasAction ~= data.hasAction
    button.hasAction = data.hasAction
    if force or availabilityChanged then UpdateEmpty(button) end
    if force or old.texture ~= data.texture then Appearance.SetIcon(button,data.texture); old.texture = data.texture end
    Appearance.ApplyColor(button, data)
    old.usable, old.noMana = data.usable, data.noMana
    if force or old.current ~= data.current then Appearance.SetChecked(button,data.current); old.current = data.current end
    if force or old.autocastAllowed ~= data.autocastAllowed then
        if data.autocastAllowed then button.autocastable:Show() else button.autocastable:Hide() end
        old.autocastAllowed = data.autocastAllowed
    end
    if force or old.autocastEnabled ~= data.autocastEnabled then
        if data.autocastEnabled and not button.autocastReady then
            if not button.autocast then button.autocast=UI.CreateModel(button:GetName().."AutoCast",button) end
            local model=button.autocast
            model:EnableMouse(false);model:SetModel("Interface\\Buttons\\UI-AutoCastButton.mdx")
            model:SetScale(1.2);model:SetAllPoints(button.icon)
            model:SetSequence(0);model:SetSequenceTime(0,0)
            model:SetFrameLevel(button:GetFrameLevel()+2);button.autocastReady=true
        end
        if button.autocast then
            if data.autocastEnabled then button.autocast:Show() else button.autocast:Hide() end
        end
        old.autocastEnabled = data.autocastEnabled
    end
    if force or old.start ~= data.cooldownStart or old.duration ~= data.cooldownDuration or old.enabled ~= data.cooldownEnabled then
        CooldownFrame_SetTimer(button.cooldown, data.cooldownStart, data.cooldownDuration, data.cooldownEnabled and 1 or 0)
        Countdown("Update", button, data.cooldownStart, data.cooldownDuration, data.cooldownEnabled)
        old.start, old.duration, old.enabled = data.cooldownStart, data.cooldownDuration, data.cooldownEnabled
    end
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button)
        and GameTooltip.IsShown and GameTooltip:IsShown() then
        if data.hasAction then return Tooltip(button) else GameTooltip:Hide() end
    end
    return true
end
local function ReadButton(button, category, force)
    local previousEvent, previousArg = event, arg1
    this = button
    local data, failure = button.bar.service[category](button.index, button.read)
    if not data then return false, failure end
    this, event, arg1 = button, previousEvent, previousArg
    return Render(button, data, force)
end
local function Hidden()
    local view = this.bar
    local owner = owners[view.kind]
    if owner.visible then owner.visible = false; state.visibleCount = state.visibleCount - 1 end
    local ok, failure = view:Suspend()
    local countdownHidden, countdownFailure = Run(Countdown, "SetViewVisible", view, false)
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
local function Shown()
    local view = this.bar
    local owner = owners[view.kind]
    if owner.syncing then return end
    if not state.active or not state.configured[owner.kind] then view:Hide(); return end
    local ok, failure = Run(Sync, owner)
    if not ok then StopKind(owner, true); Report(failure) end
end
local function Create(owner)
    if state.views[owner.id] then return state.views[owner.id] end
    local name = owner.kind == "pet" and "BootyActionBarsPetBar" or "BootyActionBarsStanceBar"
    local frame = UI.CreateContainer(name, UIParent)
    local view = {id = owner.id, kind = owner.kind, frame = frame, buttons = {}, count = 0,
        showTitle = true, showHotkeys = true, showCounts = true, showEmptyButtons = true,
        displayReady = true, service = owner.service}
    state.views[owner.id] = view; frame.bar = view
    view.appearanceTarget = Appearance.CreateTarget({id = view.id, frame = frame, buttons = view.buttons,
        getLayoutButtons = function() return view.layoutButtons or view.buttons end,
        isMergedChild = function() return view.mergeHost ~= nil and view.mergeHost ~= view end,
        getTitle = function() return view.title end,
        getVisibleCount = function() return view.count or table.getn(view.buttons) end})
    function view:GetAppearanceTarget() return self.appearanceTarget end
    frame:SetMovable(true)
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    if frame.SetUserPlaced then frame:SetUserPlaced(false) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:SetWidth(436); frame:SetHeight(40)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, owner.kind == "pet" and -260 or -320)
    frame:Hide()
    view.title = UI.CreateComponentLabel(frame, owner.kind == "pet" and "Pet actions" or "Stances and forms", "white")
    view.title:SetPoint("BOTTOM", frame, "TOP", 0, 8); view.title:SetWidth(436); view.title:SetHeight(20)
    for index = 1, 10 do
        local buttonName = name .. "Button" .. index
        local button = UI.CreateCheckButton(buttonName, frame)
        view.buttons[index] = button; button.bar, button.index = view, index
        button.bindingCommand = Bars.Services.BindingService and Bars.Services.BindingService.Command(view.id, index)
        button:SetID(index); button:SetWidth(40); button:SetHeight(40)
        button:SetPoint("LEFT", frame, "LEFT", (index - 1) * 44, 0)
        button.icon = UI.CreateTexture(button, buttonName .. "Icon", "ARTWORK")
        button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 4, -4)
        button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -4, 4)
        Appearance.InitializeButton(button, view:GetAppearanceTarget())
        button.pressFeedback = UI.CreateNativeActionButtonFeedback(button, "pressed")
        button.autocastable = UI.CreateNativeActionButtonFeedback(button, "autocast", button.icon)
        button.cooldown = UI.CreateModel(buttonName .. "Cooldown", button, "CooldownFrameTemplate")
        button.cooldown:SetAllPoints(button.icon); button.cooldown:Hide()
        Countdown("Attach", button)
        button.hotkey = UI.CreateLabel(button.cooldownTextHolder, nil, "OVERLAY", "NumberFontNormalSmallGray")
        button.hotkey:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
        button.hotkey:SetWidth(32); button.hotkey:SetJustifyH("RIGHT")
        button.read, button.rendered = {}, {}; button.keyHeld, button.mouseHeld, button.mousePressed = false, false, false
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp", "Button4Up", "Button5Up")
        button:SetScript("OnClick", Click); button:SetScript("OnMouseDown", MouseDown); button:SetScript("OnMouseUp", MouseUp)
        button:SetScript("OnEnter", Enter); button:SetScript("OnLeave", Leave)
        if owner.kind == "pet" then
            button:RegisterForDrag("LeftButton")
            button:SetScript("OnDragStart", Pickup); button:SetScript("OnReceiveDrag", Place)
        end
    end
    frame:SetScript("OnHide", Hidden); frame:SetScript("OnShow", Shown)
    function view:Suspend()
        local firstFailure
        for _, button in ipairs(self.buttons) do
            local ok, failure = Run(Cancel, button)
            if not ok and not firstFailure then firstFailure = failure end
            ok, failure = Run(button.cooldown.Hide, button.cooldown)
            if not ok and not firstFailure then firstFailure = failure end
        end
        local ended, failure = Run(Countdown, "SuspendView", self)
        if not ended and not firstFailure then firstFailure = failure end
        return firstFailure == nil, firstFailure
    end
    function view:CancelInput(onlyHeld, preserveHover)
        local firstFailure
        for _, button in ipairs(self.buttons) do
            if not onlyHeld or button.keyHeld or button.mouseHeld then
                local ok, failure = Run(Cancel, button, preserveHover)
                if not ok and not firstFailure then firstFailure = failure end
            end
        end
        return firstFailure == nil, firstFailure
    end
    function view:Hide()
        local ok, failure = self:Suspend()
        local hidden, reason = Run(self.frame.Hide, self.frame)
        local countdownHidden, countdownFailure = Run(Countdown, "SetViewVisible", self, false)
        return ok and hidden and countdownHidden, failure or reason or countdownFailure
    end
    function view:Show()
        if Bars.APIs.Editor then
            local ok, failure = Bars.APIs.Editor.ApplyView(self:GetLayoutSurface(), true)
            if not ok then return false, failure end
        end
        self.frame:Show(); Countdown("SetViewVisible", self, true); return true
    end
    function view:SetGrid(value)
        self.frame:SetWidth(value.barWidth); self.frame:SetHeight(value.barHeight)
        local size, inset = value.buttonSize or 40, value.iconInset or 4
        local step, columns = size + value.spacing, value.columns
        self.frame:SetAlpha((value.opacityPct or 100) / 100)
        for index = 1, 10 do
            local row = math.floor((index - 1) / columns)
            local column = index - 1 - row * columns
            local button = self.buttons[index]
            button:SetWidth(size); button:SetHeight(size)
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", self.frame, "TOPLEFT", column * step, -row * step)
            button.icon:ClearAllPoints()
            button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
            button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
            button.hotkey:SetWidth(size)
        end
        self.title:SetWidth(value.barWidth); return true
    end
    function view:SetDisplay(value, repair)
        self.appearanceTarget:Apply(value, repair)
        Countdown("ConfigureView", self, value)
        local rebuild = repair == true or not self.displayReady
        local titleChanged, keysChanged = rebuild or self.showTitle ~= value.showTitle, rebuild or self.showHotkeys ~= value.showHotkeys
        self.displayReady = false
        self.showTitle, self.showHotkeys, self.showCounts = value.showTitle, value.showHotkeys, value.showCounts
        local empties = value.showEmptyButtons ~= false
        local emptyChanged = rebuild or self.showEmptyButtons ~= empties
        self.showEmptyButtons = empties
        if titleChanged then if self.showTitle then self.title:Show() else self.title:Hide() end end
        if keysChanged then
            for _, button in ipairs(self.buttons) do
                local ok, failure = BindingLabel(button, true)
                if not ok then return false, failure end
            end
        end
        if emptyChanged then for _, button in ipairs(self.buttons) do UpdateEmpty(button) end end
        self.displayReady = true; return true
    end
    function view:SetEditing(value)
        self.editing = value == true
        for _, button in ipairs(self.buttons) do UpdateEmpty(button) end
        return true
    end
    function view:SetBindingSelected(index, selected)
        local button = self.buttons[index]
        button.bindingSelected = selected == true
        Press(button)
        return true
    end
    function view:RefreshBindingDraft(saved)
        local firstFailure
        for _, button in ipairs(self.buttons) do
            local ok, reason = Run(BindingLabel, button, false, saved)
            if not ok and not firstFailure then firstFailure = reason end
        end
        return firstFailure == nil, firstFailure
    end
    view.layoutSurface = Bars.APIs.BarSurface.Create({id = view.id, frame = frame,
        isDisplayReady = function() return view.displayReady ~= false end,
        isPreview = function() return view.editPreview == true end,
        setGrid = function(value) return view:SetGrid(value) end,
        setDisplay = function(value, repair) return view:SetDisplay(value, repair) end,
        cancelInput = function(skip, preserveHover) return view:CancelInput(skip, preserveHover) end,
        setEditing = function(value) return view:SetEditing(value) end,
        getDecoration = function() return view.appearanceTarget:GetGroup() end,
        setDecoration = function(value) return view.appearanceTarget:SetGroup(value) end,
        getLevel = function()
            local level = frame:GetFrameLevel()
            for _, button in ipairs(view.layoutButtons or view.buttons) do
                level = math.max(level, button:GetFrameLevel(), button.cooldown and button.cooldown:GetFrameLevel() or 0, button.cooldownTextHolder and button.cooldownTextHolder:GetFrameLevel() or 0)
            end
            return level
        end,
    })
    function view:GetLayoutSurface() return self.layoutSurface end
    for index, button in ipairs(view.buttons) do
        local targetButton, targetIndex = button, index
        local target = Bars.APIs.BindingTarget.Create({barId = view.id, index = index, frame = button,
            setSelected = function(selected)
                targetButton.bindingSelected = selected == true
                local ok, failure = view:SetBindingSelected(targetIndex, selected)
                return ok, failure
            end})
        function button:GetBindingTarget() return target end
    end
    function view:GetBindingTarget(index) local button = self.buttons[index]; return button and button:GetBindingTarget() end
    function view:FindBindingTarget()
        for index = 1, table.getn(self.buttons) do local target = self:GetBindingTarget(index); if target:IsUnderMouse() then return target end end
    end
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
        if hidden then view.editPreview = false end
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
    if not owner.visible or not view or not view.frame:IsVisible() then return true end
    for index = 1, view.count do
        local ok, failure
        if category == "Binding" then ok, failure = Run(Binding, view.buttons[index])
        else ok, failure = Run(ReadButton, view.buttons[index], category, force) end
        if not ok then return false, failure end
    end
    return true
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
        if not view.editPreview then
            -- Changing availability cancels a move before showing the same
            -- retained frame as an inert layout surface.
            local stopped, failure = StopKind(owner, false)
            if not stopped then return false, failure end
            view.count = 0
            for _, button in ipairs(view.buttons) do button:Hide() end
            view.editPreview = true
            local shown, reason = Run(view.Show, view)
            if not shown then return false, reason end
        end
        if editor and type(editor.Sync) == "function" then
            local synced, failure = Run(editor.Sync)
            if not synced then return false, failure end
        end
        return true
    end
    if view.editPreview and editor then
        local cancelled, failure = Run(editor.OnBarHidden, view.id)
        if not cancelled then return false, failure end
    end
    view.editPreview = false
    local force = not owner.visible or view.count ~= count
    if view.count ~= count then
        local ok, failure = view:Suspend()
        if not ok then return false, failure end
    end
    view.count = count
    for index = 1, 10 do
        UpdateEmpty(view.buttons[index])
    end
    if not owner.visible then owner.visible = true; state.visibleCount = state.visibleCount + 1 end
    -- Initial reads precede display. The controlled flag lets the same pooled
    -- path repair a view after a dismissal without starting a polling worker.
    local ok, failure
    for index = 1, count do
        ok, failure = Run(ReadButton, view.buttons[index], "Read", force)
        if ok and force then ok, failure = Run(Binding, view.buttons[index]) end
        if not ok then return false, failure end
    end
    ok, failure = Run(view.Show, view)
    if not ok then return false, failure end
    if not view.frame:IsVisible() then return StopKind(owner, false) end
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
            if view and view.editPreview then ok, failure = StopKind(owner, false)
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
            if view and view.editPreview then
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
    if BindingMode() or LayoutMode() then return false end
    local owner = owners[kind]
    if not owner or type(index) ~= "number" or index < 1 or index > 10 or index ~= math.floor(index) then return false end
    local view = state.views[owner.id]
    local button = view and view.buttons[index]
    if not button or not InputAvailable(button) then return false end
    if keyState == "down" then
        button.keyHeld = true
        local ok, failure = Run(Press, button)
        if not ok then button.keyHeld = false; Report(failure) end
        return ok, failure
    end
    if keyState ~= "up" or not button.keyHeld then return false end
    button.keyHeld = false
    local ok, failure = Run(Press, button)
    -- Nil selects keyboard pet attack semantics rather than the mouse toggle.
    if ok then ok, failure = Run(Use, button, nil) end
    if not ok then Report(failure) end
    return ok, failure
end
function Special.GetView(id) return state.views[id] end
function Special.RefreshButtonVisibility()
    local firstFailure
    for _, view in pairs(state.views) do
        for _, button in ipairs(view.buttons) do
            local ok, failure = Run(UpdateEmpty, button)
            if not ok and not firstFailure then firstFailure = failure end
        end
    end
    return firstFailure == nil, firstFailure
end
function Special.GetState() return state end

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
