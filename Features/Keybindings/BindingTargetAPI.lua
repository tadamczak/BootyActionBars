local Bars = BootyActionBars
local API = {}
Bars.Modules.BindingTarget = API

function API.Create(options)
    local target = {barId = options.barId, index = options.index}
    function target:GetBindingTarget() return self end
    function target:IsUnderMouse() return options.frame:IsVisible() and MouseIsOver(options.frame) end
    function target:SetSelected(value)
        local savedThis, savedEvent, savedArg = this, event, arg1
        local ran, ok, reason = pcall(options.setSelected, value)
        this, event, arg1 = savedThis, savedEvent, savedArg
        local failure = not ran and tostring(ok) or ok == false and reason or nil
        local callback = value and options.frame.LockHighlight or options.frame.UnlockHighlight
        if callback then
            local accepted, result, detail = pcall(callback, options.frame)
            this, event, arg1 = savedThis, savedEvent, savedArg
            if not accepted then failure = failure or tostring(result)
            elseif result == false and detail then failure = failure or detail end
        end
        return failure == nil, failure
    end
    return target
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.BindingTarget = {
    Create = API.Create,
}
