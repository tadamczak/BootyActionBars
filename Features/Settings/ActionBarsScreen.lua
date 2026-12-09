local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local Overview = {}
Bars.Modules.Overview = Overview
local tabs = {{"general", "General"}, {"bars", "Action Bars"}, {"keybindings", "Keybindings"}}
function Overview.Create(parent, host)
    local frame = UI.CreateContainer(nil, parent); frame:SetAllPoints(parent); frame.bootyTextSizeDelta = -2
    local header = UI.CreateToolbarSurface(frame, false, true)
    local heading = UI.CreateHeading(header, "BootyActionBars", 2, "gold", "groups")
    heading:SetJustifyH("LEFT"); heading:SetPoint("LEFT", header, "LEFT", 12, 0); heading:SetHeight(24)
    local navigation = UI.CreateToolbarSurface(frame, false, true)
    local body = UI.CreateContainer(nil, frame)
    local view = {frame = frame, panels = {}, tabs = {}, tabRow = {}, activeTab = "general", header = header, heading = heading, navigation = navigation}
    function view.Complete(ok, failure, skipRefresh)
        if not ok and failure then host.Print(failure) end
        if not skipRefresh then view:Refresh() end
        return ok, failure, skipRefresh
    end
    local function EndEditors()
        local ok, failure = Bars.APIs.Editor.CancelPending()
        local utilities = Bars.APIs.NativeUtilityBars
        if utilities then
            local cancelled, reason = utilities.CancelPending()
            if not cancelled then ok, failure = false, reason end
        end
        if Bars.APIs.BindingEditor then
            local cancelled, reason = Bars.APIs.BindingEditor.Cancel()
            if not cancelled then ok, failure = false, failure and tostring(failure) .. " Binding cleanup: " .. tostring(reason) or reason end
        end
        if not ok and failure then host.Print(failure) end
        return ok, failure
    end
    local operations = {
        Complete = view.Complete,
        RequestResize = function() return view:OnResize() end,
        GetUnlockControl = function() return view.editCheckbox end,
    }
    local function Panel(id)
        if not view.panels[id] then
            local factory = id == "general" and Bars.APIs.GeneralSettings or id == "bars" and Bars.APIs.BarSettings or Bars.APIs.KeybindingSettings
            view.panels[id] = factory.Create(body, host, operations)
        end
        return view.panels[id]
    end
    function view:SelectTab(id)
        if not self.tabs[id] then return false, "Choose General, Action Bars or Keybindings." end
        if id ~= self.activeTab then
            local ok, failure = EndEditors(); if not ok then return false, failure end
            local previous = self.panels[self.activeTab]; if previous then previous:Hide() end
            self.activeTab = id
        end
        for key, tab in pairs(self.tabs) do UI.SetOpenButtonBorder(tab, key == id, "bottom") end
        if frame:IsVisible() then Panel(id):Show(); self:OnResize() end
        return true
    end
    for _, item in ipairs(tabs) do
        local id, label = item[1], item[2]
        local button = UI.CreateSelectionButton(navigation, nil, label, id == "general" and 82 or 104, 26)
        button:SetScript("OnClick", function() view:SelectTab(id) end); view.tabs[id] = button
        table.insert(view.tabRow, button)
    end
    local unlockRow=UI.CreateContainer(nil,navigation);unlockRow:SetHeight(26)
    local unlock=UI.Settings.CreateCheckbox(unlockRow,0,0,"Unlock","editing",nil,{
        ensure=function() end,get=Bars.APIs.Layout.IsLayoutUnlocked,
        set=function(_,value) return view.Complete(Bars.APIs.Layout.SetEditEnabled(value)) end})
    unlockRow:SetWidth(unlock:GetWidth()+8+math.ceil(unlock.label:GetStringWidth()))
    table.insert(view.tabRow,unlockRow);view.editCheckbox,view.unlockRow=unlock,unlockRow
    UI.AttachTooltip(unlock,"Unlock","Move enabled bars. Selection persists across tabs and window minimization until you lock it.")
    function view:OnResize()
        if not frame:IsVisible() then return end
        self.editCheckbox:SetChecked(Bars.APIs.Layout.IsLayoutUnlocked() and 1 or nil)
        UI.Settings.SetCheckboxEnabled(self.editCheckbox,Bars.APIs.Layout.IsLayoutUnlocked() or Bars.APIs.Lifecycle.IsAvailable() and Bars.APIs.Engine.IsActive()==true)
        local width, height = UI.GetFrameSpan(parent); width, height = math.max(1, width), math.max(1, height)
        frame:SetWidth(width); frame:SetHeight(height)
        for _, item in ipairs(tabs) do
            local tab = self.tabs[item[1]]
            tab:SetWidth(math.min(item[1] == "general" and 82 or 104, math.max(1, width - 16)))
        end
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0); header:SetWidth(width); header:SetHeight(36)
        heading:SetWidth(math.max(1, width - 24))
        navigation:ClearAllPoints(); navigation:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -36); navigation:SetWidth(width)
        local navigationHeight = UI.LayoutFlow(navigation, self.tabRow, 8, 8, math.max(1, width - 16), 6) + 8
        navigation:SetHeight(navigationHeight)
        local top = 36 + navigationHeight + 8
        body:ClearAllPoints(); body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -top)
        body:SetWidth(width); body:SetHeight(math.max(1, height - top))
        local panel = self.panels[self.activeTab]; if panel then panel:Layout(width, math.max(1, height - top)) end
    end
    function view:RefreshBindings()
        local panel = self.panels.keybindings; if panel and panel.frame:IsVisible() then panel:RefreshBindings() end
    end
    function view:Refresh()
        if not frame:IsVisible() then return end
        self.editCheckbox:SetChecked(Bars.APIs.Layout.IsLayoutUnlocked() and 1 or nil)
        UI.Settings.SetCheckboxEnabled(self.editCheckbox,Bars.APIs.Layout.IsLayoutUnlocked() or Bars.APIs.Lifecycle.IsAvailable() and Bars.APIs.Engine.IsActive()==true)
        Panel(self.activeTab):Refresh(true); self:OnResize()
    end
    function view:Show()
        if not Bars.APIs.Lifecycle.IsAvailable() then return false end
        frame:Show(); self:SelectTab(self.activeTab); return true
    end
    function view:Hide()
        local ok, failure = EndEditors()
        for _, panel in pairs(self.panels) do panel:Hide() end
        frame:Hide(); return ok, failure
    end
    frame:SetScript("OnHide", function()
        EndEditors(); for _, panel in pairs(view.panels) do panel:Hide() end
    end)
    frame:SetScript("OnShow", function() view:SelectTab(view.activeTab) end)
    if Bars.APIs.BindingEditor then Bars.APIs.BindingEditor.SetObserver(function()
        local ok, failure = Bars.APIs.Layout.RestoreLayoutUnlock()
        if not ok and failure then host.Print(failure) end
        view:RefreshBindings()
    end) end
    local api = {frame = frame}
    function api:IsVisible() return frame:IsVisible() end
    function api:SelectLayout() return Panel("bars"):Select("layout") end
    function api:SelectTab(id) return view:SelectTab(id) end
    function api:Show() return view:Show() end
    function api:Hide() return view:Hide() end
    function api:OnResize() return view:OnResize() end
    function api:Refresh() return view:Refresh() end
    function api:RefreshBindings() return view:RefreshBindings() end
    frame:Hide(); return api
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.Overview = {
    Create = Overview.Create,
}
