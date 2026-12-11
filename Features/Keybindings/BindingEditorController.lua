local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local BindingEditor = {}
Bars.Modules.BindingEditor = BindingEditor
local state = {editing = false, active = false, confirming = false, dirty = false, pendingCount = 0,
    conflictCount = 0, preview = "", message = "Bindings are unchanged until Save."}
local service, capture, confirmation, selectedButton, observer, windowOwner, controls
local subscribers = {}
local Notify, CaptureKeys, EndMode, MouseInput

local function Run(callback, first, second, third)
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ran, result, reason = pcall(callback, first, second, third)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ran then return false, tostring(result) end
    if result == false then return false, reason end
    return true
end
local function Observe()
    local status = BindingEditor.GetStatus()
    if observer then local ok,reason=Run(observer,status);if not ok then return false,reason end end
    for _,callback in pairs(subscribers) do
        local ok,reason=Run(callback,status);if not ok then return false,reason end
    end
    return true
end
local function Failure(reason)
    state.failure, state.message = tostring(reason), tostring(reason)
    Observe()
    return false, reason
end
local function Summary()
    if service then
        local current = service.GetStatus()
        state.pendingCount, state.conflictCount = current.changedCount, current.conflictCount
        state.dirty, state.preview = current.changedCount > 0, service.GetPreview()
    end
    local command = state.command or state.lastCommand
    if command and service and state.editing then
        local ok, first, second = service.GetKeys(command)
        if not ok then return false, first end
        state.firstKey, state.secondKey = first, second
    else state.firstKey, state.secondKey = nil, nil end
    return true
end
local function CaptureMouse(enabled)
    if not capture then return true end
    if not enabled then
        local ok,reason=Run(capture.EnableMouse,capture,false)
        local detached,failure=Run(capture.SetScript,capture,"OnMouseUp",nil)
        return ok and detached,reason or failure
    end
    if capture:SetScript("OnMouseUp", enabled and MouseInput or nil)==false then error("Mouse capture callback was declined.") end
    if capture:EnableMouse(enabled)==false then error("Mouse capture was declined.") end
end
Notify = function()
    local ok, failure = Summary()
    if not ok then return Failure(failure) end
    ok, failure = Run(CaptureMouse,state.editing and not state.confirming and state.command~=nil)
    if not ok then return Failure(failure) end
    if capture and capture.label then
        local label = state.command and ((Bars.Services.BarConfig.Name(state.barId))
            .. ", button " .. state.index) or "Click an action button"
        capture.label:SetText(state.command and (label .. " - press a key, middle or side mouse button anywhere. Escape clears; right-click cancels selection.") or "Click an action button to assign a key.")
    end
    ok, failure = Observe()
    if not ok then return Failure(failure) end
    return true
end
local function RefreshVisibility()
    local editor = Bars.APIs.Editor
    local editing = editor and editor.IsEditing and editor.IsEditing() or false
    local ok, failure = Bars.APIs.Engine.SetViewsEditing(editing)
    local special = Bars.APIs.SpecialBars
    if special and special.RefreshButtonVisibility then
        local accepted, reason = Run(special.RefreshButtonVisibility)
        if not accepted and ok then ok, failure = false, reason end
    end
    return ok, failure
end
local function CancelInput()
    local ok, failure = Bars.APIs.Engine.CancelViewInputs()
    local special = Bars.APIs.SpecialBars
    if special then
        local accepted, reason = special.CancelViewInputs()
        if not accepted and ok then ok, failure = false, reason end
    end
    return ok, failure
end
function BindingEditor.GetDraftKey(command, nativeKey)
    if state.editing and service then
        local known, first, second = service.GetDraftKeys(command)
        if known then return first, second, true end
    end
    return nativeKey, nil, false
end
function BindingEditor.RefreshDraft(saved)
    local ok, failure = Bars.APIs.Engine.RefreshViewBindings(saved)
    local special = Bars.APIs.SpecialBars
    if special then
        local accepted, reason = special.RefreshViewBindings(saved)
        if not accepted and ok then ok, failure = false, reason end
    end
    return ok, failure
end
local function SelectedFeedback(target, selected)
    if not target then return true end
    return Run(target.SetSelected, target, selected)
end
local function Deselect()
    if state.command then state.lastCommand = state.command end
    state.command, state.armed = nil, false
    local released,reason=Run(CaptureMouse,false)
    local ok, failure = SelectedFeedback(selectedButton, false)
    if ok then selectedButton = nil end
    return released and ok,reason or failure
end
local function Choose(barId, index, button)
    if not state.editing or state.confirming then return false, "Begin binding mode before choosing a button." end
    local command = Bars.Services.BindingService.Command(barId, index)
    if not command then return Failure("Choose a known bar and a valid button index.") end
    local ok, reason = Deselect()
    if not ok then return Failure(reason) end
    state.barId, state.index, state.command, state.armed = barId, index, command, true
    selectedButton = button
    ok, reason = SelectedFeedback(button, true)
    if not ok then return Failure(reason) end
    state.failure, state.message = nil, "Button selected. Press its next key; the draft is shown immediately."
    return Notify()
end
local function StageInput(key)
    if not state.editing or state.confirming then return end
    if key == "ESCAPE" then if state.command then BindingEditor.ClearSelection() end; return end
    if type(key) ~= "string" or key == "UNKNOWN" or key == "SHIFT" or key == "CTRL" or key == "ALT"
        or key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then return end
    -- Match the canonical stock 1.12 modifier prefix order.
    local shift = type(IsShiftKeyDown) == "function" and IsShiftKeyDown()
    local control = type(IsControlKeyDown) == "function" and IsControlKeyDown()
    local alt = type(IsAltKeyDown) == "function" and IsAltKeyDown()
    if shift and shift ~= 0 then key = "SHIFT-" .. key end
    if control and control ~= 0 then key = "CTRL-" .. key end
    if alt and alt ~= 0 then key = "ALT-" .. key end
    BindingEditor.StageKey(key)
end
local function KeyDown()
    local ok, failure = Run(StageInput,arg1)
    if not ok then Failure(failure) end
end
function BindingEditor.CaptureMouseButton(name)
    local key=name == "MiddleButton" and "BUTTON3" or name == "Button4" and "BUTTON4" or name == "Button5" and "BUTTON5"
    if not key then return false end
    if state.editing and not state.confirming and state.command then
        local ok,failure=Run(StageInput,key);if not ok then Failure(failure) end
    end
    return true
end
local function SelectUnderMouse(target)
    if not target then return false end
    BindingEditor.SelectButton(target, target.barId, target.index)
    return true
end
local function DispatchMouse(name)
    if BindingEditor.CaptureMouseButton(name) then return end
    if not state.editing or state.confirming or not state.command then return end
    if name=="LeftButton" then
        -- The armed full-screen capture owns input. Only explicit editor
        -- controls and visible action targets may receive this click.
        for _,button in ipairs(controls or {}) do
            if button:IsVisible() and MouseIsOver(button) then button:Click();return end
        end
        if SelectUnderMouse(Bars.APIs.Engine.FindBindingTarget()) then return end
        local special=Bars.APIs.SpecialBars
        if special and (SelectUnderMouse(special.FindBindingTarget())) then return end
    elseif name~="RightButton" then return end
    local ok,reason=Deselect();if not ok then return Failure(reason) end
    state.message="Selection cleared. Click another action button."
    return Notify()
end
MouseInput = function()
    local ok,reason=Run(DispatchMouse,arg1)
    if not ok then Failure(reason) end
end
function BindingEditor.SetControls(value) controls=value end
local function CreateCapture()
    if capture and capture.ready then return true end
    if not capture then capture = UI.CreateContainer("BootyActionBarsBindingCapture", UIParent) end
    capture:SetAllPoints(UIParent); capture:SetFrameStrata("TOOLTIP")
    capture:EnableMouse(false); capture:EnableKeyboard(false)
    if not capture.banner then capture.banner = UI.CreateToolbarSurface(capture, true, true) end
    capture.banner:EnableMouse(false)
    if not capture.label then capture.label = UI.CreateComponentLabel(capture.banner, "", "white") end
    local screenWidth = UI.GetFrameSpan(UIParent)
    local width = math.max(1, math.min(760, screenWidth - 32))
    capture.banner:SetPoint("TOP", UIParent, "TOP", 0, -36); capture.banner:SetWidth(width); capture.banner:SetHeight(48)
    capture.label:ClearAllPoints(); capture.label:SetPoint("CENTER", capture.banner, "CENTER", 0, 0)
    capture.label:SetWidth(math.max(1,width-24)); capture.label:SetHeight(40); capture.label:SetJustifyH("CENTER"); capture.label:SetJustifyV("MIDDLE")
    capture:Hide()
    capture.ready = true
    return true
end
CaptureKeys = function(enabled)
    if not capture then return true end
    if not enabled then
        -- A failing client setter must not keep the remaining input resources
        -- alive. Each cleanup is attempted, and the original failure survives.
        local ok, firstFailure = Run(capture.EnableKeyboard, capture, false)
        local detached, reason = Run(capture.SetScript, capture, "OnKeyDown", nil)
        if not detached and not firstFailure then firstFailure = reason end
        local mouse, mouseFailure = Run(capture.EnableMouse,capture,false)
        if not mouse and not firstFailure then firstFailure=mouseFailure end
        local detachedMouse, detachFailure=Run(capture.SetScript,capture,"OnMouseUp",nil)
        if not detachedMouse and not firstFailure then firstFailure=detachFailure end
        local hidden, hideFailure = Run(capture.Hide, capture)
        if not hidden and not firstFailure then firstFailure = hideFailure end
        return firstFailure == nil, firstFailure
    end
    capture:EnableKeyboard(enabled)
    capture:SetScript("OnKeyDown", enabled and KeyDown or nil)
    if enabled then capture:Show() else capture:Hide() end
    return true
end
function BindingEditor.SetObserver(callback) observer = callback end
function BindingEditor.Subscribe(owner,callback) subscribers[owner]=callback end
function BindingEditor.Unsubscribe(owner) subscribers[owner]=nil end
function BindingEditor.IsOwnedBy(owner) return windowOwner==owner end
function BindingEditor.IsEditing() return state.editing end
BindingEditor.IsActive = BindingEditor.IsEditing
function BindingEditor.GetStatus() local snapshot = {}; for key, value in pairs(state) do snapshot[key] = value end; return snapshot end
function BindingEditor.Begin(owner)
    if owner then windowOwner = owner end
    if state.editing then return true end
    if not service then service = Bars.Services.BindingService.Create() end
    local ok, failure = service.Begin()
    if not ok then return Failure(failure) end
    ok, failure = Run(CreateCapture)
    if ok then ok, failure = CancelInput() end
    if not ok then service.Cancel(); return Failure(failure) end
    state.editing, state.active, state.confirming, state.failure = true, true, false, nil
    ok, failure = Run(CaptureKeys, true)
    if ok then ok, failure = RefreshVisibility() end
    if not ok then BindingEditor.Cancel(); return Failure(failure) end
    ok, failure = BindingEditor.RefreshDraft(false)
    if not ok then BindingEditor.Cancel(); return Failure(failure) end
    state.lastCommand, state.armed = nil, false
    state.message = "Click an action button, then press a key."
    ok, failure = Run(Notify)
    if not ok then BindingEditor.Cancel(); return Failure(failure) end
    return true
end
function BindingEditor.SetSelection(barId, index)
    local target
    if barId == 7 or barId == 8 then
        local special = Bars.APIs.SpecialBars
        target = special and special.GetBindingTarget(barId, index)
    else target = Bars.APIs.Engine.GetBindingTarget(barId, index) end
    return Choose(barId, index, target)
end
function BindingEditor.SelectButton(button, barId, index)
    if button then button = button:GetBindingTarget() end
    if not state.editing or state.confirming then return false end
    if selectedButton == button and state.barId == barId and state.index == index then
        local ok, failure = Deselect()
        if not ok then return Failure(failure) end
        state.failure, state.message = nil, "Selection cleared. Click another action button."
        return Notify()
    end
    return Choose(barId, index, button)
end
function BindingEditor.StageKey(key)
    if not state.editing or state.confirming or not state.command then return Failure("Select a button before pressing a key.") end
    local ok, failure = service.StageKey(state.command, key)
    if not ok then return Failure(failure) end
    ok, failure = Deselect()
    local summarized, summaryFailure = Summary()
    local refreshed, reason = BindingEditor.RefreshDraft(false)
    if not ok or not summarized or not refreshed then return Failure(failure or summaryFailure or reason) end
    state.failure, state.message = nil, "Key staged. Save applies it; Cancel leaves client bindings unchanged."
    return Notify()
end
function BindingEditor.ClearSelection()
    if not state.editing or state.confirming or not state.command then return Failure("Select a button before clearing its keys.") end
    local ok, failure = service.Clear(state.command)
    if not ok then return Failure(failure) end
    ok, failure = Deselect()
    local summarized, summaryFailure = Summary()
    local refreshed, reason = BindingEditor.RefreshDraft(false)
    if not ok or not summarized or not refreshed then return Failure(failure or summaryFailure or reason) end
    state.failure, state.message = nil, "Selected button keys cleared in the preview. Save applies this change."
    return Notify()
end
EndMode = function(saved)
    state.editing, state.active, state.confirming = false, false, false
    local ok, failure = Run(CaptureKeys, false)
    if confirmation then
        local hidden, reason = Run(confirmation.Hide, confirmation)
        if not hidden and not failure then failure = reason end
    end
    local deselected, selectionFailure = Deselect()
    if not deselected and not failure then failure = selectionFailure end
    if service then service.Cancel() end
    state.command, state.lastCommand, state.barId, state.index = nil, nil, nil, nil
    local drafted, draftFailure = BindingEditor.RefreshDraft(saved)
    if not drafted and not failure then failure = draftFailure end
    local visible, reason = RefreshVisibility()
    if not visible and not failure then failure = reason end
    local input, inputFailure = CancelInput()
    if not input and not failure then failure = inputFailure end
    state.message = saved and "Bindings saved." or "Binding changes cancelled; client keys are unchanged."
    if not failure then state.failure = nil end
    local notified, notifyFailure = Run(Notify)
    if not notified and not failure then failure = notifyFailure end
    if failure then return Failure(failure) end
    return ok
end
function BindingEditor.Cancel() return EndMode(false) end
BindingEditor.End = BindingEditor.Cancel
local function ApplySave()
    if not state.editing then return false, "Binding mode closed before saving." end
    local ok, failure = service.Commit(true)
    if not ok then CaptureKeys(state.editing); return Failure(failure) end
    return EndMode(true)
end
local function ConfirmSave()
    if not state.editing or not state.reviewRevision or service.GetStatus().revision ~= state.reviewRevision then
        CaptureKeys(state.editing); return Failure("The preview changed. Review bindings again before saving.")
    end
    return ApplySave()
end
local function CreateConfirmation()
    if confirmation then return true end
    confirmation = UI.Window.CreateProjectConfirmation("BootyActionBarsBindingConfirmation", "Replace existing keybindings", "Replace / Save", "link")
    confirmation:SetWidth(520)
    local originalHide = confirmation:GetScript("OnHide")
    confirmation:SetScript("OnHide", function()
        if originalHide then originalHide() end
        state.confirming = false
        if state.editing then CaptureKeys(true); Notify() end
    end)
    return true
end
function BindingEditor.Save()
    if not state.editing or state.confirming then return false, "Binding editing is inactive or awaiting confirmation." end
    local current = service.GetStatus()
    if current.conflictCount == 0 then return ApplySave() end
    if current.conflictCount > 8 then return Failure("Save a smaller batch: at most eight foreign key conflicts can be reviewed at once.") end
    local ok, failure = Run(CreateConfirmation)
    if not ok then return Failure(failure) end
    if windowOwner and UI.WindowStack then
        ok, failure = Run(UI.WindowStack.SetOwner, confirmation, windowOwner)
        if not ok then return Failure(failure) end
    end
    state.reviewRevision, state.confirming = current.revision, true
    ok, failure = Run(CaptureKeys, false)
    if not ok then state.confirming = false; return Failure(failure) end
    local message = "These keys replace existing commands. Other keys are retained.\n\n" .. service.GetConflictPreview()
    ok, failure = Run(confirmation.Open, confirmation, message, ConfirmSave)
    if not ok then state.confirming = false; CaptureKeys(true); return Failure(failure) end
    Notify()
    return true, "confirmation"
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.BindingEditor = {
    GetDraftKey = BindingEditor.GetDraftKey,
    RefreshDraft = BindingEditor.RefreshDraft,
    CaptureMouseButton = BindingEditor.CaptureMouseButton,
    SetControls = BindingEditor.SetControls,
    SetObserver = BindingEditor.SetObserver,
    Subscribe = BindingEditor.Subscribe,
    Unsubscribe = BindingEditor.Unsubscribe,
    IsOwnedBy = BindingEditor.IsOwnedBy,
    IsEditing = BindingEditor.IsEditing,
    Begin = BindingEditor.Begin,
    SetSelection = BindingEditor.SetSelection,
    SelectButton = BindingEditor.SelectButton,
    StageKey = BindingEditor.StageKey,
    ClearSelection = BindingEditor.ClearSelection,
    Cancel = BindingEditor.Cancel,
    Save = BindingEditor.Save,
    GetStatus = BindingEditor.GetStatus,
}

function BindingEditor.GetState() return Bars.Services.DiagnosticSnapshot.Copy(state) end
