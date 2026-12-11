local Bars = BootyActionBars
local Controller = {}
Bars.Modules.BindingCommands = Controller

function Controller.Create(dependencies)
    local api = {}

    function api.SetBindingEditing(enabled, owner)
        local module = Bars.APIs.BindingEditor
        if not module then return false, "The binding editor is unavailable." end
        if not enabled then return module.Cancel() end
        if not dependencies.Lifecycle.IsAvailable() or not dependencies.Settings.IsVisible() then return false, "Open Action Bars before assigning keys." end
        if module.IsEditing() then return true end
        local ok, failure = Bars.APIs.Editor.End()
        if not ok then return false, failure end
        ok, failure = module.Begin(owner or dependencies.Settings.GetWindow())
        if not ok then return false, failure end
        return true
    end
    return api
end
