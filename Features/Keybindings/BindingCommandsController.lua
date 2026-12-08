local Bars = BootyActionBars
local Controller = {}
Bars.Modules.BindingCommands = Controller

-- Bind once at startup; runtime methods retain their original identities and state.
function Controller.Attach(Runtime, context)
    local state = context.state

    function Runtime.SetBindingEditing(enabled)
        local module = Bars.Modules.BindingEditor
        if not module then return false, "The binding editor is unavailable." end
        if not enabled then return module.Cancel() end
        if not Runtime.IsAvailable() or not state.view or not state.view.frame:IsVisible() then return false, "Open Action Bars before assigning keys." end
        if module.IsEditing() then return true end
        local ok, failure = Bars.Modules.Editor.End()
        if not ok then return false, failure end
        ok, failure = module.Begin(state.host.window)
        if not ok then return false, failure end
        return true
    end
end
