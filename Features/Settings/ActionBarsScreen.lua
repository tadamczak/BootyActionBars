local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local Overview = {}
Bars.Modules.Overview = Overview
local tabs = {{"general", "General"}, {"bars", "Action Bars"}, {"keybindings", "Keybindings"}}
function Overview.Create(parent, host, options)
    options = options or {}
    local frame = UI.CreateContainer(nil, parent); frame:SetAllPoints(parent); frame.bootyTextSizeDelta = -2
    local header = UI.CreateToolbarSurface(frame, false, true)
    local heading = UI.CreateHeading(header, "BootyActionBars", 2, "gold", "groups")
    heading:SetJustifyH("LEFT"); heading:SetPoint("LEFT", header, "LEFT", 12, 0); heading:SetHeight(24)
    local navigation = UI.CreateContainer(nil,frame)
    local body = UI.CreateContainer(nil, frame)
    local view = {frame = frame, panels = {}, tabs = {}, activeTab = "general", header = header, heading = heading, navigation = navigation}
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
        local bindingPanel = view.panels.keybindings
        if Bars.APIs.BindingEditor and (Bars.APIs.BindingEditor.IsOwnedBy(nil)
            or Bars.APIs.BindingEditor.IsOwnedBy(host.window)
            or bindingPanel and Bars.APIs.BindingEditor.IsOwnedBy(bindingPanel.frame)) then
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
        ControlPrefix = options.controlPrefix or "BootyActionBars",
        Embedded = options.embedded == true,
    }
    local function Panel(id)
        if not view.panels[id] then
            local factory = id == "general" and Bars.APIs.GeneralSettings or id == "bars" and Bars.APIs.BarSettings or Bars.APIs.KeybindingSettings
            view.panels[id] = factory.Create(body, host, operations)
        end
        return view.panels[id]
    end
    local roots,nodes={},{}
    for _,item in ipairs(tabs) do
        local node={key=item[1],text=item[2],children={}};table.insert(roots,node);nodes[item[1]]=node
    end
    for _,choice in ipairs(Bars.APIs.BarSettings.GetNavigationItems()) do
        local node={key=choice.id,text=choice.text,barID=choice.id,children={}}
        table.insert(nodes.bars.children,node)
    end
    view.navigationNodes=nodes
    local function CurrentPanel() return view.panels[view.activeTab] end
    view.menu=UI.CreateSettingsNavigation(navigation,roots,{
        identityPrefix="actionbars:",selectBranch=true,isEnabled=function() return true end,
        beforeChange=function() return true end,
        getOffset=function() local p=CurrentPanel();return p and p:GetScrollOffset() or 0 end,
        setOffset=function(value) local p=CurrentPanel();if p then p:SetScrollOffset(value) end end,
        select=function(node)
            local id=node.barID and "bars" or node.key
            local previous=CurrentPanel()
            if id~=view.activeTab then local ok,reason=EndEditors();if not ok then return false,reason end end
            if node.barID then local ok,reason=Panel("bars"):Select(node.barID);if not ok then return view.Complete(false,reason,true) end end
            if id~=view.activeTab and previous then
                local ok,reason=previous:Hide();if ok==false then previous:Show();return false,reason end
            end
            view.activeTab=id;return true
        end,
        refresh=function() if frame:IsVisible() then Panel(view.activeTab):Show();view:OnResize() end end})
    function view:SelectTab(id)
        if not nodes[id] then return false,"Choose General, Action Bars or Keybindings." end
        local ok,reason=self.menu.Select(nodes[id]);if ok then self.menu.Expand(nodes[id]) end
        if ok and frame:IsVisible() then Panel(id):Show();self:OnResize() end
        return ok,reason
    end
    local unlockRow=UI.CreateContainer(nil,header);unlockRow:SetHeight(26)
    local unlock=UI.Settings.CreateCheckbox(unlockRow,0,0,"Unlock","editing",nil,{
        ensure=function() end,get=Bars.APIs.Layout.IsLayoutUnlocked,
        set=function(_,value) return view.Complete(Bars.APIs.Layout.SetEditEnabled(value)) end})
    unlockRow:SetWidth(unlock:GetWidth()+8+math.ceil(unlock.label:GetStringWidth()))
    view.editCheckbox,view.unlockRow=unlock,unlockRow
    unlockRow:SetPoint("RIGHT",header,"RIGHT",-12,0)
    UI.AttachTooltip(unlock,"Unlock","Move enabled bars. Selection persists across tabs and window minimization until you lock it.")
    function view:OnResize()
        if not frame:IsVisible() then return end
        self.editCheckbox:SetChecked(Bars.APIs.Layout.IsLayoutUnlocked() and 1 or nil)
        UI.Settings.SetCheckboxEnabled(self.editCheckbox,Bars.APIs.Layout.IsLayoutUnlocked() or Bars.APIs.Lifecycle.IsAvailable() and Bars.APIs.Engine.IsActive()==true)
        local width, height = UI.GetFrameSpan(parent); width, height = math.max(1, width), math.max(1, height)
        frame:SetWidth(width); frame:SetHeight(height)
        local headerHeight = options.embedded and 28 or 36
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0); header:SetWidth(width); header:SetHeight(headerHeight)
        heading:SetWidth(math.max(1, width - unlockRow:GetWidth() - 36))
        navigation:ClearAllPoints();navigation:SetPoint("TOPLEFT",frame,"TOPLEFT",0,-36)
        navigation:SetWidth(width);navigation:SetHeight(math.max(1,height-36))
        local x,contentWidth=0,width
        if options.embedded then navigation:Hide();heading:Hide()
        else x,contentWidth=self.menu.Layout(width,math.max(1,height-headerHeight)) end
        for id,node in pairs(nodes) do self.tabs[id]=node.menuControl end
        body:ClearAllPoints();body:SetPoint("TOPLEFT",frame,"TOPLEFT",x,-headerHeight)
        body:SetWidth(contentWidth);body:SetHeight(math.max(1,height-headerHeight))
        local panel=CurrentPanel();if panel then panel:Layout(contentWidth,math.max(1,height-headerHeight)) end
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
        if options.embedded then Bars.APIs.BindingEditor.Subscribe(frame,view.BindingChanged) end
        frame:Show()
        local ok,reason=Panel(self.activeTab):Show();if ok==false then return false,reason end
        self:OnResize(); return true
    end
    local function ClosePanels()
        local ok,reason=EndEditors();if not ok then return false,reason end
        for _,panel in pairs(view.panels) do
            ok,reason=panel:Hide();if ok==false then Panel(view.activeTab):Show();return false,reason end
        end
        return true
    end
    function view:Hide()
        local ok,reason=ClosePanels();if not ok then return false,reason end
        if options.embedded then Bars.APIs.BindingEditor.Unsubscribe(frame) end
        self.closing=true;local hidden,failure=pcall(frame.Hide,frame);self.closing=nil
        if not hidden then frame:Show();error(failure,0) end
        return true
    end
    frame:SetScript("OnHide",function()
        if view.closing then return end
        local ok,closed,reason=pcall(ClosePanels)
        if not ok or closed==false then frame:Show();error(ok and reason or closed,0) end
        if options.embedded then Bars.APIs.BindingEditor.Unsubscribe(frame) end
    end)
    frame:SetScript("OnShow", function() Panel(view.activeTab):Show(); view:OnResize() end)
    function view.BindingChanged()
        local ok, failure = Bars.APIs.Layout.RestoreLayoutUnlock()
        if not ok and failure then host.Print(failure) end
        view:RefreshBindings()
    end
    if not options.embedded then Bars.APIs.BindingEditor.SetObserver(view.BindingChanged) end
    local api = {frame = frame}
    function api:IsVisible() return frame:IsVisible() end
    function api:SelectLayout() return view.menu.Select(nodes.bars.children[1]) end
    function api:SelectTab(id) return view:SelectTab(id) end
    function api:SelectPage(id)
        if id == "general" or id == "keybindings" then return view:SelectTab(id) end
        for _,node in ipairs(nodes.bars.children) do if node.barID == id then return view.menu.Select(node) end end
        return false,"Choose a listed settings page."
    end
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
