local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local Appearance = {}
Bars.Modules.AppearanceSettings = Appearance

local function NaturalWidth(label)
    local text = label:GetText()
    local font, size, flags = label:GetFont()
    if label.babMeasureText == text and label.babMeasureFont == font and label.babMeasureSize == size
        and label.babMeasureFlags == flags and label.babMeasureWidth then return label.babMeasureWidth end
    local previousWidth = label:GetWidth()
    label:SetWidth(0)
    local width = math.max(1, math.ceil(label:GetStringWidth()) + 2)
    label:SetWidth(previousWidth)
    label.babMeasureText, label.babMeasureFont, label.babMeasureSize, label.babMeasureFlags = text, font, size, flags
    label.babMeasureWidth = width
    return width
end
local function SliderWidth(row)
    local control, name = row.control, row.control:GetName()
    local label, low, high = getglobal(name .. "Text"), getglobal(name .. "Low"), getglobal(name .. "High")
    local font, size, flags = label:GetFont()
    local minimum, maximum = low:GetText(), high:GetText()
    if row.babSliderFont == font and row.babSliderSize == size and row.babSliderFlags == flags
        and row.babSliderMinimum == minimum and row.babSliderMaximum == maximum and row.babSliderWidth then return row.babSliderWidth end
    local current = label:GetText()
    label:SetText(control.settingLabel .. ": " .. minimum); local width = NaturalWidth(label)
    label:SetText(control.settingLabel .. ": " .. maximum); width = math.max(width, NaturalWidth(label))
    label:SetText(current)
    width = math.max(170, width + 8, NaturalWidth(low) + NaturalWidth(high) + 32)
    row.babSliderFont, row.babSliderSize, row.babSliderFlags = font, size, flags
    row.babSliderMinimum, row.babSliderMaximum, row.babSliderWidth = minimum, maximum, width
    return width
end
function Appearance.MeasureRow(row)
    local control = row.control
    if row.kind == "slider" then return SliderWidth(row) end
    if row.kind == "button" then return NaturalWidth(control.label)+28 end
    if row.kind == "choice" then
        local width = NaturalWidth(control.label) + 30
        for _, option in ipairs(control.panel.options) do width = math.max(width, NaturalWidth(option.label) + 30) end
        row.babChoiceWidth = width
        return math.max(width, NaturalWidth(row.label))
    end
    return (row.kind == "color" and 26 or control:GetWidth() + 7) + NaturalWidth(control.label)
end
local function LabelHeight(label, width, minimum)
    width = math.max(1, width)
    minimum = minimum or 0
    local text = label:GetText()
    local font, size, flags = label:GetFont()
    if label.babHeightText == text and label.babHeightFont == font and label.babHeightSize == size
        and label.babHeightFlags == flags and label.babHeightWidth == width and label.babHeightMinimum == minimum
        and label.babHeight then return label.babHeight end
    label:SetWidth(width); label:SetJustifyH("LEFT")
    local height = math.max(minimum, UI.MeasureTextHeight(label, width))
    label:SetHeight(height)
    label.babHeightText, label.babHeightFont, label.babHeightSize, label.babHeightFlags = text, font, size, flags
    label.babHeightWidth, label.babHeightMinimum, label.babHeight = width, minimum, height
    return height
end
function Appearance.LayoutRow(row, parent, x, y, width)
    local control, height = row.control, row.babBaseHeight
    row:ClearAllPoints(); row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); row:SetWidth(width)
    if row.kind == "button" then
        control:ClearAllPoints();control:SetPoint("TOPLEFT",row,"TOPLEFT",0,0);control:SetWidth(math.min(width,NaturalWidth(control.label)+28));UI.ReflowControlText(control)
    elseif row.kind == "slider" then
        local name = control:GetName()
        local label, low, high = getglobal(name .. "Text"), getglobal(name .. "Low"), getglobal(name .. "High")
        local titleHeight = LabelHeight(label, width, 14)
        control:ClearAllPoints(); control:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -(titleHeight + 1)); control:SetWidth(width)
        label:ClearAllPoints(); label:SetPoint("BOTTOMLEFT", control, "TOPLEFT", 0, 1)
        local lowHeight = LabelHeight(low, NaturalWidth(low))
        local highHeight = LabelHeight(high, NaturalWidth(high))
        height = math.max(height, titleHeight + 1 + control:GetHeight() + math.max(lowHeight, highHeight) + 1)
    elseif row.kind == "choice" then
        local labelHeight = LabelHeight(row.label, width, 14)
        local choiceWidth = math.min(width, row.babChoiceWidth)
        control:ClearAllPoints(); control:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -(labelHeight + 4)); control:SetWidth(choiceWidth)
        UI.ReflowControlText(control)
        control.panel:SetWidth(choiceWidth)
        for _, option in ipairs(control.panel.options) do
            option:SetWidth(math.max(1, choiceWidth - 14)); option.label:SetWidth(math.max(1, choiceWidth - 30))
        end
        height = math.max(height, labelHeight + 4 + control:GetHeight() + 4)
    else
        local color = row.kind == "color"
        local inset = color and 26 or control:GetWidth() + 7
        local labelHeight = LabelHeight(control.label, width - inset)
        control.label:ClearAllPoints()
        if color then
            control:SetWidth(width)
            if labelHeight > control:GetHeight() then control.label:SetPoint("TOPLEFT", control, "TOPLEFT", 26, 0)
            else control.label:SetPoint("LEFT", control.swatchBorder, "RIGHT", 6, 0) end
        elseif labelHeight > control:GetHeight() then control.label:SetPoint("TOPLEFT", control, "TOPRIGHT", 6, 0)
        else control.label:SetPoint("LEFT", control, "RIGHT", 6, 0) end
        if control.labelHit then
            control.labelHit:SetWidth(math.max(1, width - control:GetWidth() - 2)); control.labelHit:SetHeight(math.max(control:GetHeight(), labelHeight))
            control.labelHit:ClearAllPoints()
            if labelHeight > control:GetHeight() then control.labelHit:SetPoint("TOPLEFT", control, "TOPRIGHT", 1, 0)
            else control.labelHit:SetPoint("LEFT", control, "RIGHT", 1, 0) end
        end
        height = math.max(height, labelHeight + 4)
    end
    row:SetHeight(height)
    return height
end

local sectionIcons = {Geometry = "settings", Appearance = "settings", Decoration = "groups", ["Labels and slots"] = "list",
    ["Range colors"] = "health", Hover = "settings", ["Button appearance"] = "settings", Click = "settings", Cooldown = "analyze", Behaviors = "list", Text = "list"}
local controlKinds = {"check", "choice", "color", "slider"}
function Appearance.StyleAccordion(control)
    -- Preserve the project ornament at its native vertical resolution: halving
    -- the16px asset mixes its gold stroke with the neighbouring dark shadow.
    local refresh = control.RefreshRule
    control.RefreshRule = function(self)
        if refresh then refresh(self) end
        self.rule:SetHeight(16); self.rule:SetAlpha(1); UI.SetTextureTint(self.rule, 1,1,1,1)
        if self.ruleCap then self.ruleCap:SetAlpha(1); UI.SetTextureTint(self.ruleCap, 1,1,1,1) end
    end
    control:RefreshRule()
end
local function MeasureBlock(block)
    local width = 1
    for _, row in ipairs(block.rows) do if row:IsShown() then width = math.max(width,Appearance.MeasureRow(row)) end end
    return width
end
local function LayoutBlock(block,parent,x,y,width)
    block:ClearAllPoints(); block:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); block:SetWidth(width)
    local top = 0
    for _,row in ipairs(block.rows) do
        if row:IsShown() then
            if row:GetParent() ~= block then row:SetParent(block) end
            top = top + Appearance.LayoutRow(row,block,0,-top,width) + 4
        end
    end
    block:SetHeight(top+8); return top+8
end
local function LayoutBlocks(group,body,width)
    group.blocks = group.blocks or {}
    local items = group.blockItems or {}; group.blockItems = items; group.scratch = items
    while table.getn(items)>0 do table.remove(items) end
    for _, block in pairs(group.blocks) do while table.getn(block.rows)>0 do table.remove(block.rows) end; block.babUsed=nil end
    local previous
    for _,row in ipairs(group.rows) do
        if row:IsShown() then
            local key = row.babBlock or "main"
            local block = group.blocks[key]
            if not block then block=UI.CreateContainer(nil,body); block.rows={}; group.blocks[key]=block end
            block.babUsed=true; block:Show(); table.insert(block.rows,row)
            if previous ~= key then table.insert(items,block); previous=key end
        end
    end
    for _,block in pairs(group.blocks) do if not block.babUsed then block:Hide() end end
    items.bootyMaxColumns=group.caption == "Text" and 4 or 3; items.bootyMeasureItem,items.bootyLayoutItem=MeasureBlock,LayoutBlock
    return UI.Settings.LayoutGrid(body,items,0,0,width,0)
end
function Appearance.Section(parent, caption, context)
    local row = UI.CreateContainer(nil, parent); row:SetHeight(24)
    row.kind = "heading"
    row.control = UI.Settings.CreateSectionAccordion(row, caption, 0, 0, 3, sectionIcons[caption] or "settings")
    local expanded = context.Expanded == true
    Appearance.StyleAccordion(row.control)
    row.control:SetExpanded(expanded); row.control.label:SetText((expanded and "-  " or "+  ") .. caption)
    local group = {caption = caption, heading = row, rows = {}, expanded = expanded, content = UI.CreateContainer(nil, parent), scratch = {}}
    row.control:SetScript("OnClick", function()
        if context.Close then local ok, reason = context.Close(); if ok == false then return context.Complete(false, reason) end end
        group.expanded = not group.expanded
        row.control:SetExpanded(group.expanded); row.control.label:SetText((group.expanded and "-  " or "+  ") .. caption)
        return context.Complete(true)
    end)
    return group
end
function Appearance.LayoutSection(group, parent, top, width)
    local heading, body = group.heading, group.content
    heading:ClearAllPoints(); heading:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -top); heading:SetWidth(width)
    heading.control:SetWidth(width)
    top = top + heading:GetHeight()
    if not group.expanded then body:Hide(); return top + 6 end
    top = top + 16
    width = math.max(1,width-12)
    body:Show(); body:ClearAllPoints(); body:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -top); body:SetWidth(width)
    if group.caption == "Decoration" or group.caption == "Hover" or group.caption == "Click" or group.caption == "Text" then
        local height=LayoutBlocks(group,body,width); body:SetHeight(height); return top+height+8
    end
    local offset, lastBlock, rows = 0, nil, group.scratch
    local blockRows = group.blockRows or {}; group.blockRows = blockRows
    rows.bootyMaxColumns = group.caption == "Labels and slots" and 5 or group.caption == "Button appearance" and 2 or 3; rows.bootyMeasureItem, rows.bootyLayoutItem = Appearance.MeasureRow, Appearance.LayoutRow
    while table.getn(rows) > 0 do table.remove(rows) end
    while table.getn(blockRows) > 0 do table.remove(blockRows) end
    local function Flush()
        for _, kind in ipairs(controlKinds) do
            for _, row in ipairs(blockRows) do if row.kind == kind then table.insert(rows, row) end end
            if table.getn(rows) > 0 then offset = offset + UI.Settings.LayoutGrid(body, rows, 0, -offset, width, 0) end
            while table.getn(rows) > 0 do table.remove(rows) end
        end
        while table.getn(blockRows) > 0 do table.remove(blockRows) end
    end
    for _, row in ipairs(group.rows) do
        if row:IsShown() then
            if row.babBlock ~= lastBlock then Flush(); if offset > 0 then offset = offset + 8 end end
            if row:GetParent() ~= body then row:SetParent(body) end
            table.insert(blockRows, row); lastBlock = row.babBlock
        end
    end
    Flush(); body:SetHeight(offset)
    return top + offset + 8
end
function Appearance.Create(parent, context)
    local view = {rows = {}, sections = {}, sliders = {}, checks = {}, choices = {}, colors = {}}
    local section, block, dependency
    local function Complete(ok, failure) return context.Complete(ok, failure) end
    local function Row(height)
        local row = UI.CreateContainer(nil, parent); row:SetHeight(height)
        row.babBaseHeight = height
        row.babBlock, row.babVisibleWhen = block, dependency
        row.bootyTextSizeDelta = math.min(-2, UI.GetTextSizeDelta(parent))
        table.insert(view.rows, row)
        if section then table.insert(section.rows, row) end
        return row
    end
    local function Section(text)
        block, dependency = nil, nil
        section = Appearance.Section(parent, text, {Complete = Complete, Close = function() return view:Close() end})
        table.insert(view.sections, section)
    end
    local function Slider(key, caption, low, high, getter, setter)
        local row = Row(44)
        local control = UI.Settings.CreateSlider(row, (context.ControlPrefix or "BootyActionBarsAppearance") .. key, 0, -15,
            caption, key, low, high, nil, {ensure = function() end,
                get = getter or function() local layout = context.GetLayout(); return layout and layout[key] or low end,
                set = function(_, value)
                    local control = view.sliders[key]
                    if control and control.babDragging then control.babPending = value
                    else Complete((setter or function(item) return context.SetPreference(key, item) end)(value)) end
                end})
        row.kind, row.control, row.key = "slider", control, key
        view.sliders[key] = control
        Bars.APIs.BarSettings.ConfigureColumnSlider(control, function(value)
            local ok, failure = (setter or function(item) return context.SetPreference(key, item) end)(value)
            Complete(ok, failure, ok == true)
        end, getter or function() local layout = context.GetLayout(); return layout and layout[key] or low end)
        return control
    end
    local function Checkbox(key, caption)
        local row = Row(32)
        local control = UI.Settings.CreateCheckbox(row, 0, 0, caption, key, nil,
            {ensure = function() end, get = function() local layout = context.GetLayout(); return layout and layout[key] == true end,
                set = function(_, value)
                    local closed, failure = view:Close()
                    if not closed then return Complete(false,failure) end
                    Complete(context.SetPreference(key, value))
                end})
        row.kind, row.control, row.key = "check", control, key; view.checks[key] = control
        return control
    end
    local function Choice(key, caption, options)
        local row = Row(46)
        local label = UI.CreateComponentLabel(row, caption, "white")
        label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0); label:SetHeight(14)
        local _, control = UI.CreateChoiceField({parent = row, x = 0, y = -18, label = "", initialText = options[1].text,
            width = 180, height = table.getn(options) * 22 + 14, firstY = -7, step = 22, buttonOffset = 0,
            labelValue = true, choices = options, getValue = function()
                local layout = context.GetLayout();local value=layout and layout[key]
                if key=="gryphons" and (value=="left" or value=="right") then return "both" end
                return value
            end,
            onSelect = function(value) Complete(context.SetPreference(key, value)) end,
            onChanged = function() view:Refresh(context.GetLayout()) end})
        row.kind, row.control, row.key, row.label = "choice", control, key, label
        view.choices[key] = {control = control, options = options}
        if key == "cooldownEffectMode" then
            UI.AttachTooltip(control, "Cooldown indicator", "Game default uses the client animation with adjustable opacity; a custom color uses the bounded circular texture. Circle and Top to bottom also use the configured color.")
        elseif key == "titleFont" or key == "hotkeyFont" or key == "countFont" or key == "macroFont" or key == "cooldownFont" then
            UI.AttachTooltip(control, caption, "Game default uses Arial for hotkeys/counts and Friz Quadrata for macro/cooldown text. Original font restores the inherited face. These options can use the same font file and look identical; size is controlled separately.")
        end
    end
    local function LayoutFor(id)
        if id == "global" then return Bars.APIs.Layout.GetGlobalLayout() end
        return Bars.APIs.Layout.GetBarLayout(id)
    end
    local function Owns(entry)
        return view.picker == entry and ColorPickerFrame
            and ColorPickerFrame.func == entry.func and ColorPickerFrame.cancelFunc == entry.cancel
    end
    local function Run(callback)
        local previousThis, previousEvent, previousArg = this, event, arg1
        local ok, failure = pcall(callback)
        this, event, arg1 = previousThis, previousEvent, previousArg
        if not ok then Complete(false, tostring(failure)) end
        return ok, failure
    end
    function view:Close()
        for _, control in pairs(self.sliders) do control.babCancelPending() end
        local entry, ok, failure = self.picker, true, nil
        if entry and Owns(entry) and ColorPickerFrame:IsShown() then
            ok, failure = Run(entry.cancel); ColorPickerFrame:Hide()
        end
        if entry then entry.active = false end
        self.picker = nil
        for _, choice in pairs(self.choices) do choice.control.panel:Hide() end
        return ok, failure
    end
    local function Color(group, caption)
        local row = Row(26)
        local control
        control = UI.Settings.CreateColor(row, 0, 0, caption, group, function()
            view:Refresh(context.GetLayout())
        end, {ensure = function() end,
            get = function()
                local layout = context.GetLayout()
                return {layout and layout[group .. "R"] or 1, layout and layout[group .. "G"] or 1, layout and layout[group .. "B"] or 1}
            end,
            set = function(_, rgb)
                local entry = view.picker
                -- Native SetColorRGB may deliver OnColorSelect while opening.
                -- Initializing the shared picker is a read, not a layout edit.
                if entry and entry.active and entry.opening then return true end
                if not entry or not entry.active or not Owns(entry) then
                    return Complete(false, "Color picker ownership changed. Open the color again.")
                end
                local layout, failure = LayoutFor(entry.id)
                if not layout then return Complete(false, failure) end
                local store = BootyActionBarsDB
                if store ~= entry.store or store.barLayouts ~= entry.layouts or store.globalLayout ~= entry.global
                    or type(entry.id) == "number" and store.barLayouts[entry.id] ~= entry.record
                    or layout[group .. "R"] ~= entry.red or layout[group .. "G"] ~= entry.green
                    or layout[group .. "B"] ~= entry.blue or layout[group .. "A"] ~= entry.alpha then
                    entry.active = false
                    return Complete(false, "Color settings ownership changed. Open the color again.")
                end
                local ok, reason = context.SetColor(entry.id, group, {rgb[1], rgb[2], rgb[3], entry.alpha})
                if ok and BootyActionBarsDB == entry.store then
                    entry.layouts, entry.global = store.barLayouts, store.globalLayout
                    entry.record = type(entry.id) == "number" and store.barLayouts[entry.id] or nil
                    entry.red, entry.green, entry.blue = rgb[1], rgb[2], rgb[3]
                end
                return Complete(ok, reason)
            end})
        row.kind, row.control = "color", control; view.colors[group] = control
        local click = control:GetScript("OnClick")
        control:SetScript("OnClick", function()
            local closed = view:Close(); if not closed then return end
            local entry = {id = context.GetSelection(), active = true, opening = true}
            local layout, failure = LayoutFor(entry.id)
            if not layout then Complete(false, failure); return end
            entry.store = BootyActionBarsDB
            entry.layouts, entry.global = entry.store.barLayouts, entry.store.globalLayout
            entry.record = type(entry.id) == "number" and entry.layouts[entry.id] or nil
            entry.red, entry.green, entry.blue, entry.alpha = layout[group .. "R"], layout[group .. "G"], layout[group .. "B"], layout[group .. "A"]
            view.picker = entry
            local ok = Run(click)
            if not ok then entry.active = false; view.picker = nil; return end
            local nativeFunc, nativeCancel = ColorPickerFrame.func, ColorPickerFrame.cancelFunc
            entry.func = function() if entry.active and Owns(entry) then return nativeFunc() end end
            entry.cancel = function() if entry.active and Owns(entry) then return nativeCancel() end end
            ColorPickerFrame.func, ColorPickerFrame.cancelFunc = entry.func, entry.cancel
            entry.opening = false
        end)
        local alphaKey = group .. "A"
        Slider(alphaKey, caption .. " opacity (%)", 0, 100, function()
            local layout = context.GetLayout(); return math.floor((layout and layout[alphaKey] or 1) * 100 + 0.5)
        end, function(percent)
            local layout = context.GetLayout(); if not layout then return false, "Choose a bar or Global." end
            return context.SetColor(context.GetSelection(), group, {layout[group .. "R"], layout[group .. "G"], layout[group .. "B"], percent / 100})
        end)
    end
    Section("Decoration")
    block = "background"
    Checkbox("nativeBackground", "Show bar background")
    Choice("barBackgroundTexture", "Bar background texture", Bars.Services.BarLayout.BackgroundChoices)
    local textureScale = Slider("nativeTextureScalePct", "Background scale (%)", 25, 500)
    UI.AttachTooltip(textureScale, "Background scale (%)", "Scale the native stone tiles. Image backgrounds stretch across the bar.")
    block = "nativeBorder"
    Checkbox("nativeBorder", "Show bar border")
    Choice("barBorderTexture", "Bar border texture", UI.ExtractedTextures.actionChoices)
    Slider("nativeBorderScalePct", "Border scale (%)", 25, 500)
    block = "nativeButtons"
    local nativeBackground = Checkbox("nativeSlotArtwork", "Show button texture")
    Choice("buttonBackgroundTexture", "Button background texture", Bars.Services.BarLayout.BackgroundChoices)
    UI.AttachTooltip(nativeBackground, "Button background texture", "Show the selected slot artwork independently from the bar background, behind occupied and empty buttons.")
    Slider("nativeButtonScalePct", "Button texture scale (%)", 25, 500)
    Section("Side ornaments")
    block = "gryphons"
    Choice("gryphons", "Side ornament", Bars.Services.BarConfig.Ornaments.sideChoices)
    Checkbox("sideOrnamentLeft", "Left")
    Checkbox("sideOrnamentRight", "Right")
    Slider("gryphonScalePct", "Side ornament scale (%)", 25, 500)
    block = "leftGryphon"
    Slider("gryphonLeftX", "Left ornament horizontal", -256, 256)
    Slider("gryphonLeftY", "Left ornament vertical", -256, 256)
    block = "rightGryphon"
    Slider("gryphonRightX", "Right ornament horizontal", -256, 256)
    Slider("gryphonRightY", "Right ornament vertical", -256, 256)
    for _, item in ipairs({{"topOrnament", "Top ornament"}, {"bottomOrnament", "Bottom ornament"}}) do
        Section(item[2]); block = item[1]
        Choice(item[1], item[2], Bars.Services.BarConfig.Ornaments.centreChoices)
        Slider(item[1] .. "ScalePct", "Scale (%)", 25, 500)
        Slider(item[1] .. "X", "Horizontal position", -1024, 1024)
        Slider(item[1] .. "Y", "Vertical position", -1024, 1024)
    end
    if not context.OnlyDecoration then
    Section("Range colors"); Color("rangeIn", "In range"); Color("rangeOut", "Out of range")
    Section("Hover")
    for _, effect in ipairs({{"hoverBackgroundShadow", "hoverBackground", "Background shadow"},
        {"hoverBorderShadow", "hoverShadow", "Border shadow"}, {"hoverBorder", "hoverOutline", "Border"}}) do
        block = effect[2]
        dependency=nil; Checkbox(effect[1], effect[3]); dependency=effect[1]
        Color(effect[2], effect[3] .. " color")
        Slider(effect[2] .. "Size", "Effect size", 1, 10)
        Slider(effect[2] .. "Radius", "Corner radius", 0, 50)
        if effect[2] == "hoverOutline" then Slider("hoverBorderSize", "Border thickness", 1, 10) end
    end
    Section("Button appearance")
    Checkbox("showButtonBorder", "Show button border"); Checkbox("buttonBackground", "Show button background")
    block="shape"; Slider("buttonRadius", "Button radius", 0, 50)
    Slider("iconZoomPct", "Icon zoom (%)", 100, 200)
    block="border";dependency="showButtonBorder"
    Color("border", "Border color"); Slider("borderSize", "Border size", 1, 6);Slider("borderRadius", "Border radius", 0, 50)
    dependency=nil
    Section("Click")
    block="nativeClick"; Checkbox("clickNative", "Native pressed feedback")
    for _, effect in ipairs({{"clickHighlight", "clickHighlight", "Highlight"}, {"clickBorder", "clickOutline", "Border"}}) do
        block=effect[2]; dependency=nil; Checkbox(effect[1], effect[3]); dependency=effect[1]
        Color(effect[2], effect[3] .. " color")
        Slider(effect[2] .. "Size", "Effect size", 1, 10)
        Slider(effect[2] .. "Radius", "Corner radius", 0, 50)
        if effect[1] == "clickBorder" then Slider("clickBorderSize", "Border thickness", 1, 10) end
    end
    dependency=nil
    Section("Cooldown")
    block = "numbers"
    Checkbox("showCooldownText", "Cooldown numbers"); Color("cooldown", "Text color")
    Color("cooldownUnder10", "Text below 10 seconds"); Color("cooldownUnder5", "Text below 5 seconds")
    local precision = Checkbox("cooldownFullSeconds", "Full seconds")
    UI.AttachTooltip(precision, "Full seconds", "Below one minute: whole seconds or one decimal. Longer timers use minutes, hours or days.")
    Choice("cooldownFont", "Cooldown font", Bars.Services.TextStyle.Options)
    Slider("cooldownFontSize", "Font size", 8, 32)
    block = "indicator"
    Choice("cooldownEffectMode", "Cooldown indicator", {{value = "native", text = "Game default"}, {value = "circle", text = "Circle"}, {value = "vertical", text = "Top to bottom"}})
    Color("cooldownEffect", "Indicator color")
    block = "blink"
    Checkbox("cooldownFlash", "Blink in last 3 seconds")
    Color("cooldownFlash", "Blink color")
    Section("Text")
    for _, item in ipairs({{"titleFont", "Title font"}, {"hotkeyFont", "Keybinding font"}, {"countFont", "Count font"}, {"macroFont", "Macro name font"}}) do
        block=item[1];Choice(item[1], item[2], Bars.Services.TextStyle.Options)
        if item[1] ~= "titleFont" then
            local prefix=string.sub(item[1],1,-5)
            Slider(prefix .. "FontSize", item[2] .. " size", 6, 32)
        end
        Color(string.sub(item[1],1,-5) .. "Text", item[2] .. " color")
    end
    block="preset"
    local presetRow=Row(32);presetRow.kind="button"
    local preset=UI.CreateButton(presetRow,nil,"Game default buttons",180,24);UI.StyleActionButton(preset)
    presetRow.control,presetRow.key=preset,"gameDefaults";view.gameDefaults=preset
    preset:SetScript("OnClick",function()
        local closed,reason=view:Close();if not closed then return Complete(false,reason) end
        Complete(context.ApplyGameDefaults())
    end)
    UI.AttachTooltip(preset,"Game default buttons","Restore skill fonts/sizes, original hover and client cooldown. Position, merges, bar size and decorations stay unchanged.")
    end
    function view:Refresh(layout)
        if not layout then return end
        for _,row in ipairs(self.rows) do
            if not row.babVisibleWhen or layout[row.babVisibleWhen] == true then row:Show() else row:Hide() end
        end
        for key, slider in pairs(self.sliders) do
            local value = layout[key]
            if string.sub(key, -1) == "A" then value = math.floor(value * 100 + 0.5) end
            UI.Settings.SynchronizeSlider(slider, value)
            UI.Settings.SetSliderEnabled(slider, context.IsAvailable())
        end
        for key, check in pairs(self.checks) do check:SetChecked(layout[key] and 1 or nil); UI.Settings.SetCheckboxEnabled(check, context.IsAvailable()) end
        for key, choice in pairs(self.choices) do
            local value=layout[key]
            if key=="gryphons" and (value=="left" or value=="right") then value="both" end
            for _, option in ipairs(choice.options) do if option.value == value then choice.control.label:SetText(option.text) end end
            UI.SetButtonEnabled(choice.control, context.IsAvailable())
        end
        if self.gameDefaults then UI.SetButtonEnabled(self.gameDefaults, context.IsAvailable()) end
        for group, control in pairs(self.colors) do
            UI.SetTextureFill(control.swatch, layout[group .. "R"], layout[group .. "G"], layout[group .. "B"], 1)
            UI.SetButtonEnabled(control, context.IsAvailable())
        end
    end
    return view
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.AppearanceSettings = {
    MeasureRow = Appearance.MeasureRow,
    LayoutRow = Appearance.LayoutRow,
    StyleAccordion = Appearance.StyleAccordion,
    Section = Appearance.Section,
    LayoutSection = Appearance.LayoutSection,
    Create = Appearance.Create,
}
