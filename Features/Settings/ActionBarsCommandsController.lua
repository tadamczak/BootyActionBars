local Bars = BootyActionBars
local Controller = {}
Bars.Modules.ActionBarsCommands = Controller

function Controller.Create(dependencies)
    local api = {}

    function api.Open(command)
        if not dependencies.Settings.GetHost() then
            BootyLib.Print(dependencies.Lifecycle.GetFailure() or "BootyActionBars is waiting for login.")
            return false
        end
        if command == "settings" then return dependencies.Settings.GetHost().OpenSettings() end
        if command == "bind" then
            local opened = dependencies.Settings.GetHost().OpenView("actionbars")
            if opened == false then return false, "Action Bars could not be opened." end
            if dependencies.Settings.SelectTab then
                local selected, reason = dependencies.Settings.SelectTab("keybindings")
                if not selected then return false, reason end
            end
            local ok, failure = dependencies.Bindings.SetBindingEditing(true)
            if not ok then dependencies.Settings.GetHost().Print(failure) end
            return ok, failure
        end
        local _, _, special, specialChoice = string.find(command, "^(%a+) (%a+)$")
        if (special == "pet" or special == "stance") and (specialChoice == "on" or specialChoice == "off") then
            local ok, failure = dependencies.PetStanceCommands.SetSpecialBar(special, specialChoice == "on")
            if not ok then dependencies.Settings.GetHost().Print(failure) end
            return ok, failure
        end
        if command == "unlock" then
            local opened = dependencies.Settings.GetHost().OpenView("actionbars")
            if opened == false then return false, "Action Bars could not be opened." end
            if dependencies.Settings.SelectTab then
                local selected, reason = dependencies.Settings.SelectTab("bars")
                if not selected then return false, reason end
                selected, reason = dependencies.Settings.SelectLayout()
                if not selected then return false, reason end
            end
            local ok, failure = dependencies.Layout.SetEditEnabled(true)
            if not ok then dependencies.Settings.GetHost().Print(failure) end
            return ok, failure
        end
        if command == "lock" then return dependencies.Layout.SetEditEnabled(false) end
        local _, _, display, displayBar, choice = string.find(command, "^(%a+) (%d+) (%a+)$")
        local displayKey = display == "title" and "showTitle" or display == "hotkeys" and "showHotkeys" or display == "counts" and "showCounts"
            or display == "macronames" and "showMacroNames" or display == "empty" and "showEmptyButtons"
        if displayKey and (choice == "on" or choice == "off") then
            local ok, failure = dependencies.Layout.SetBarDisplay(tonumber(displayBar), displayKey, choice == "on")
            if not ok then dependencies.Settings.GetHost().Print(failure) end
            return ok, failure
        end
        local _, _, gridBar, columns = string.find(command, "^columns (%d+) (%d+)$")
        if gridBar then
            local ok, failure = dependencies.Layout.SetBarColumns(tonumber(gridBar), tonumber(columns))
            if not ok then dependencies.Settings.GetHost().Print(failure) end
            return ok, failure
        end
        local _, _, gapBar, spacing = string.find(command, "^gap (%d+) (%d+)$")
        if gapBar then
            local ok, failure = dependencies.Layout.SetBarSpacing(tonumber(gapBar), tonumber(spacing))
            if not ok then dependencies.Settings.GetHost().Print(failure) end
            return ok, failure
        end
        local _, _, bar, percent = string.find(command, "^scale (%d+) (%d+)$")
        if bar then
            local ok, failure = dependencies.Layout.SetBarScale(tonumber(bar), tonumber(percent))
            if not ok then dependencies.Settings.GetHost().Print(failure) end
            return ok, failure
        end
        local _, _, reset = string.find(command, "^reset (%d+)$")
        if reset then
            local ok, failure = dependencies.Layout.ResetBarLayout(tonumber(reset))
            if not ok then dependencies.Settings.GetHost().Print(failure) end
            return ok, failure
        end
        if command == "test" or command == "test on" or command == "test off" then
            local store, failure = Bars.Database.Ensure()
            if not store then dependencies.Settings.GetHost().Print(failure); return false, failure end
            return dependencies.ActionCommands.SetTrialEnabled(command == "test on" or command == "test" and not store.trialBarEnabled)
        end
        if command == "native" or command == "native on" or command == "native off" then
            local store, failure = Bars.Database.Ensure()
            if not store then dependencies.Settings.GetHost().Print(failure); return false, failure end
            return dependencies.NativeVisibility.SetNativeEnabled(command == "native on" or command == "native" and not store.nativeMainBarEnabled)
        end
        local _, _, number, choice = string.find(command, "^bar (%d+) ?(%a*)$")
        if number and (choice == "" or choice == "on" or choice == "off") then
            local store, failure = Bars.Database.Ensure()
            if not store then dependencies.Settings.GetHost().Print(failure); return false, failure end
            local id = Bars.Services.BarConfig.IDForPage(tonumber(number))
            local enabled = choice == "on" or choice == "" and not store.customBars[id]
            local ok, reason = dependencies.ActionCommands.SetCustomBar(id, enabled)
            if not ok and reason then dependencies.Settings.GetHost().Print(reason) end
            return ok, reason
        end
        if command == "" then return dependencies.Settings.GetHost().OpenView("actionbars") end
        dependencies.Settings.GetHost().Print("Use /bab, /bab settings, /bab pet|stance on|off, /bab test on|off, /bab native on|off, /bab bar 2-10 on|off, /bab unlock|lock, /bab scale ID 25-500, /bab columns ID 1-120 (up to the bar's slots), /bab gap ID 0-20, /bab title|hotkeys|counts ID on|off, or /bab reset ID. Layout IDs: 1-6 action bars, 7 pet, 8 forms, 9-12 action bars 7-10.")
        return false
    end
    return api
end
