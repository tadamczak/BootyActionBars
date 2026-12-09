local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local ActionBar = {}
Bars.Modules.ActionBar = ActionBar
local pooled, screenViews = {}, {}
local dragPreview
local function DragPosition()
    local x,y=GetCursorPosition();local scale=UIParent:GetEffectiveScale()
    dragPreview:ClearAllPoints();dragPreview:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/scale+16,y/scale-16)
end
local function DragTick()
    local caller,callerEvent,callerArg=this,event,arg1
    local ok,reason=pcall(DragPosition)
    this,event,arg1=caller,callerEvent,callerArg
    if not ok then
        local cancel=dragPreview.cancel
        ActionBar.SetDragPreview(nil)
        local restored,result,failure=pcall(cancel)
        this,event,arg1=caller,callerEvent,callerArg
        BootyLib.Print("BootyActionBars: "..tostring(reason)..((not restored or result==false) and " Cleanup: "..tostring(not restored and result or failure) or ""))
    end
end
function ActionBar.SetDragPreview(texture,cancel)
    if texture then
        if not dragPreview then
            dragPreview=UI.CreateContainer("BootyActionBarsItemDrag",UIParent)
        end
        if not dragPreview.icon then dragPreview.icon=UI.CreateTexture(dragPreview,nil,"ARTWORK") end
        if not dragPreview.ready then
            dragPreview:EnableMouse(false);dragPreview:SetFrameStrata("TOOLTIP")
            dragPreview:SetWidth(32);dragPreview:SetHeight(32);dragPreview:SetAlpha(0.75)
            dragPreview.icon:SetAllPoints(dragPreview)
            dragPreview:SetScript("OnHide",function() dragPreview:SetScript("OnUpdate",nil) end)
            dragPreview.ready=true
        end
        dragPreview.cancel=cancel
        UI.SetTextureSource(dragPreview.icon, texture);DragPosition();dragPreview:SetScript("OnUpdate",DragTick);dragPreview:Show()
    elseif dragPreview then dragPreview.cancel=nil;dragPreview:SetScript("OnUpdate",nil);dragPreview:Hide() end
    return true
end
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
local function BindingMode()
    local editor = Bars.APIs.BindingEditor
    return editor and editor.IsEditing and editor.IsEditing() or false
end
local function LayoutMode()
    local editor = Bars.APIs.Editor
    return editor and editor.IsEditing and editor.IsEditing() or false
end
local UpdateEmpty
local function CaptureFrame(frame, snapshot)
    snapshot.parent, snapshot.scale, snapshot.alpha = frame:GetParent(), frame:GetScale(), frame:GetAlpha()
    snapshot.points = snapshot.points or {}
    local count = frame:GetNumPoints()
    for index = 1, count do
        local point = snapshot.points[index] or {}; snapshot.points[index] = point
        point[1], point[2], point[3], point[4], point[5] = frame:GetPoint(index)
    end
    for index = count + 1, table.getn(snapshot.points) do snapshot.points[index] = nil end
end
local function ParentFrame(frame, parent)
    if frame:SetParent(parent) == false or frame:GetParent() ~= parent then error("The client declined the merged action bar parent.") end
end
local function ScaleFrame(frame, scale)
    local result = frame:SetScale(scale)
    local actual = frame:GetScale()
    if result == false or type(actual) ~= "number" or actual ~= actual or math.abs(actual - scale) > 0.0001 then error("The client declined the merged action bar scale.") end
end
local function ClearFrame(frame)
    if frame:ClearAllPoints() == false then error("The client declined merged action bar anchors.") end
end
local function AlphaFrame(frame, alpha)
    local result = frame:SetAlpha(alpha)
    local actual = frame:GetAlpha()
    if result == false or type(actual) ~= "number" or actual ~= actual or math.abs(actual - alpha) > 0.0001 then error("The client declined the merged action bar opacity.") end
end
local function PointFrame(frame, point)
    if frame:SetPoint(point[1], point[2], point[3], point[4], point[5]) == false then error("The client declined a restored action bar anchor.") end
end
local function RestoreFrame(frame, snapshot)
    local firstFailure
    local ok, reason = pcall(ParentFrame, frame, snapshot.parent)
    if not ok then firstFailure = tostring(reason) end
    ok, reason = pcall(ScaleFrame, frame, snapshot.scale)
    if not ok and not firstFailure then firstFailure = tostring(reason) end
    ok, reason = pcall(AlphaFrame, frame, snapshot.alpha)
    if not ok and not firstFailure then firstFailure = tostring(reason) end
    ok, reason = pcall(ClearFrame, frame)
    if not ok and not firstFailure then firstFailure = tostring(reason) end
    for _, point in ipairs(snapshot.points) do
        ok, reason = pcall(PointFrame, frame, point)
        if not ok and not firstFailure then firstFailure = tostring(reason) end
    end
    return firstFailure == nil, firstFailure
end
local function MergeTitle(view, shown)
    local result
    if shown then result = view.title:Show() else result = view.title:Hide() end
    local actual = view.title:IsShown()
    actual = actual ~= nil and actual ~= false and actual ~= 0
    if result == false or actual ~= shown then error("The client declined the merged action bar title visibility.") end
end
local function ComposeFrame(view, host)
    if host ~= view then
        if not view.mergeOriginal then view.mergeOriginal = {}; CaptureFrame(view.frame, view.mergeOriginal) end
        ParentFrame(view.frame, host.frame); ScaleFrame(view.frame, 1); AlphaFrame(view.frame, 1); ClearFrame(view.frame)
        if view.frame:SetAllPoints(host.frame) == false then error("The client declined the merged action bar bounds.") end
        MergeTitle(view, false)
    elseif view.mergeOriginal then
        local ok, failure = RestoreFrame(view.frame, view.mergeOriginal)
        if not ok then error(failure) end
    end
end

local function UpdateCaption(view)
    if not view.showTitle then return end
    if view.mergeViews then
        view.title:SetText(Bars.Services.BarConfig.Name(view.id) .. " (" .. table.getn(view.layoutButtons) .. " slots)")
        return
    end
    if view.gridWidth < 320 then
        local page = Bars.Services.BarConfig.Page(view.id)
        local label = "Bar " .. page
        if view.behaviorMatched then label = view.gridWidth < 80 and page .. ">" .. view.page or label .. " >" .. view.page end
        view.title:SetText(label); return
    end
    if not view.page then view.title:SetText("BootyActionBars (slots 1-12)"); return end
    local label
    if view.behaviorMatched then label = "BootyActionBars " .. Bars.Services.BarConfig.Page(view.id) .. " (source " .. view.page
    else label = view.id == 1 and "BootyActionBars (page " .. view.page or "BootyActionBars custom " .. Bars.Services.BarConfig.Page(view.id) .. " (fixed" end
    view.title:SetText(label .. ", slots " .. (view.offset + 1) .. "-" .. (view.offset + 12) .. ")")
end
local function FormatHotkey(button, key, second, nativeEvent, nativeArg)
    local text = key and (type(GetBindingText) == "function" and GetBindingText(key, "KEY_", 1) or key) or ""
    this, event, arg1 = button, nativeEvent, nativeArg
    if second then
        local secondary = type(GetBindingText) == "function" and GetBindingText(second, "KEY_", 1) or second
        text = text .. " / " .. secondary
    end
    -- A formatter hook may alter legacy globals before the native text write.
    this, event, arg1 = button, nativeEvent, nativeArg
    button.hotkey:SetText(text)
end
local function UpdateHotkey(button, key, second)
    local previousThis, previousEvent, previousArg = this, event, arg1
    this = button
    local ok, failure = pcall(FormatHotkey, button, key, second, previousEvent, previousArg)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ok then error(failure) end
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
        return
    end
    if force or not button.bindingLabelReady or button.labelPrimary ~= first or button.labelSecondary ~= second then
        button.bindingLabelReady = false
        UpdateHotkey(button, first, second)
        button.labelPrimary, button.labelSecondary, button.bindingLabelReady = first, second, true
    end
    if force or button.bindingLabelShown ~= shown then
        if shown then button.hotkey:Show() else button.hotkey:Hide() end
        button.bindingLabelShown = shown
    end
    button.draftActive, button.draftPrimary = editing and known or false, editing and first or nil
    button.bindingLabelAssign = editing
end
local function UpdateCount(button)
    local count = button.rendered.count or 0
    button.count:SetText(count > 0 and count or "")
end

local function UpdatePressed(button)
    local pressed = button.bindingSelected or button.pressed or button.mousePressed
    -- MouseUp runs before the client's pressed-state check for OnClick. The
    -- client owns that state; our overlay also supplies keyboard feedback.
    Appearance.SetPressed(button,pressed,button.bindingSelected == true)
end
local function CancelPressed(button)
    -- A remap or suspension cancels the action even if the client later
    -- delivers OnClick for the mouse press which started before that change.
    if button.mouseHeld then button.skipClick = true end
    button.pressed, button.mousePressed = false, false
    UpdatePressed(button)
end
local function Click()
    if BindingMode() then
        Appearance.SetChecked(this,this.rendered.checked)
        this.mousePressed, this.mouseHeld = false, false
        if not Bars.APIs.BindingEditor.CaptureMouseButton(arg1) then Bars.APIs.BindingEditor.SelectButton(this, this.bar.id, this.index) end
        return
    end
    if arg1 ~= "LeftButton" and arg1 ~= "RightButton" then return end
    if LayoutMode() then Appearance.SetChecked(this,this.rendered.checked); CancelPressed(this); return end
    -- Native CheckButton clicks toggle checked before invoking this script.
    Appearance.SetChecked(this,this.rendered.checked)
    this.mousePressed, this.mouseHeld = false, false; UpdatePressed(this)
    if this.bar.id == 1 then this.bar.callbacks.Click(this.index, arg1, this.skipClick)
    else this.bar.callbacks.Click(this.index, arg1, this.skipClick, this.bar.id) end
    this.skipClick = nil
end
local function MouseDown()
    if BindingMode() or LayoutMode() then return end
    if arg1 == "LeftButton" or arg1 == "RightButton" then
        this.skipClick = nil
        this.mousePressed, this.mouseHeld = true, true; UpdatePressed(this)
    end
end
local function MouseUp()
    this.mousePressed, this.mouseHeld = false, false; UpdatePressed(this)
end
local function Pickup()
    if BindingMode() or LayoutMode() then return end
    if type(IsShiftKeyDown) == "function" then
        local shift = IsShiftKeyDown()
        if shift and shift ~= 0 then
            this.skipClick = true; CancelPressed(this)
            if this.bar.id == 1 then this.bar.callbacks.Pickup(this.index)
            else this.bar.callbacks.Pickup(this.index, this.bar.id) end
        end
    end
end
local function Place()
    if BindingMode() or LayoutMode() then return end
    this.skipClick = true; CancelPressed(this)
    if this.bar.id == 1 then this.bar.callbacks.Place(this.index)
    else this.bar.callbacks.Place(this.index, this.bar.id) end
end
local function Tooltip(button)
    if BindingMode() or LayoutMode() then return true end
    if button.bar.callbacks.Tooltip then
        local ok, failure = button.bar.callbacks.Tooltip(button.index, button.bar.id)
        if ok == false and failure then error(failure) end
        return ok
    end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT"); GameTooltip:SetAction(button.action)
end
local function LeaveTooltip(button)
    if button.bar.callbacks.LeaveTooltip then
        local ok, failure = button.bar.callbacks.LeaveTooltip(button.index, button.bar.id)
        if ok == false and failure then error(failure) end
        return ok
    end
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end
local function Leave()
    Appearance.Hover(this, false)
    this.mousePressed = false; UpdatePressed(this)
    LeaveTooltip(this)
end
local function Enter()
    Appearance.Hover(this, true)
    if BindingMode() or LayoutMode() then return end
    if this.hasAction and GameTooltip and GameTooltip.SetAction then
        Tooltip(this)
    end
end
local function Hide()
    local view = this.bar
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ok, failure = pcall(view.SetCursorGrid, view, false)
    local firstFailure = not ok and tostring(failure) or nil
    ok, failure = pcall(Countdown, "SetViewVisible", view, false)
    if not ok and not firstFailure then firstFailure = tostring(failure) end
    this, event, arg1 = previousThis, previousEvent, previousArg
    if view.id == 1 then ok, failure = pcall(view.callbacks.OnHide)
    else ok, failure = pcall(view.callbacks.OnHide, view.id) end
    if not ok and not firstFailure then firstFailure = tostring(failure) end
    this, event, arg1 = previousThis, previousEvent, previousArg
    if firstFailure then error(firstFailure, 0) end
end
local function Show()
    if this.bar.id == 1 then this.bar.callbacks.OnShow()
    else this.bar.callbacks.OnShow(this.bar.id) end
    Countdown("SetViewVisible", this.bar, true)
end
local function ClearTooltip(button)
    LeaveTooltip(button)
end
local function SuspendButton(button, preserveHover)
    local firstFailure
    local ok, failure = pcall(CancelPressed, button)
    if not ok then firstFailure = tostring(failure) end
    ok, failure = pcall(Appearance.SetPressed, button, false)
    if not ok and not firstFailure then firstFailure = tostring(failure) end
    ok, failure = pcall(button.cooldown.Hide, button.cooldown)
    if not ok and not firstFailure then firstFailure = tostring(failure) end
    if not preserveHover then
        ok, failure = pcall(Appearance.Hover, button, false)
        if not ok and not firstFailure then firstFailure = tostring(failure) end
    end
    ok, failure = pcall(ClearTooltip, button)
    if not ok and not firstFailure then firstFailure = tostring(failure) end
    return firstFailure == nil, firstFailure
end
UpdateEmpty = function(button)
    local view = button.bar
    local shown = view.showEmptyButtons or view.cursorGrid or view.editing or BindingMode() or button.hasAction
    local wasHidden = button.emptyHidden
    button.emptyHidden = not shown
    Appearance.Empty(button,shown and not button.hasAction)
    if shown then button:Show()
    else
        -- Cancel the old gesture before a later action can occupy this slot.
        local firstFailure
        if not wasHidden then
            local ok, failure = SuspendButton(button, false)
            if not ok then firstFailure = failure end
        end
        button:Hide()
        if firstFailure then error(firstFailure, 0) end
    end
end

function ActionBar.Create(callbacks, barId)
    barId = barId or 1
    if not Bars.Services.BarConfig.ValidOrdinaryID(barId) then
        error("Invalid action bar identity.")
    end
    if pooled[barId] then return pooled[barId] end
    local frameName = barId == 1 and "BootyActionBarsTrialBar" or "BootyActionBarsBar" .. barId
    local frame = UI.CreateContainer(frameName, UIParent)
    local view = {id = barId, frame = frame, buttons = {}, callbacks = callbacks, gridWidth = 524,
        showTitle = true, showHotkeys = true, showCounts = true, showMacroNames = true,
        showEmptyButtons = true, editing = false, displayReady = true}
    view.mergeHost, view.mergeOrdinal, view.mergeLayoutButtons = view, 0, {}
    view.layoutButtons = view.buttons
    frame.bar = view
    view.appearanceTarget = Appearance.CreateTarget({id = view.id, frame = frame,
        getLayoutCount = function() return table.getn(view.layoutButtons or view.buttons) end,
        getLayoutFrame = function(index) return (view.layoutButtons or view.buttons)[index] end,
        isMergedChild = function() return view.mergeHost ~= nil and view.mergeHost ~= view end,
        getTitle = function() return view.title end,
        getVisibleCount = function() return view.count or table.getn(view.buttons) end,
        isButtonVisible = function(index) local button = view.buttons[index]; return button ~= nil and button.emptyHidden ~= true end})
    function view:GetAppearanceTarget() return self.appearanceTarget end
    -- Native position APIs require a movable/resizable frame even while the
    -- editor is locked. Only the editor handle owns drag scripts.
    frame:SetMovable(true)
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    if frame.SetUserPlaced then frame:SetUserPlaced(false) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:SetWidth(524); frame:SetHeight(40)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, -180 + (Bars.Services.BarConfig.Page(barId) - 1) * 68)
    local title = UI.CreateComponentLabel(frame, "BootyActionBars (slots 1-12)", "white")
    view.title = title
    title:SetPoint("BOTTOM", frame, "TOP", 0, 8)
    title:SetWidth(524); title:SetHeight(20)
    frame:Hide()
    for index = 1, 12 do
        local prefix = barId == 1 and "BootyActionBarsActionButton" or "BootyActionBarsBar" .. barId .. "ActionButton"
        local name = prefix .. index
        local button = UI.CreateCheckButton(name, frame)
        view.buttons[index] = button
        button.index, button.action, button.bar = index, Bars.Services.BarConfig.Offset(barId) + index, view
        button.bindingCommand = Bars.Services and Bars.Services.BindingService and Bars.Services.BindingService.Command(barId, index)
        button:SetID(index); button:SetWidth(40); button:SetHeight(40)
        button:SetPoint("LEFT", frame, "LEFT", (index - 1) * 44, 0)
        button.icon = UI.CreateTexture(button, name .. "Icon", "ARTWORK")
        button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 4, -4)
        button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -4, 4)
        local resources = Appearance.InitializeButton(button, view:GetAppearanceTarget(), button.icon)
        button.cooldownTextHolder, button.checkedTexture, button.hoverFeedback = resources.cooldownTextHolder, resources.checkedTexture, resources.hoverFeedback
        button.pressFeedback = UI.CreateNativeActionButtonFeedback(button, "pressed")
        button.cooldown = UI.CreateModel(name .. "Cooldown", button, "CooldownFrameTemplate")
        button.cooldown:SetAllPoints(button.icon); button.cooldown:Hide()
        Countdown("Attach", button)
        button.count = UI.CreateLabel(button.cooldownTextHolder, name .. "Count", "OVERLAY", "NumberFontNormal")
        button.count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
        button.hotkey = UI.CreateLabel(button.cooldownTextHolder, nil, "OVERLAY", "NumberFontNormalSmallGray")
        button.hotkey:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
        button.hotkey:SetWidth(32); button.hotkey:SetJustifyH("RIGHT")
        -- SuperMacro uses these conventional globals during wrapped reads.
        button.nameLabel = UI.CreateLabel(button.cooldownTextHolder, name .. "Name", "OVERLAY", "GameFontHighlightSmallOutline")
        button.nameLabel:SetPoint("BOTTOM", button, "BOTTOM", 0, 2)
        button.nameLabel:SetWidth(32); button.nameLabel:SetHeight(12); button.nameLabel:Hide()
        Appearance.ConfigureButton(button, {cooldown = button.cooldown, hotkey = button.hotkey, count = button.count, nameLabel = button.nameLabel, pressFeedback = button.pressFeedback})
        button.rendered, button.pressed, button.mousePressed = {}, false, false
        button.mouseHeld = false
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp", "Button4Up", "Button5Up")
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnClick", Click); button:SetScript("OnMouseDown", MouseDown)
        button:SetScript("OnMouseUp", MouseUp)
        button:SetScript("OnDragStart", Pickup); button:SetScript("OnReceiveDrag", Place)
        button:SetScript("OnDragStop",function() if button.bar.callbacks.DragStop then button.bar.callbacks.DragStop() end end)
        button:SetScript("OnEnter", Enter); button:SetScript("OnLeave", Leave)
    end
    frame:SetScript("OnHide", Hide); frame:SetScript("OnShow", Show)
    function view:Show()
        local editor = Bars.APIs.Editor
        if editor then
            local ok, failure = editor.ApplyView(self:GetLayoutSurface(), true)
            if not ok then return false, failure end
        end
        self.frame:Show()
        Countdown("SetViewVisible", self, true)
        return true
    end
    function view:SetPage(page, offset, matched)
        self.page, self.offset, self.behaviorMatched = page, offset, matched
        for index, button in ipairs(self.buttons) do button.action = offset + index end
        UpdateCaption(self)
    end
    function view:SetMergeGroup(host, ordinal, members)
        host, ordinal = host or self, ordinal or 0
        if type(host) ~= "table" or not host.frame or not host.buttons or type(ordinal) ~= "number"
            or ordinal < 0 or ordinal >= table.getn(Bars.Services.BarConfig.OrdinaryIDs) or ordinal ~= math.floor(ordinal) then return false, "Invalid merged action bar composition." end
        local signature = 0
        if host == self then
            members = members or {self}
            if table.getn(members) < 1 or table.getn(members) > table.getn(Bars.Services.BarConfig.OrdinaryIDs) or members[1] ~= self then return false, "Invalid merged source order." end
            for _, source in ipairs(members) do
                if type(source) ~= "table" or not source.buttons or table.getn(source.buttons) ~= 12 then return false, "Merged sources must retain twelve buttons." end
                signature = signature * (table.getn(Bars.Services.BarConfig.LayoutIDs) + 1) + source.id
            end
        end
        local expectedParent = host ~= self and host.frame or self.mergeOriginal and self.mergeOriginal.parent or self.frame:GetParent()
        if self.mergeHost == host and self.mergeOrdinal == ordinal and self.mergeSignature == signature
            and self.frame:GetParent() == expectedParent and not self.mergeRepairPending then return true end
        self.mergeRollback = self.mergeRollback or {}
        CaptureFrame(self.frame, self.mergeRollback)
        local shown = self.title:IsShown()
        self.mergeRollback.titleShown = shown ~= nil and shown ~= false and shown ~= 0
        local oldThis, oldEvent, oldArg = this, event, arg1
        local ok, failure = pcall(ComposeFrame, self, host)
        if not ok then
            local restored, reason = RestoreFrame(self.frame, self.mergeRollback)
            local titleOK, titleReason = pcall(MergeTitle, self, self.mergeRollback.titleShown)
            if not titleOK and restored then restored, reason = false, tostring(titleReason) end
            self.mergeRepairPending, self.displayReady = not restored, false; if self.layoutSurface then self.layoutSurface:InvalidateDrawing() end
            this, event, arg1 = oldThis, oldEvent, oldArg
            return false, tostring(failure) .. (not restored and " Restoration: " .. tostring(reason) or "")
        end
        this, event, arg1 = oldThis, oldEvent, oldArg
        self.mergeHost, self.mergeOrdinal, self.mergeSignature = host, ordinal, signature
        self.mergeRepairPending, self.displayReady = nil, false; if self.layoutSurface then self.layoutSurface:InvalidateDrawing() end
        if host == self then
            self.mergeOriginal = nil
            self.mergeViews = table.getn(members) > 1 and members or nil
            if self.mergeViews then
                local count = 0
                for _, source in ipairs(members) do for _, button in ipairs(source.buttons) do count = count + 1; self.mergeLayoutButtons[count] = button end end
                for index = count + 1, table.getn(self.mergeLayoutButtons) do self.mergeLayoutButtons[index] = nil end
                self.layoutButtons = self.mergeLayoutButtons
            else self.layoutButtons = self.buttons end
        else self.mergeViews, self.layoutButtons = nil, self.buttons end
        return true
    end
    function view:SetGrid(value)
        if self.mergeHost ~= self then return self.mergeHost:SetGrid(value) end
        self.frame:SetWidth(value.barWidth); self.frame:SetHeight(value.barHeight)
        local size, inset = value.buttonSize or 40, value.iconInset or 4
        local step, columns = size + value.spacing, value.columns
        self.frame:SetAlpha((value.opacityPct or 100) / 100)
        for index, button in ipairs(self.layoutButtons) do
            local row = math.floor((index - 1) / columns)
            local column = index - 1 - row * columns
            button.layoutIndex = index
            button:SetWidth(size); button:SetHeight(size)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self.frame, "TOPLEFT", column * step, -row * step)
            button.icon:ClearAllPoints()
            button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
            button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
            button.hotkey:SetWidth(size)
            button.nameLabel:SetWidth(size)
        end
        self.gridWidth = value.barWidth
        title:SetWidth(value.barWidth); title:SetHeight(20)
        UpdateCaption(self)
        return true
    end
    function view:SetOwnDisplay(value, repair)
        self.appearanceTarget:Apply(value, repair)
        Countdown("ConfigureView", self, value)
        local rebuild = repair == true or not self.displayReady
        local caption = value.showTitle and self.mergeHost == self
        local titleChanged = rebuild or self.showTitle ~= caption
        local hotkeysChanged = rebuild or self.showHotkeys ~= value.showHotkeys
        local countsChanged = rebuild or self.showCounts ~= value.showCounts
        local names = value.showMacroNames ~= false
        local empties = value.showEmptyButtons ~= false
        local namesChanged, emptiesChanged = rebuild or self.showMacroNames ~= names, rebuild or self.showEmptyButtons ~= empties
        if not titleChanged and not hotkeysChanged and not countsChanged and not namesChanged and not emptiesChanged then return true end
        self.displayReady = false
        self.showTitle, self.showHotkeys, self.showCounts = caption, value.showHotkeys, value.showCounts
        self.showMacroNames, self.showEmptyButtons = names, empties
        if titleChanged then
            if self.showTitle then UpdateCaption(self); title:Show() else title:Hide() end
        end
        for index = 1, 12 do
            local button = self.buttons[index]
            if hotkeysChanged then
                BindingLabel(button, true)
            end
            if countsChanged then
                if self.showCounts then UpdateCount(button); button.count:Show() else button.count:Hide() end
            end
            if namesChanged then
                if self.showMacroNames then
                    button.nameLabel:SetText(button.rendered.macroName or "")
                    button.nameLabel:Show()
                else button.nameLabel:Hide() end
            end
            if emptiesChanged then UpdateEmpty(button) end
        end
        self.displayReady = true
        return true
    end
    function view:SetDisplay(value, repair)
        if self.mergeHost == self and self.mergeViews then
            for index = 2, table.getn(self.mergeViews) do
                local ok, failure = self.mergeViews[index]:SetOwnDisplay(value, repair)
                if ok == false then return false, failure end
            end
        end
        return self:SetOwnDisplay(value, repair)
    end
    function view:SetEditing(value)
        self.editing = value == true
        if self.mergeHost == self and self.mergeViews then
            for index = 2, table.getn(self.mergeViews) do self.mergeViews[index]:SetEditing(value) end
        end
        for _, button in ipairs(self.buttons) do UpdateEmpty(button) end
        return true
    end
    function view:SetCursorGrid(value)
        value = value == true
        if (self.cursorGrid == true) == value then return true end
        self.cursorGrid = value
        local previousThis, previousEvent, previousArg = this, event, arg1
        local firstFailure
        if not self.showEmptyButtons then
            for _, button in ipairs(self.buttons) do
                local ok, failure = pcall(UpdateEmpty, button)
                if not ok and not firstFailure then firstFailure = tostring(failure) end
            end
        end
        this, event, arg1 = previousThis, previousEvent, previousArg
        if firstFailure then error(firstFailure, 0) end
        return true
    end
    function view:Hide()
        local previousThis, previousEvent, previousArg = this, event, arg1
        local ran, ok, failure = pcall(self.Suspend, self)
        local firstFailure
        if not ran then firstFailure = tostring(ok)
        elseif ok == false then firstFailure = failure or "The action bar could not be suspended." end
        local hidden, reason = pcall(self.frame.Hide, self.frame)
        if not hidden and not firstFailure then firstFailure = tostring(reason) end
        local countdownHidden, countdownFailure = pcall(Countdown, "SetViewVisible", self, false)
        if not countdownHidden and not firstFailure then firstFailure = tostring(countdownFailure) end
        this, event, arg1 = previousThis, previousEvent, previousArg
        return firstFailure == nil, firstFailure
    end
    function view:Suspend(preserveHover)
        local previousThis, previousEvent, previousArg = this, event, arg1
        local firstFailure
        if not preserveHover then
            local ok, failure = pcall(self.SetCursorGrid, self, false)
            if not ok then firstFailure = tostring(failure) end
        end
        for _, button in ipairs(self.buttons) do
            -- A page change keeps the button under the pointer visible;
            -- one failing widget must not keep later animations running.
            local ran, ok, failure = pcall(SuspendButton, button, preserveHover)
            if not ran and not firstFailure then firstFailure = tostring(ok)
            elseif ok == false and not firstFailure then firstFailure = failure end
        end
        local ended, failure = pcall(Countdown, "SuspendView", self)
        if not ended and not firstFailure then firstFailure = tostring(failure) end
        this, event, arg1 = previousThis, previousEvent, previousArg
        return firstFailure == nil, firstFailure
    end
    function view:CancelInput(onlyHeld, preserveHover)
        local previousThis, previousEvent, previousArg = this, event, arg1
        local firstFailure
        if self.callbacks.CancelDrag then
            local ok,result,reason=pcall(self.callbacks.CancelDrag)
            if not ok or result==false then firstFailure=not ok and tostring(result) or reason end
        end
        for _, button in ipairs(self.mergeHost == self and self.layoutButtons or self.buttons) do
            local ok, failure = pcall(CancelPressed, button)
            if not ok and not firstFailure then firstFailure = tostring(failure) end
            ok, failure = pcall(Appearance.SetPressed, button, false)
            if not ok and not firstFailure then firstFailure = tostring(failure) end
            if not preserveHover then
                ok, failure = pcall(Appearance.Hover, button, false)
                if not ok and not firstFailure then firstFailure = tostring(failure) end
                ok, failure = pcall(ClearTooltip, button)
                if not ok and not firstFailure then firstFailure = tostring(failure) end
            end
        end
        this, event, arg1 = previousThis, previousEvent, previousArg
        return firstFailure == nil, firstFailure
    end
    function view:SetPressed(index, pressed)
        local button = self.buttons[index]
        button.pressed = pressed
        UpdatePressed(button)
    end
    function view:SetBindingSelected(index, selected)
        local button = self.buttons[index]
        button.bindingSelected = selected == true
        UpdatePressed(button)
        return true
    end
    function view:RefreshBindingDraft(saved)
        local previousThis, previousEvent, previousArg = this, event, arg1
        local firstFailure
        for _, button in ipairs(self.buttons) do
            this = button
            local ok, reason = pcall(BindingLabel, button, false, saved)
            this, event, arg1 = previousThis, previousEvent, previousArg
            if not ok and not firstFailure then firstFailure = tostring(reason) end
        end
        return firstFailure == nil, firstFailure
    end
    function view:Binding(index, key)
        local button = self.buttons[index]
        if button.bindingKey == key and self.displayReady and not BindingMode() then return end
        button.bindingKey = key
        if not self.showHotkeys and not BindingMode() then return end
        local ready = self.displayReady
        self.displayReady = false
        BindingLabel(button, not ready)
        self.displayReady = ready
    end
    function view:Render(index, data, force, rangeOnly)
        local button, old = self.buttons[index], self.buttons[index].rendered
        if button.bindingSelected then UpdatePressed(button) end
        local availabilityChanged = button.hasAction ~= data.hasAction
        if button.hasAction and not data.hasAction then CancelPressed(button) end
        button.hasAction = data.hasAction
        if force or availabilityChanged then UpdateEmpty(button) end
        if force or old.macroName ~= data.macroName then
            if self.showMacroNames then
                button.nameLabel:SetText(data.macroName or "")
                button.nameLabel:Show()
            end
            old.macroName = data.macroName
        end
        if force or old.texture ~= data.texture then Appearance.SetIcon(button,data.texture); old.texture = data.texture end
        if force or old.count ~= data.count then
            if self.showCounts then button.count:SetText(data.count > 0 and data.count or "") end
            old.count = data.count
        end
        old.color = Appearance.ApplyColor(button, data)
        old.usable, old.noMana, old.inRange = data.usable, data.noMana, data.inRange
        local checked = data.current or data.autoRepeat
        if force or old.checked ~= checked then Appearance.SetChecked(button,checked); old.checked = checked end
        if force or old.start ~= data.cooldownStart or old.duration ~= data.cooldownDuration or old.enabled ~= data.cooldownEnabled then
            CooldownFrame_SetTimer(button.cooldown, data.cooldownStart, data.cooldownDuration, data.cooldownEnabled and 1 or 0)
            Countdown("Update", button, data.cooldownStart, data.cooldownDuration, data.cooldownEnabled)
            old.start, old.duration, old.enabled = data.cooldownStart, data.cooldownDuration, data.cooldownEnabled
        end
        if not rangeOnly and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button)
            and GameTooltip.IsShown and GameTooltip:IsShown() then
            if data.hasAction then Tooltip(button) else LeaveTooltip(button) end
        end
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
    -- Only this screen package resolves ports to its pooled UI representation.
    -- Controllers retain their own slot mapping/read buffers and receive no UI arrays.
    local api = {id = view.id}
    function api:IsVisible() return frame:IsVisible() end
    function api:IsInputVisible(index) local button = view.buttons[index]; return button ~= nil and button.emptyHidden ~= true end
    function api:IsPressed(index) local button = view.buttons[index]; return button ~= nil and button.pressed == true end
    function api:FindDropIndex()
        for index, button in ipairs(view.buttons) do if button:IsVisible() and MouseIsOver(button) then return index end end
    end
    -- These resource loans are limited to the single update driver and public
    -- profiler's native Model instrumentation. Neither exposes input/cache state.
    function api:GetUpdateFrame() return frame end
    function api:GetCooldownModel(index) local button = view.buttons[index]; return button and button.cooldown end
    function api:HideFrame() return frame:Hide() end
    -- WoW 1.12 action/macro hooks require this to name the real button. Keep
    -- that legacy context scoped and restore it even after a failing hook.
    function api:WithButtonContext(index, callback, first, second, third, fourth)
        local previousThis, previousEvent, previousArg = this, event, arg1
        this = view.buttons[index]
        local ran, result, reason = pcall(callback, first, second, third, fourth)
        this, event, arg1 = previousThis, previousEvent, previousArg
        return ran, result, reason
    end
    function api:ClearMapping() view.offset, view.page, view.behaviorMatched = nil, nil, nil end
    function api:SetMergeGroup(host, ordinal, members)
        local primary = view
        if host ~= nil then primary = screenViews[host] end
        if not primary then return false, "Invalid merged action bar port." end
        local sources
        if primary == view then
            if members then
                sources = view.mergeSources or {}; view.mergeSources = sources
                for _, member in ipairs(members) do
                    if not screenViews[member] then return false, "Invalid merged source port." end
                end
                for index, member in ipairs(members) do sources[index] = screenViews[member] end
                for index = table.getn(members) + 1, table.getn(sources) do sources[index] = nil end
            end
        end
        return view:SetMergeGroup(primary, ordinal, sources)
    end
    function api:Show() return view:Show() end
    function api:Hide() return view:Hide() end
    function api:Suspend(value) return view:Suspend(value) end
    function api:CancelInput(first, second) return view:CancelInput(first, second) end
    function api:SetPage(first, second, third) return view:SetPage(first, second, third) end
    function api:SetGrid(value) return view:SetGrid(value) end
    function api:SetDisplay(first, second) return view:SetDisplay(first, second) end
    function api:SetEditing(value) return view:SetEditing(value) end
    function api:SetCursorGrid(value) return view:SetCursorGrid(value) end
    function api:SetPressed(first, second) return view:SetPressed(first, second) end
    function api:SetBindingSelected(first, second) return view:SetBindingSelected(first, second) end
    function api:RefreshBindingDraft(value) return view:RefreshBindingDraft(value) end
    function api:Binding(first, second) return view:Binding(first, second) end
    function api:Render(first, second, third, fourth) return view:Render(first, second, third, fourth) end
    function api:GetLayoutSurface() return view:GetLayoutSurface() end
    function api:GetBindingTarget(index) return view:GetBindingTarget(index) end
    function api:FindBindingTarget() return view:FindBindingTarget() end
    screenViews[api], pooled[barId] = view, api
    return api
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.ActionBar = {
    SetDragPreview = ActionBar.SetDragPreview,
    Create = ActionBar.Create,
}
