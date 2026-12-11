local Bars = BootyActionBars
local Controller = {}
Bars.Modules.SettingsController = Controller

function Controller.Create(dependencies)
    local api = {}
    local host, view, settingsView
    function api.OnHostReady(value) host = value end
    function api.GetHost() return host end
    function api.GetWindow() return host and host.window end
    function api.GetView() return Bars.Services.DiagnosticSnapshot.Copy(view) end
    function api.IsVisible() return view ~= nil and view:IsVisible() or settingsView ~= nil and settingsView:IsVisible() end
    function api.CreateView(parent, owner)
        if not view then view = Bars.APIs.Overview.Create(parent, owner) end
        return view
    end
    function api.CreateSettingsPage(parent,context)
        local pane=Bars.APIs.Overview.Create(parent,context,{embedded=true,controlPrefix=context.controlPrefix})
        settingsView=pane
        local controller={}
        function controller:Show(page)
            local ok,reason=pane:SelectPage(page);if ok==false then return false,reason end
            return pane:Show()
        end
        function controller:Hide() return pane:Hide() end
        function controller:OnResize() return pane:OnResize() end
        function controller:IsVisible() return pane:IsVisible() end
        return controller
    end
    function api.Refresh()
        if view then view:Refresh() end
        if settingsView then settingsView:Refresh() end
    end
    function api.Hide()
        if view then local ok,reason=view:Hide();if ok==false then return false,reason end end
        if settingsView then return settingsView:Hide() end
        return true
    end
    function api.ApplyHostSettings() if host and host.ApplySettings then host.ApplySettings() end end
    function api.SelectTab(id) if view and view.SelectTab then return view:SelectTab(id) end; return true end
    function api.SelectLayout() return view:SelectLayout() end
    return api
end
