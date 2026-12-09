local Bars = BootyActionBars
local Controller = {}
Bars.Modules.SettingsController = Controller

function Controller.Create(dependencies)
    local api = {}
    local host, view
    function api.OnHostReady(value) host = value end
    function api.GetHost() return host end
    function api.GetWindow() return host and host.window end
    function api.GetView() return Bars.Services.DiagnosticSnapshot.Copy(view) end
    function api.IsVisible() return view ~= nil and view.frame:IsVisible() end
    function api.CreateView(parent, owner)
        if not view then view = Bars.APIs.Overview.Create(parent, owner) end
        return view
    end
    function api.Refresh() if view then view:Refresh() end end
    function api.Hide() if view then return view:Hide() end; return true end
    function api.ApplyHostSettings() if host and host.ApplySettings then host.ApplySettings() end end
    function api.SelectTab(id) if view and view.SelectTab then return view:SelectTab(id) end; return true end
    function api.SelectLayout() return view.panels.bars:Select("layout") end
    return api
end
