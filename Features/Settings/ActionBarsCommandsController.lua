local Bars = BootyActionBars
local Controller = {}
Bars.Modules.ActionBarsCommands = Controller

-- Bind once at startup; runtime methods retain their original identities and state.
function Controller.Attach(Runtime, context)
    local state = context.state

    function Runtime.Open(command)
        if not state.host then
            BootyLib.Print(state.failure or "BootyActionBars is waiting for login.")
            return false
        end
        if command == "settings" then return state.host.OpenSettings() end
        if command == "bind" then
            local opened = state.host.OpenView("actionbars")
            if opened == false then return false, "Action Bars could not be opened." end
            if state.view.SelectTab then
                local selected, reason = state.view:SelectTab("keybindings")
                if not selected then return false, reason end
            end
            local ok, failure = Runtime.SetBindingEditing(true)
            if not ok then state.host.Print(failure) end
            return ok, failure
        end
        local _, _, special, specialChoice = string.find(command, "^(%a+) (%a+)$")
        if (special == "pet" or special == "stance") and (specialChoice == "on" or specialChoice == "off") then
            local ok, failure = Runtime.SetSpecialBar(special, specialChoice == "on")
            if not ok then state.host.Print(failure) end
            return ok, failure
        end
        if command == "unlock" then
            local opened = state.host.OpenView("actionbars")
            if opened == false then return false, "Action Bars could not be opened." end
            if state.view.SelectTab then
                local selected, reason = state.view:SelectTab("bars")
                if not selected then return false, reason end
                selected, reason = state.view.panels.bars:Select("layout")
                if not selected then return false, reason end
            end
            local ok, failure = Runtime.SetEditEnabled(true)
            if not ok then state.host.Print(failure) end
            return ok, failure
        end
        if command == "lock" then return Runtime.SetEditEnabled(false) end
        local _, _, display, displayBar, choice = string.find(command, "^(%a+) (%d+) (%a+)$")
        local displayKey = display == "title" and "showTitle" or display == "hotkeys" and "showHotkeys" or display == "counts" and "showCounts"
            or display == "macronames" and "showMacroNames" or display == "empty" and "showEmptyButtons"
        if displayKey and (choice == "on" or choice == "off") then
            local ok, failure = Runtime.SetBarDisplay(tonumber(displayBar), displayKey, choice == "on")
            if not ok then state.host.Print(failure) end
            return ok, failure
        end
        local _, _, gridBar, columns = string.find(command, "^columns (%d+) (%d+)$")
        if gridBar then
            local ok, failure = Runtime.SetBarColumns(tonumber(gridBar), tonumber(columns))
            if not ok then state.host.Print(failure) end
            return ok, failure
        end
        local _, _, gapBar, spacing = string.find(command, "^gap (%d+) (%d+)$")
        if gapBar then
            local ok, failure = Runtime.SetBarSpacing(tonumber(gapBar), tonumber(spacing))
            if not ok then state.host.Print(failure) end
            return ok, failure
        end
        local _, _, bar, percent = string.find(command, "^scale (%d+) (%d+)$")
        if bar then
            local ok, failure = Runtime.SetBarScale(tonumber(bar), tonumber(percent))
            if not ok then state.host.Print(failure) end
            return ok, failure
        end
        local _, _, reset = string.find(command, "^reset (%d+)$")
        if reset then
            local ok, failure = Runtime.ResetBarLayout(tonumber(reset))
            if not ok then state.host.Print(failure) end
            return ok, failure
        end
        if command == "test" or command == "test on" or command == "test off" then
            local store, failure = Bars.Database.Ensure()
            if not store then state.host.Print(failure); return false, failure end
            return Runtime.SetTrialEnabled(command == "test on" or command == "test" and not store.trialBarEnabled)
        end
        if command == "native" or command == "native on" or command == "native off" then
            local store, failure = Bars.Database.Ensure()
            if not store then state.host.Print(failure); return false, failure end
            return Runtime.SetNativeEnabled(command == "native on" or command == "native" and not store.nativeMainBarEnabled)
        end
        local _, _, number, choice = string.find(command, "^bar (%d+) ?(%a*)$")
        if number and (choice == "" or choice == "on" or choice == "off") then
            local store, failure = Bars.Database.Ensure()
            if not store then state.host.Print(failure); return false, failure end
            local id = Bars.Services.BarConfig.IDForPage(tonumber(number))
            local enabled = choice == "on" or choice == "" and not store.customBars[id]
            local ok, reason = Runtime.SetCustomBar(id, enabled)
            if not ok and reason then state.host.Print(reason) end
            return ok, reason
        end
        if command == "" then return state.host.OpenView("actionbars") end
        state.host.Print("Use /bab, /bab settings, /bab pet|stance on|off, /bab test on|off, /bab native on|off, /bab bar 2-10 on|off, /bab unlock|lock, /bab scale ID 25-500, /bab columns ID 1-120 (up to the bar's slots), /bab gap ID 0-20, /bab title|hotkeys|counts ID on|off, or /bab reset ID. Layout IDs: 1-6 action bars, 7 pet, 8 forms, 9-12 action bars 7-10.")
        return false
    end
end
