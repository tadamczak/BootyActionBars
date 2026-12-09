local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local BarSettings = {}
Bars.Modules.BarSettings = BarSettings
local Utility = Bars.Services.UtilityLayout
local Config = Bars.Services.BarConfig
local Merging = Bars.Services.BarMerging
local sliders = {{"scalePct", "Scale (%)", 25, 500}, {"columns", "Columns", 1, Config.MAX_SLOTS},
    {"spacing", "Spacing", 0, 20}, {"buttonSize", "Button size", 24, 64},
    {"iconInset", "Icon inset", 0, 8}, {"opacityPct", "Opacity (%)", 20, 100}}
local checks = {{"showTitle", "Action bar title"}, {"showHotkeys", "Hotkeys"}, {"showCounts", "Show item count"},
    {"showMacroNames", "Macro names"}, {"showEmptyButtons", "Show empty buttons"}}
local identities = {"layout", "global"}
for _, id in ipairs(Config.OrdinaryIDs) do table.insert(identities, id) end
table.insert(identities, 7); table.insert(identities, 8)
if Utility then for _, id in ipairs(Utility.Keys) do table.insert(identities, id) end end
local function IsUtility(id) return Utility and Utility.ValidID(id) end
local function Name(id)
    return id == "layout" and "Layout" or id == "global" and "Global Settings"
        or IsUtility(id) and Utility.Name(id) or Config.Name(id)
end
local function SelectListedBar()
    local view = this.barSettingsView
    local ok, failure = view:Select(this.barSelectionId)
    if not ok then view.Complete(ok, failure, true) end
    return ok, failure
end
function BarSettings.ConfigureColumnSlider(slider, apply, read)
    slider:SetScript("OnMouseDown", function() this.babDragging = true end)
    slider:SetScript("OnMouseUp", function()
        local value = this.babPending
        this.babDragging, this.babPending = nil, nil
        if value then apply(value) end
    end)
    slider.babCancelPending = function()
        slider.babDragging, slider.babPending = nil, nil
        local value = read()
        if value then UI.Settings.SynchronizeSlider(slider, value) end
    end
    slider:SetScript("OnHide", function() this.babCancelPending() end)
end
function BarSettings.Create(parent, host, owner)
    local frame = UI.CreateContainer(nil, parent); frame:SetAllPoints(parent); frame.bootyTextSizeDelta = -2
    local left, right = UI.CreateContainer(nil, frame), UI.CreateContainer(nil, frame)
    local list = UI.CreateResponsiveCanvas(left, "BootyActionBarsBarListScroll")
    local canvas = UI.CreateResponsiveCanvas(right, "BootyActionBarsBarSettingsScroll")
    local view = {frame = frame, canvas = canvas, selected = "layout", selectedBar = 2, buttons = {}, sliders = {}, checks = {}, rows = {}, sections = {}}
    local title = UI.CreateHeading(canvas, "Layout", 2, "gold")
    local description = UI.CreateComponentLabel(canvas, "", "white"); description:SetJustifyH("LEFT"); description:SetJustifyV("TOP")
    local tools, settings = UI.CreateContainer(nil, canvas), UI.CreateContainer(nil, canvas)
    local visibility, inherited
    local mergeRegion = UI.CreateContainer(nil, canvas); mergeRegion:SetHeight(52)
    local function Complete(ok, failure, skipRefresh) return owner.Complete(ok, failure, skipRefresh) end
    view.Complete = Complete
    local function Checkbox(parentFrame, caption, key, getter, setter)
        return UI.Settings.CreateCheckbox(parentFrame, 0, 0, caption, key, nil,
            {ensure = function() end, get = getter, set = function(_, value) Complete(setter(value)) end})
    end
    local function GetLayout()
        if view.selected == "global" then return Bars.APIs.Layout.GetGlobalLayout() end
        if type(view.selected) == "number" then return Bars.APIs.Layout.GetBarLayout(view.selected) end
    end
    local function IsAvailable()
        return Bars.APIs.Lifecycle.IsAvailable() and (not Merging.ValidID(view.selected) or Bars.APIs.Layout.GetMergeOwner(view.selected) == view.selected or not Bars.APIs.Layout.GetUseGroupSettings(view.selected))
    end
    local mergeChoices = {{value = "none", text = "None"}}
    for index = 3, table.getn(identities) do local id = identities[index]; table.insert(mergeChoices, {value = id, text = Name(id)}) end
    local mergeLabel, mergeChoice = UI.CreateChoiceField({parent = mergeRegion, x = 0, y = -22,
        label = "Merge with Action Bar:", initialText = "None", width = 180, height = table.getn(mergeChoices) * 22 + 14, firstY = -7,
        step = 22, buttonOffset = 0, labelValue = true, choices = mergeChoices,
        getValue = function()
            local id = view.selected
            if not Merging.ValidID(id) then return "none" end
            local primary = Bars.APIs.Layout.GetMergeOwner(id)
            return primary == id and "none" or primary
        end,
        onSelect = function(value)
            local closed, failure = view.appearance and view.appearance:Close()
            if closed == false then return Complete(false, failure) end
            if view.behaviors then
                closed, failure = view.behaviors:Close()
                if closed == false then return Complete(false, failure) end
            end
            return Complete(Bars.APIs.Layout.SetBarMerge(view.selected, value ~= "none" and value or nil))
        end, onChanged = function() view:Refresh() end})
    mergeLabel:ClearAllPoints(); mergeLabel:SetPoint("TOPLEFT", mergeRegion, "TOPLEFT", 0, 0); mergeLabel:SetHeight(16)
    view.mergeChoice, view.mergeRegion = mergeChoice, mergeRegion
    local sideLabel, sideChoice = UI.CreateChoiceField({parent = mergeRegion, x = 0, y = -76,
        label = "Merge side:", initialText = "Same grid", width = 180, height = 124, firstY = -7,
        step = 22, buttonOffset = 0, labelValue = true,
        choices = {{value = "grid", text = "Same grid"}, {value = "top", text = "Top"},
            {value = "bottom", text = "Bottom"}, {value = "left", text = "Left"}, {value = "right", text = "Right"}},
        getValue = function() return Bars.APIs.Layout.GetMergeSide(view.selected) or (Config.ValidOrdinaryID(view.selected) and "grid" or "bottom") end,
        onSelect = function(value) return Complete(Bars.APIs.Layout.SetMergeSide(view.selected, value ~= "grid" and value or nil)) end,
        onChanged = function() view:Refresh() end})
    sideLabel:ClearAllPoints(); sideLabel:SetPoint("TOPLEFT", mergeRegion, "TOPLEFT", 0, -54); sideLabel:SetHeight(16)
    view.sideChoice, view.sideLabel = sideChoice, sideLabel
    local useGroup = Checkbox(mergeRegion, "Use group settings", "useGroupSettings", function() return Bars.APIs.Layout.GetUseGroupSettings(view.selected) end,
        function(value) return Bars.APIs.Layout.SetUseGroupSettings(view.selected, value) end)
    useGroup:SetPoint("TOPLEFT", mergeRegion, "TOPLEFT", 0, -108)
    UI.AttachTooltip(useGroup, "Use group settings", "Uncheck to keep this member's own appearance. Ordinary members with independent settings keep a separate grid inside the same movable group.")
    view.useGroup = useGroup
    local function SetPreference(key, value)
        if view.selected == "global" then return Bars.APIs.Layout.SetGlobalLayout(key, value) end
        if type(view.selected) ~= "number" then return false, "Choose an action bar or Global Settings." end
        if key == "scalePct" then return Bars.APIs.Layout.SetBarScale(view.selected, value) end
        if key == "columns" then return Bars.APIs.Layout.SetBarColumns(view.selected, value) end
        if key == "spacing" then return Bars.APIs.Layout.SetBarSpacing(view.selected, value) end
        if Bars.Services.BarLayout.ValidDisplayKey(key) then return Bars.APIs.Layout.SetBarDisplay(view.selected, key, value) end
        return Bars.APIs.Layout.SetBarAppearance(view.selected, key, value)
    end
    local unlock = owner.GetUnlockControl()
    local grid = Checkbox(tools, "Show grid", "showGrid", function()
        local store = Bars.Database.Ensure(); return store and store.editorOptions.showGrid == true
    end, function(value) return Bars.APIs.Layout.SetEditorOption("showGrid", value) end)
    local anchors = Checkbox(tools, "Show anchors", "showAnchors", function()
        local store = Bars.Database.Ensure(); return store and store.editorOptions.showAnchors == true
    end, function(value) return Bars.APIs.Layout.SetEditorOption("showAnchors", value) end)
    local toolChecks = {grid, anchors}
    local toolSection = Bars.APIs.AppearanceSettings.Section(tools, "Layout editing", {Complete = Complete, Expanded = true})
    for _, check in ipairs(toolChecks) do
        local row = UI.CreateContainer(nil, tools); row:SetHeight(32)
        check:SetParent(row)
        -- Reparenting retains native anchors to the previous tools container.
        check:ClearAllPoints(); check:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.control, row.kind, row.babBaseHeight = check, "check", 32
        table.insert(toolSection.rows, row)
    end
    view.toolSection = toolSection
    UI.AttachTooltip(unlock, "Unlock", "Drag anywhere on the normal bar. Mouse actions and icon dragging are blocked until you lock it.")
    UI.AttachTooltip(grid, "Show grid", "Show a static positioning grid while unlocked.")
    UI.AttachTooltip(anchors, "Show anchors", "Move placeholders for hidden or unavailable bars without enabling their buttons.")
    local function IsShown()
        local store, id = Bars.Database.Ensure(), view.selected
        if not store or type(id) ~= "number" then return false end
        return Merging.Shown(store, id)
    end
    local show = Checkbox(mergeRegion, "Show Action Bar", "visible", IsShown, function(value)
        local id = view.selected
        if type(id) ~= "number" then return false, "Choose an action bar." end
        if id == 1 then return Bars.APIs.ActionCommands.SetMainBarShown(value) end
        if id == 7 or id == 8 then return Bars.APIs.PetStanceCommands.SetSpecialBar(id == 7 and "pet" or "stance", value) end
        return Bars.APIs.ActionCommands.SetCustomBar(id, value)
    end)
    local useGlobal = Checkbox(mergeRegion, "Use Global Settings", "useGlobalLayout", function()
        local layout = GetLayout(); return layout and layout.useGlobalLayout == true
    end, function(value)
        if type(view.selected) ~= "number" then return false, "Choose an action bar." end
        return Bars.APIs.Layout.SetUseGlobalLayout(view.selected, value)
    end)
    local reset = UI.CreateButton(mergeRegion, nil, "Reset local layout", 136, 24); UI.StyleActionButton(reset)
    reset:SetScript("OnClick", function()
        if type(view.selected) ~= "number" then return Complete(false, "Choose an action bar.") end
        return Complete(Bars.APIs.Layout.ResetBarLayout(view.selected))
    end)
    UI.AttachTooltip(reset, "Reset local layout", "Reset position and individual layout. Global choice, actions and keys are retained.")
    local copy = UI.CreateButton(mergeRegion, nil, "Copy Global Settings", 160, 24); UI.StyleActionButton(copy)
    copy:SetScript("OnClick", function() return Complete(Bars.APIs.Layout.CopyGlobalSettings(view.selected)) end)
    UI.AttachTooltip(copy, "Copy Global Settings", "Replace this bar's individual appearance with a snapshot of Global Settings. Position, visibility, actions, bindings and behaviors stay unchanged. Global following is turned off.")
    local function Row(control, kind, label)
        local row = UI.CreateContainer(nil, mergeRegion)
        row.control, row.kind, row.label, row.babBaseHeight = control, kind, label, kind == "choice" and 50 or 28
        control:SetParent(row); control:ClearAllPoints(); control:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        if label then label:ClearAllPoints(); label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0) end
        return row
    end
    view.mergeRows = {Row(mergeChoice, "choice", mergeLabel), Row(sideChoice, "choice", sideLabel)}
    visibility, inherited = Row(show, "check"), Row(useGlobal, "check")
    view.checkRows = {visibility, inherited, Row(useGroup, "check")}
    copy.bootyFlowWidth, reset.bootyFlowWidth = 160, 136
    view.actions, view.copyButton = {copy, reset}, copy
    for _, rows in ipairs({view.mergeRows, view.checkRows}) do
        rows.bootyMaxColumns = table.getn(rows)
        rows.bootyMeasureItem, rows.bootyLayoutItem = Bars.APIs.AppearanceSettings.MeasureRow, Bars.APIs.AppearanceSettings.LayoutRow
    end
    local section
    local function AddSection(value)
        value.items = {bootyMaxColumns = 3, bootyMeasureItem = Bars.APIs.AppearanceSettings.MeasureRow,
            bootyLayoutItem = Bars.APIs.AppearanceSettings.LayoutRow}
        table.insert(view.sections, value); table.insert(view.rows, value.heading)
        for _, row in ipairs(value.rows) do table.insert(view.rows, row) end
    end
    local function Section(caption)
        section = Bars.APIs.AppearanceSettings.Section(settings, caption, {Complete = Complete,
            Close = function() if view.appearance then return view.appearance:Close() end; return true end})
        AddSection(section)
    end
    for _, definition in ipairs(sliders) do
        local key, caption, minimum, maximum = definition[1], definition[2], definition[3], definition[4]
        if key == "scalePct" then Section("Appearance") end
        local row = UI.CreateContainer(nil, settings); row:SetHeight(44)
        local slider = UI.Settings.CreateSlider(row, "BootyActionBarsLayout" .. key, 0, -15, caption, key, minimum, maximum, nil,
            {ensure = function() end, get = function() local layout = GetLayout(); return layout and layout[key] or minimum end,
                set = function(_, value)
                    local control = view.sliders[key]
                    if control and control.babDragging then control.babPending = value
                    else Complete(SetPreference(key, value)) end
                end})
        row.control, row.key, row.kind, row.babBaseHeight = slider, key, "slider", 44
        table.insert(section.rows, row); table.insert(view.rows, row); view.sliders[key] = slider
        do
            BarSettings.ConfigureColumnSlider(slider, function(value)
                local ok, failure = SetPreference(key, value); Complete(ok, failure, ok == true)
            end,
                function() local layout = GetLayout(); return layout and layout[key] end)
        end
    end
    local appearance = Bars.APIs.AppearanceSettings.Create(settings, {
        GetLayout = GetLayout, GetSelection = function() return view.selected end,
        SetPreference = SetPreference, Complete = Complete, IsAvailable = IsAvailable,
        ApplyGameDefaults = function() return Bars.APIs.Layout.ApplyGameButtonDefaults(view.selected) end,
        SetColor = function(id, group, rgba)
            if id == "global" then return Bars.APIs.Layout.SetGlobalColor(group, rgba) end
            return Bars.APIs.Layout.SetBarColor(id, group, rgba)
        end,
    })
    AddSection(appearance.sections[1])
    Section("Labels and slots")
    for _, definition in ipairs(checks) do
        local key, caption = definition[1], definition[2]
        local row = UI.CreateContainer(nil, settings); row:SetHeight(32)
        local check = Checkbox(row, caption, key, function() local layout = GetLayout(); return layout and layout[key] == true end,
            function(value) return SetPreference(key, value) end)
        row.control, row.key, row.kind, row.babBaseHeight = check, key, "check", 32
        table.insert(section.rows, row); table.insert(view.rows, row); view.checks[key] = check
    end
    for index = 2, table.getn(appearance.sections) do AddSection(appearance.sections[index]) end
    view.appearance = appearance
    local behaviors = Bars.APIs.BehaviorSettings.Create(canvas, {
        GetSelection = function() return view.selected end, Complete = Complete,
        IsAvailable = function() return Bars.APIs.Lifecycle.IsAvailable() and Bars.APIs.Layout.GetMergeOwner(view.selected) == view.selected end,
        Prepare = function() return appearance:Close() end,
    })
    view.behaviors = behaviors
    local utility = Utility and Bars.APIs.UtilitySettings.Create(canvas, {GetSelection = function() return view.selected end, Complete = Complete})
    view.utility, view.utilitySettings = utility, utility
    for _, id in ipairs(identities) do
        local button = UI.CreateSelectionButton(list, nil, Name(id), 124, 26); UI.SetButtonLabelInsets(button, 8, 4)
        button.barSettingsView, button.barSelectionId = view, id
        button:SetScript("OnClick", SelectListedBar); view.buttons[id] = button
    end
    local function MeasureList(width)
        local columns = view.compact and 2 or 1
        local columnWidth = math.max(1, (width - (columns - 1) * 4) / columns)
        for index, id in ipairs(identities) do
            local button = view.buttons[id]; button:SetWidth(math.max(1, columnWidth - 4))
            button.label:SetText(Name(id))
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", list, "TOPLEFT", math.mod(index - 1, columns) * (columnWidth + 4), -math.floor((index - 1) / columns) * 30)
        end
        return math.ceil(table.getn(identities) / columns) * 30
    end
    local function Place(region, width, top)
        region:ClearAllPoints(); region:SetPoint("TOPLEFT", canvas, "TOPLEFT", 12, -top); region:SetWidth(width)
        return top + region:GetHeight()
    end
    local function MeasureCheckbox(control, width)
        local labelWidth = math.max(1, width - control:GetWidth() - 7)
        control.label:SetWidth(labelWidth)
        local labelHeight = UI.MeasureTextHeight(control.label, labelWidth)
        control.label:SetHeight(labelHeight); control.label:ClearAllPoints()
        if labelHeight > control:GetHeight() then control.label:SetPoint("TOPLEFT", control, "TOPRIGHT", 6, 0)
        else control.label:SetPoint("LEFT", control, "RIGHT", 6, 0) end
        if control.labelHit then
            control.labelHit:SetWidth(labelWidth + 5); control.labelHit:SetHeight(math.max(control:GetHeight(), labelHeight))
            control.labelHit:ClearAllPoints()
            if labelHeight > control:GetHeight() then control.labelHit:SetPoint("TOPLEFT", control, "TOPRIGHT", 1, 0)
            else control.labelHit:SetPoint("LEFT", control, "RIGHT", 1, 0) end
        end
        return math.max(32, labelHeight + 4)
    end
    local function Measure(width)
        local usable = math.max(1, width - 24)
        title:SetHeight(24); title:SetJustifyH("LEFT"); Place(title, usable, 8)
        description:SetWidth(usable)
        description:SetHeight(UI.MeasureTextHeight(description, usable)); local top = Place(description, usable, 40) + 16
        if view.selected == "layout" then
            local height = Bars.APIs.AppearanceSettings.LayoutSection(toolSection, tools, 0, usable)
            tools:SetHeight(height); return Place(tools, usable, top) + 12
        end
        if mergeRegion:IsShown() then
            local height = UI.Settings.LayoutGrid(mergeRegion, view.mergeRows, 0, 0, usable, 0)
            height = height + UI.Settings.LayoutGrid(mergeRegion, view.checkRows, 0, -height, usable, 0)
            height = UI.LayoutFlow(mergeRegion, view.actions, 0, height + 4, usable, 8)
            mergeRegion:SetHeight(height); top = Place(mergeRegion, usable, top) + 8
        end
        if IsUtility(view.selected) then
            if utility.frame:IsShown() then utility:Layout(usable); top = Place(utility.frame, usable, top) + 8 end
            return top + 12
        end
        if behaviors.frame:IsShown() then behaviors:Measure(usable); top = Place(behaviors.frame, usable, top) + 8 end
        if settings:IsShown() then
            local content = 0
            for _, group in ipairs(view.sections) do
                content = Bars.APIs.AppearanceSettings.LayoutSection(group, settings, content, usable)
            end
            settings:SetHeight(content); top = Place(settings, usable, top) + 8
        end
        return top + 12
    end
    function view:Layout(width, height)
        if not frame:IsVisible() then return end
        view.compact = width < 300
        local listWidth = view.compact and math.max(1, width - 16) or width < 440 and 120 or 152
        local listHeight = view.compact and math.min(92, math.max(32, height / 3)) or math.max(1, height - 16)
        left:ClearAllPoints(); left:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -8); left:SetWidth(listWidth); left:SetHeight(listHeight)
        right:ClearAllPoints()
        local rightWidth, rightHeight
        if view.compact then
            right:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(listHeight + 16))
            rightWidth, rightHeight = width, math.max(1, height - listHeight - 16)
        else
            right:SetPoint("TOPLEFT", frame, "TOPLEFT", listWidth + 20, 0)
            rightWidth, rightHeight = math.max(1, width - listWidth - 28), height
        end
        right:SetWidth(rightWidth); right:SetHeight(rightHeight)
        UI.LayoutResponsiveCanvas(list, MeasureList, nil, listWidth, listHeight)
        UI.LayoutResponsiveCanvas(canvas, Measure, nil, rightWidth, rightHeight)
    end
    function view:Select(id)
        if not self.buttons[id] then return false, "Choose a listed bar or Layout/Global." end
        for _, control in pairs(self.sliders) do control.babCancelPending() end
        if utility then utility:CancelPending() end
        local closed, failure = appearance:Close(); if not closed then return false, failure end
        closed, failure = behaviors:Close(); if not closed then return false, failure end
        mergeChoice.panel:Hide(); sideChoice.panel:Hide()
        self.selected = id; if type(id) == "number" then view.selectedBar = id end
        self:Refresh(); return true
    end
    function view:Refresh(skipLayout)
        if not frame:IsVisible() then return end
        local id, store = self.selected, Bars.Database.Ensure()
        local isLayout, isGlobal, isUtility = id == "layout", id == "global", IsUtility(id)
        local merged = Merging.ValidID(id) and Bars.APIs.Layout.GetMergeOwner(id) ~= id
        for key, button in pairs(self.buttons) do UI.StyleWarmListRow(button, key == id) end
        title:SetText(Name(id))
        description:SetText(isLayout and "Unlock to position bars. Show anchors also reveals hidden bars."
            or isGlobal and "Shared appearance for bars using Global Settings. Each bar keeps its own position."
            or merged and "Part of " .. Name(Bars.APIs.Layout.GetMergeOwner(id)) .. ". The primary bar controls movement and visibility. Uncheck Use group settings to customize this member."
            or isUtility and "Native controls keep their original actions. Show controls visibility of this bar and its merged members."
            or id == 1 and "Main's page and form fallback is configured in Behaviors below. Custom rules take priority. Show Main Action Bar controls visibility of Main and all its merged members."
            or (id == 7 or id == 8) and "Available pet or form actions appear here. Show controls this bar and its merged members. Layout / Show anchors also positions an absent bar."
            or Config.ValidOrdinaryID(id) and Config.Page(id) > 6 and "These fixed slots are shared with class forms and stealth. Changing an action here also changes that form's action."
            or "Actions use fixed slots. Show controls this bar and its merged members. Hiding preserves settings, actions and keys.")
        if isLayout then tools:Show() else tools:Hide() end
        behaviors:Refresh()
        if Merging.ValidID(id) then
            mergeRegion:Show()
            local primary = Bars.APIs.Layout.GetMergeOwner(id)
            mergeChoice.label:SetText(primary == id and "None" or Name(primary))
            UI.SetButtonEnabled(mergeChoice, Bars.APIs.Lifecycle.IsAvailable())
            self.sideChoice:Show(); self.sideLabel:Show(); useGroup:Show()
            local selectedSide = Bars.APIs.Layout.GetMergeSide(id) or (Config.ValidOrdinaryID(id) and "grid" or "bottom")
            self.sideChoice.label:SetText(selectedSide == "grid" and "Same grid" or selectedSide == "top" and "Top" or selectedSide == "left" and "Left" or selectedSide == "right" and "Right" or "Bottom")
            UI.SetButtonEnabled(self.sideChoice, Bars.APIs.Lifecycle.IsAvailable() and merged)
            UI.SetButtonEnabled(self.sideChoice.panel.options[1], Config.ValidOrdinaryID(id))
            useGroup:SetChecked(Bars.APIs.Layout.GetUseGroupSettings(id) and 1 or nil)
            UI.Settings.SetCheckboxEnabled(useGroup, Bars.APIs.Lifecycle.IsAvailable() and merged)
            for index, option in ipairs(mergeChoice.panel.options) do
                local value = mergeChoices[index].value
                UI.SetButtonEnabled(option, value == "none" or value ~= id and Bars.APIs.Layout.GetMergeOwner(value) == value)
            end
        else mergeRegion:Hide(); mergeChoice.panel:Hide(); self.sideChoice.panel:Hide() end
        if not isLayout and not isGlobal and not isUtility then visibility:Show(); inherited:Show(); reset:Show()
        else visibility:Hide(); inherited:Hide(); reset:Hide() end
        if not isLayout and not isGlobal and not isUtility then self.copyButton:Show() else self.copyButton:Hide() end
        if utility then if isUtility then utility:Refresh() else utility:Hide() end end
        local layout = GetLayout()
        if layout and (isGlobal or not layout.useGlobalLayout) then settings:Show() else settings:Hide() end
        if layout then
            appearance:Refresh(layout)
            for key, slider in pairs(self.sliders) do
                if key == "columns" then
                    local maximum = isGlobal and Config.MAX_SLOTS or Bars.APIs.Layout.GetMergeCount(id)
                    local syncing = slider.bootySynchronizing; slider.bootySynchronizing = true
                    slider:SetMinMaxValues(1, maximum); slider.bootySynchronizing = syncing
                    getglobal(slider:GetName() .. "High"):SetText(tostring(maximum))
                end
                UI.Settings.SynchronizeSlider(slider, layout[key]); UI.Settings.SetSliderEnabled(slider, IsAvailable())
            end
            for key, check in pairs(self.checks) do
                local relevant = isGlobal or Config.ValidOrdinaryID(id) or key ~= "showCounts" and key ~= "showMacroNames"
                if relevant then check:GetParent():Show() else check:GetParent():Hide() end
                check:SetChecked(layout[key] and 1 or nil); UI.Settings.SetCheckboxEnabled(check, IsAvailable())
            end
            useGlobal:SetChecked(layout.useGlobalLayout and 1 or nil)
        end
        if type(id) == "number" then
            show.label:SetText("Show " .. Name(id))
            show:SetChecked(IsShown() and 1 or nil)
        end
        unlock:SetChecked(Bars.APIs.Layout.IsLayoutUnlocked() and 1 or nil)
        grid:SetChecked(store and store.editorOptions.showGrid and 1 or nil); anchors:SetChecked(store and store.editorOptions.showAnchors and 1 or nil)
        UI.Settings.SetCheckboxEnabled(unlock, Bars.APIs.Layout.IsLayoutUnlocked() or Bars.APIs.Lifecycle.IsAvailable() and Bars.APIs.Engine.IsActive() == true)
        UI.Settings.SetCheckboxEnabled(grid, store ~= nil); UI.Settings.SetCheckboxEnabled(anchors, store ~= nil)
        UI.Settings.SetCheckboxEnabled(show, IsAvailable() and not merged); UI.Settings.SetCheckboxEnabled(useGlobal, IsAvailable())
        UI.SetButtonEnabled(reset, IsAvailable())
        UI.SetButtonEnabled(self.copyButton, IsAvailable())
        if not skipLayout then owner.RequestResize() end
    end
    function view:Show() frame:Show(); self:Refresh(); return true end
    function view:Hide()
        mergeChoice.panel:Hide(); sideChoice.panel:Hide()
        local ok, failure = appearance:Close()
        local closed, reason = behaviors:Close()
        if not closed then ok, failure = false, failure and failure .. "; " .. tostring(reason) or reason end
        frame:Hide(); return ok, failure
    end
    frame:SetScript("OnHide", function()
        mergeChoice.panel:Hide(); sideChoice.panel:Hide()
        local ok, failure = appearance:Close()
        local closed, reason = behaviors:Close()
        if not closed then ok, failure = false, failure and failure .. "; " .. tostring(reason) or reason end
        if not ok then error(failure) end
    end)
    view.barButtons, view.showBarCheckbox, view.useGlobalCheckbox = view.buttons, show, useGlobal
    view.editCheckbox, view.showGridCheckbox, view.showAnchorsCheckbox = unlock, grid, anchors
    view.scaleSlider, view.columnsSlider, view.spacingSlider = view.sliders.scalePct, view.sliders.columns, view.sliders.spacing
    view.titleCheckbox, view.hotkeysCheckbox, view.countsCheckbox = view.checks.showTitle, view.checks.showHotkeys, view.checks.showCounts
    view.macroNamesCheckbox, view.emptyButtonsCheckbox = view.checks.showMacroNames, view.checks.showEmptyButtons
    view.appearanceSliders, view.resetLayoutButton = view.sliders, reset
    view.visualSliders, view.visualCheckboxes = appearance.sliders, appearance.checks
    view.mergeChoice = mergeChoice
    view.useGroupCheckbox = useGroup
    view.colorControls, view.visualChoices = appearance.colors, appearance.choices
    view.visibility, view.inherited, view.settings, view.description = visibility, inherited, settings, description
    local api = {frame = frame}
    function api:Show() return view:Show() end
    function api:Hide() return view:Hide() end
    function api:Layout(first, second) return view:Layout(first, second) end
    function api:Refresh(value) return view:Refresh(value) end
    function api:Select(value) return view:Select(value) end
    frame:Hide(); return api
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.BarSettings = {
    ConfigureColumnSlider = BarSettings.ConfigureColumnSlider,
    Create = BarSettings.Create,
}
