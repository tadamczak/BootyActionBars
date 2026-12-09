local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local General = {}
Bars.Modules.GeneralSettings = General

function General.Create(parent, host, ownerView)
    local frame = UI.CreateContainer(nil, parent)
    frame:SetAllPoints(parent); frame.bootyTextSizeDelta = -2
    local page = UI.CreateResponsiveCanvas(frame, "BootyActionBarsGeneralScroll")
    local view = {frame = frame, canvas = page, confirmationRevision = 0}
    local function Complete(ok, failure)
        if ownerView.Complete then return ownerView.Complete(ok, failure) end
        if not ok and failure then host.Print(failure) end
        view:Refresh()
        return ok, failure
    end
    local visibilityHeading = UI.Settings.CreateSectionAccordion(page, "Show bars", 0, 0, 3, "groups")
    local visibilityBody = UI.CreateContainer(nil, page); visibilityBody:SetAllPoints(page)
    view.visibilityExpanded = true; visibilityHeading:SetExpanded(true); visibilityHeading.label:SetText("-  Show bars")
    local visibilityHelp = UI.CreateComponentLabel(visibilityBody,
        "Choose BootyActionBars and the native bar independently. Both can be hidden. Assigned keys keep working.", "white")
    visibilityHelp:SetJustifyH("LEFT"); visibilityHelp:SetJustifyV("TOP")
    local trialOwner = UI.CreateContainer(nil, visibilityBody)
    local trial = UI.Settings.CreateCheckbox(trialOwner, 0, -2, "Show BootyActionBars", "trialBarEnabled", nil, {
        ensure = function() end,
        get = function()
            local store = Bars.Database.Ensure()
            return store and store.trialBarEnabled == true or false
        end,
        set = function(_, value) Complete(Bars.APIs.ActionCommands.SetTrialEnabled(value)) end,
    })
    local nativeOwner = UI.CreateContainer(nil, visibilityBody)
    local native = UI.Settings.CreateCheckbox(nativeOwner, 0, -2, "Show Native Bar", "nativeMainBarEnabled", nil, {
        ensure = function() end,
        get = function()
            local store = Bars.Database.Ensure()
            return not (store and store.nativeMainBarEnabled == true)
        end,
        set = function(_, value) Complete(Bars.APIs.NativeVisibility.SetNativeEnabled(not value)) end,
    })
    UI.AttachTooltip(native, "Show Native Bar", "Show or hide the native action bar, panels and gryphons independently of BootyActionBars. Both master switches may be off. Assigned keys keep working.")
    local profileHeading = UI.Settings.CreateSectionAccordion(page, "Layout profiles", 0, 0, 3, "list")
    local profileBody = UI.CreateContainer(nil, page); profileBody:SetAllPoints(page)
    view.profileExpanded = true; profileHeading:SetExpanded(true); profileHeading.label:SetText("-  Layout profiles")
    local profileHelp = UI.CreateComponentLabel(profileBody,
        "Save bar layouts, global appearance, shown bars and behavior rules. Profiles leave client actions, keys and master/native switches unchanged.", "white")
    profileHelp:SetJustifyH("LEFT"); profileHelp:SetJustifyV("TOP")
    local profileOwner = UI.CreateContainer(nil, profileBody)
    profileOwner:SetWidth(300); profileOwner:SetHeight(26)
    local profileChoices = {}
    for index = 1, 20 do profileChoices[index] = {value = index, text = ""} end
    local _, profileChoice = UI.CreateChoiceField({parent = profileOwner, x = 0, y = 0,
        label = "Profile", initialText = "Choose layout", width = 200, height = 416,
        firstY = -7, step = 20, buttonOffset = 58, labelValue = true, choices = profileChoices,
        getValue = function() return view.selectedProfileIndex or 0 end,
        onSelect = function(index)
            view.selectedProfileIndex = index
            view.selectedProfile = view.profileNames and view.profileNames[index]
            view.profileNameField:SetText(view.selectedProfile or "")
        end,
        onChanged = function() view:Refresh() end,
    })
    local nameLabel = UI.CreateComponentLabel(profileBody, "Profile name", "white")
    local profileName = UI.CreateFramedEditBox(profileBody, "BootyActionBarsLayoutProfileName", 240)
    profileName:SetMaxLetters(64); profileName:SetAutoFocus(false)
    profileName:SetScript("OnEditFocusGained", function()
        local editor = Bars.APIs.BindingEditor
        if editor and editor.IsEditing() then Complete(editor.Cancel()) end
    end)
    profileName:SetScript("OnEscapePressed", function() this:ClearFocus() end)
    local function Action(text, width)
        local button = UI.CreateButton(profileBody, nil, text, width, 24)
        UI.StyleActionButton(button); button.bootyFlowWidth = width
        return button
    end
    local profileSave, profileLoad = Action("Save layout", 100), Action("Load", 64)
    local profileDelete, profileUndo = Action("Delete", 72), Action("Undo load", 88)
    local profileStatus = UI.CreateComponentLabel(profileBody, "", "white")
    profileStatus:SetJustifyH("LEFT"); profileStatus:SetJustifyV("TOP")
    local function Confirm(titleText, messageText, actionText, action)
        if not view.profileConfirm then
            view.profileConfirm = UI.Window.CreateProjectConfirmation(
                "BootyActionBarsLayoutConfirmation", titleText, actionText, "archive")
        end
        local confirmation = view.profileConfirm
        if UI.WindowStack then UI.WindowStack.SetOwner(confirmation, host.window or frame) end
        confirmation.title:SetText(titleText); confirmation.yes:SetText(actionText)
        view.confirmationRevision = view.confirmationRevision + 1
        local revision = view.confirmationRevision
        confirmation:Open(messageText, function()
            -- A retained approval must not mutate layouts after leaving this page.
            if revision ~= view.confirmationRevision or not frame:IsVisible() then return false end
            return action()
        end)
    end
    profileSave:SetScript("OnClick", function()
        local name, failure = Bars.Services.LayoutProfiles.Name(profileName:GetText())
        if not name then Complete(false, failure); return end
        local store, reason = Bars.Database.Ensure()
        if not store then Complete(false, reason or "Action bar settings are unavailable."); return end
        if store.layoutProfiles and store.layoutProfiles[name] then
            Confirm("Replace layout", "Replace layout " .. name .. " with the current bars?", "Save",
                function() return Complete(Bars.APIs.Profiles.SaveLayoutProfile(name, true)) end)
        else Complete(Bars.APIs.Profiles.SaveLayoutProfile(name, false)) end
    end)
    profileLoad:SetScript("OnClick", function()
        local name = view.selectedProfile
        if name then
            Confirm("Load layout", "Replace the current layout with " .. name .. "? Unsaved layout changes can be recovered with Undo load.", "Load",
                function() return Complete(Bars.APIs.Profiles.LoadLayoutProfile(name)) end)
        end
    end)
    profileDelete:SetScript("OnClick", function()
        local name = view.selectedProfile
        if name then
            Confirm("Delete layout", "Delete layout profile " .. name .. "? The current bars remain.", "Delete",
                function() return Complete(Bars.APIs.Profiles.DeleteLayoutProfile(name)) end)
        end
    end)
    profileUndo:SetScript("OnClick", function() Complete(Bars.APIs.Profiles.UndoLayoutProfile()) end)
    view.showBarsCheckbox, view.showNativeCheckbox = trial, native
    view.trialCheckbox, view.nativeCheckbox = trial, native
    view.profileChoice, view.profileNameField = profileChoice, profileName
    view.profileNames = view.profileNames or {}
    view.profileSaveButton, view.profileLoadButton = profileSave, profileLoad
    view.profileDeleteButton, view.profileUndoButton, view.profileStatus = profileDelete, profileUndo, profileStatus
    local actions = {profileSave, profileLoad, profileDelete, profileUndo}
    visibilityHeading:SetScript("OnClick", function()
        view.visibilityExpanded = not view.visibilityExpanded
        visibilityHeading:SetExpanded(view.visibilityExpanded); visibilityHeading.label:SetText((view.visibilityExpanded and "-  " or "+  ") .. "Show bars")
        Complete(true)
    end)
    profileHeading:SetScript("OnClick", function()
        profileChoice.panel:Hide(); profileName:ClearFocus()
        if view.profileConfirm then view.profileConfirm:Hide() end
        view.profileExpanded = not view.profileExpanded
        profileHeading:SetExpanded(view.profileExpanded); profileHeading.label:SetText((view.profileExpanded and "-  " or "+  ") .. "Layout profiles")
        Complete(true)
    end)
    Bars.APIs.AppearanceSettings.StyleAccordion(visibilityHeading)
    Bars.APIs.AppearanceSettings.StyleAccordion(profileHeading)
    view.visibilityAccordion, view.profileAccordion = visibilityHeading, profileHeading
    local function Position(control, top, width, height)
        control:ClearAllPoints(); control:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -top)
        control:SetWidth(width); control:SetHeight(height)
        return top + height
    end
    local function Text(control, top, width)
        control:SetWidth(width)
        return Position(control, top, width, UI.MeasureTextHeight(control, width))
    end
    local function Checkbox(owner, control, top, width)
        local labelWidth = math.max(1, width - control:GetWidth() - 7)
        control.label:SetWidth(labelWidth); control.labelHit:SetWidth(labelWidth + 5)
        local textHeight = UI.MeasureTextHeight(control.label, labelWidth)
        control.label:SetHeight(textHeight); control.label:ClearAllPoints()
        control.labelHit:ClearAllPoints()
        if textHeight > control:GetHeight() then
            control.label:SetPoint("TOPLEFT", control, "TOPRIGHT", 6, 0)
            control.labelHit:SetPoint("TOPLEFT", control, "TOPRIGHT", 1, 0)
        else
            control.label:SetPoint("LEFT", control, "RIGHT", 6, 0)
            control.labelHit:SetPoint("LEFT", control, "RIGHT", 1, 0)
        end
        control.labelHit:SetHeight(math.max(control:GetHeight(), textHeight))
        local height = math.max(26, textHeight + 4)
        return Position(owner, top, width, height)
    end
    local function Measure(available)
        local width = math.max(1, available - 32)
        local top = 12
        top = Position(visibilityHeading, top, width, 24) + 8
        if view.visibilityExpanded then
        visibilityBody:Show()
        top = Text(visibilityHelp, top, width) + 12
        top = Checkbox(trialOwner, trial, top, width) + 8
        top = Checkbox(nativeOwner, native, top, width) + 24
        else visibilityBody:Hide(); top = top + 8 end
        top = Position(profileHeading, top, width, 24) + 8
        if view.profileExpanded then
        profileBody:Show()
        top = Text(profileHelp, top, width) + 14
        top = Position(profileOwner, top, width, 26) + 12
        profileChoice:SetWidth(math.max(1, math.min(200, width - 58)))
        top = Position(nameLabel, top, width, 18) + 4
        top = Position(profileName, top, math.min(240, width), profileName:GetHeight()) + 12
        top = UI.LayoutFlow(page, actions, 16, top, width, 8) + 12
        view.contentHeight = Text(profileStatus, top, width) + 16
        else profileBody:Hide(); view.contentHeight = top + 16 end
        return view.contentHeight
    end
    function view:Layout(width, height)
        if not frame:IsVisible() then return end
        if not width or not height then width, height = UI.GetFrameSpan(parent) end
        width, height = math.max(1, width), math.max(1, height)
        self.width, self.height = width, height
        frame:SetWidth(width); frame:SetHeight(height)
        UI.LayoutResponsiveCanvas(page, Measure, nil, width, height)
    end
    function view:Refresh()
        if not frame:IsVisible() then return end
        local store, failure = Bars.Database.Ensure()
        local available = Bars.APIs.Lifecycle.IsAvailable() and store ~= nil
        trial:SetChecked(store and store.trialBarEnabled and 1 or nil)
        native:SetChecked(not (store and store.nativeMainBarEnabled) and 1 or nil)
        UI.Settings.SetCheckboxEnabled(trial, available)
        UI.Settings.SetCheckboxEnabled(native, available)
        local nativeFailure=store and store.lastNativeFailure
        if type(nativeFailure)~="string" then nativeFailure=nil end
        if view.nativeFailure~=nativeFailure then
            view.nativeFailure=nativeFailure
            visibilityHelp:SetText("Choose BootyActionBars and the native bar independently. Both can be hidden. Assigned keys keep working."
                ..(nativeFailure and "\nLast native-bar error: "..string.sub(nativeFailure,1,2048) or ""))
        end
        local names = view.profileNames
        local profileFailure
        local revision = Bars.APIs.Profiles.GetRevision()
        if store and (view.profileRevision ~= revision or view.profileSource ~= store.layoutProfiles) then
            names, profileFailure = Bars.Services.LayoutProfiles.Names(store.layoutProfiles)
            if not names then names = {}; if profileFailure then host.Print(profileFailure) end end
            view.profileNames = names
            view.profileRevision, view.profileSource, view.profileFailure = revision, store.layoutProfiles, profileFailure
            view.selectedProfileIndex = nil
            for index = 1, 20 do
                local name, option = names[index], profileChoice.panel.options[index]
                profileChoices[index].text = name or ""
                option.choiceValue, option.choiceText = index, name or ""
                option.label:SetText(name or "")
                if name then option:Show() else option:Hide() end
                if name == view.selectedProfile then view.selectedProfileIndex = index end
            end
            if not view.selectedProfileIndex then view.selectedProfile = nil end
            profileChoice.panel:SetHeight(math.max(32, table.getn(names) * 20 + 14))
        end
        profileChoice.label:SetText(view.selectedProfile or "Choose layout")
        UI.SetButtonEnabled(profileChoice, available and table.getn(names) > 0 and not view.profileFailure)
        UI.SetButtonEnabled(profileSave, available and not view.profileFailure)
        UI.SetButtonEnabled(profileLoad, available and view.selectedProfile ~= nil and not view.profileFailure)
        UI.SetButtonEnabled(profileDelete, available and view.selectedProfile ~= nil and not view.profileFailure)
        UI.SetButtonEnabled(profileUndo, available and Bars.APIs.Profiles.HasUndo())
        profileStatus:SetText(failure or view.profileFailure or
            (Bars.APIs.Profiles.HasUndo() and "Undo load restores the layout from before the last load." or "Choose a profile to load, or enter a name to save the current layout."))
        self:Layout(self.width, self.height)
    end
    local function Cleanup()
        view.confirmationRevision = view.confirmationRevision + 1
        profileChoice.panel:Hide(); profileName:ClearFocus()
        if view.profileConfirm then view.profileConfirm:Hide() end
    end
    frame:SetScript("OnHide", Cleanup)
    function view:Show()
        if not Bars.APIs.Lifecycle.IsAvailable() then return false end
        frame:Show(); self:Refresh(); return true
    end
    function view:Hide()
        Cleanup(); frame:Hide()
    end
    frame:Hide()
    local api = {frame = frame}
    function api:Show() return view:Show() end
    function api:Hide() return view:Hide() end
    function api:Layout(first, second) return view:Layout(first, second) end
    function api:Refresh() return view:Refresh() end
    return api
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.GeneralSettings = {
    Create = General.Create,
}
