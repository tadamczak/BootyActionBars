local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local Screen = {}
Bars.Modules.PetStanceScreen = Screen
local pooled = {}
-- PetActionButtonTemplate uses a 30px button with Model scale 1.2. Keep
-- that 25px logical viewport: changing it also changes the particle projection.
local nativeAutocastViewport = 30 / 1.2
local function Run(callback, first, second, third, fourth)
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ran, result, failure = pcall(callback, first, second, third, fourth)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ran then return false, tostring(result) end
    if result == false then return false, failure or "A special action bar operation was declined." end
    return true, result, failure
end

function Screen.Create(options)
    local Appearance = Bars.APIs.ButtonAppearance
    if pooled[options.id] then return pooled[options.id] end
    local owner = {id = options.id, kind = options.kind, service = options.service}
    local Report = options.report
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
local function BindingMode()
    local editor = Bars.APIs.BindingEditor
    return editor and editor.IsEditing and editor.IsEditing() or false
end
local function LayoutMode()
    local editor = Bars.APIs.Editor
    return editor and editor.IsEditing and editor.IsEditing() or false
end
local UpdateEmpty

local function Press(button)
    Appearance.SetPressed(button,button.bindingSelected or button.keyHeld or button.mousePressed,button.bindingSelected == true)
end
local function ClearTooltip(button)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end
local function Cancel(button, preserveHover)
    if button.mouseHeld then button.skipClick = true end
    button.keyHeld, button.mousePressed, button.mouseHeld = false, false, false
    Appearance.CancelPressed(button)
    if not preserveHover then Appearance.Hover(button, false); ClearTooltip(button) end
    return true
end
UpdateEmpty = function(button)
    local view = button.bar
    local shown = not view.editPreview and button.index <= view.count
        and (view.showEmptyButtons or options.isEditing() or view.editing or BindingMode() or button.hasAction)
    local wasHidden = button.emptyHidden
    button.emptyHidden = not shown
    if shown then button:Show()
    else
        if not wasHidden then Cancel(button) end
        button:Hide()
    end
end
local function VisibleSlot(button)
    return options.isAvailable()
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
    return options.refresh("ReadState")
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
    return options.refresh("Read")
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
    old.color = Appearance.ApplyColor(button, data)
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
            model:SetScale(button.bar.autocastScale);model:SetAllPoints(button.icon)
            model:SetSequence(0);model:SetSequenceTime(0,0)
            model:SetFrameLevel(button:GetFrameLevel()+1);button.autocastReady=true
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

    local function Hidden() return options.hidden() end
    local function Shown() return options.shown() end
    local name = owner.kind == "pet" and "BootyActionBarsPetBar" or "BootyActionBarsStanceBar"
    local frame = UI.CreateContainer(name, UIParent)
    local view = {id = owner.id, kind = owner.kind, frame = frame, buttons = {}, count = 0,
        showTitle = true, showHotkeys = true, showCounts = true, showEmptyButtons = true,
        displayReady = true, service = owner.service, autocastScale = 32 / nativeAutocastViewport}
    frame.bar = view
    view.appearanceTarget = Appearance.CreateTarget({id = view.id, frame = frame,
        getLayoutCount = function() return table.getn(view.layoutButtons or view.buttons) end,
        getLayoutFrame = function(index) return (view.layoutButtons or view.buttons)[index] end,
        isMergedChild = function() return view.mergeHost ~= nil and view.mergeHost ~= view end,
        getTitle = function() return view.title end,
        getVisibleCount = function() return view.count or table.getn(view.buttons) end,
        isButtonVisible = function(index) local button = view.buttons[index]; return button ~= nil and button.emptyHidden ~= true end})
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
        local resources = Appearance.InitializeButton(button, view:GetAppearanceTarget(), button.icon)
        button.cooldownTextHolder, button.checkedTexture, button.hoverFeedback = resources.cooldownTextHolder, resources.checkedTexture, resources.hoverFeedback
        button.pressFeedback = UI.CreateNativeActionButtonFeedback(button, "pressed")
        button.autocastable = UI.CreateNativeActionButtonFeedback(button, "autocast", button.icon)
        button.cooldown = UI.CreateModel(buttonName .. "Cooldown", button, "CooldownFrameTemplate")
        button.cooldown:SetAllPoints(button.icon); button.cooldown:Hide()
        Countdown("Attach", button)
        button.hotkey = UI.CreateLabel(button.cooldownTextHolder, nil, "OVERLAY", "NumberFontNormalSmallGray")
        button.hotkey:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
        button.hotkey:SetWidth(32); button.hotkey:SetJustifyH("RIGHT")
        Appearance.ConfigureButton(button, {cooldown = button.cooldown, hotkey = button.hotkey, pressFeedback = button.pressFeedback})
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
        local autocastScale = (size - 2 * inset) / nativeAutocastViewport
        local autocastResized = self.autocastScale ~= autocastScale
        self.autocastScale = autocastScale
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
            if autocastResized and button.autocastReady then button.autocast:SetScale(autocastScale) end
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

    local api = {id = view.id, kind = view.kind}
    function api:SetCountdownVisible(value) return Countdown("SetViewVisible", view, value) end
    function api:IsVisible() return view.frame:IsVisible() end
    function api:IsPreview() return view.editPreview == true end
    function api:SetPreview(value) view.editPreview = value == true end
    function api:GetCount() return view.count end
    function api:SetCount(value) view.count = value end
    function api:HideButtons() for _, button in ipairs(view.buttons) do button:Hide() end end
    function api:RefreshButtonVisibility() for _, button in ipairs(view.buttons) do UpdateEmpty(button) end; return true end
    function api:Refresh(category, force, initial)
        for index = 1, view.count do
            local ok, failure
            if category == "Binding" then ok, failure = Run(Binding, view.buttons[index])
            else ok, failure = Run(ReadButton, view.buttons[index], category, force) end
            if ok and initial and force then ok, failure = Run(Binding, view.buttons[index]) end
            if not ok then return false, failure end
        end
        return true
    end
    function api:UseButton(index, keyState)
    if BindingMode() or LayoutMode() then return false end
    if type(index) ~= "number" or index < 1 or index > 10 or index ~= math.floor(index) then return false end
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
    function api:Show(first, second) return view:Show(first, second) end
    function api:Hide(first, second) return view:Hide(first, second) end
    function api:Suspend(first, second) return view:Suspend(first, second) end
    function api:CancelInput(first, second) return view:CancelInput(first, second) end
    function api:SetDisplay(first, second) return view:SetDisplay(first, second) end
    function api:SetEditing(first, second) return view:SetEditing(first, second) end
    function api:SetBindingSelected(first, second) return view:SetBindingSelected(first, second) end
    function api:RefreshBindingDraft(first, second) return view:RefreshBindingDraft(first, second) end
    function api:GetLayoutSurface(first, second) return view:GetLayoutSurface(first, second) end
    function api:GetBindingTarget(first, second) return view:GetBindingTarget(first, second) end
    function api:FindBindingTarget(first, second) return view:FindBindingTarget(first, second) end

    pooled[options.id] = api
    return api
end
Bars.APIs.PetStanceScreen = {Create = Screen.Create}
