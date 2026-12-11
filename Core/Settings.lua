local Bars = BootyActionBars
local fields = {{
    key = "hideMinimapIcon", legacyKey = "actionbarsHideMinimapIcon",
    label = "Hide minimap icon", type = "checkbox", default = false,
    path = {"General"},
    tooltip = "Hide the BootyActionBars minimap icon when running without Booty Suite. Use /bab to open Action Bars.",
    set = function(value, store) store.hideMinimapIcon = value == true end,
    onChange = function() return Bars.APIs.Lifecycle.SettingsChanged() end,
}, {
    key = "trialBarEnabled", label = "Show BootyActionBars", type = "checkbox", default = false,
    profile = false, path = {"General"},
    tooltip = "Enable the main bar and configured additional bars. Main follows client pages and forms by default; change this fallback under Main Action Bar > Behaviors. Custom rules take priority. Dragging changes shared client actions. Assign keys under BootyActionBars in the game's Key Bindings menu.",
    set = function(value) return Bars.APIs.ActionCommands.SetTrialEnabled(value) end,
    onChange = function() return Bars.APIs.Lifecycle.SettingsChanged() end,
}}

function Bars.GetSettings()
    local store = Bars.Database.Ensure()
    if not store then return nil end
    local pages={{path={"Layout profiles"},value="general",integratedOnly=true},
        {path={"Keybindings"},value="keybindings",integratedOnly=true}}
    for _,item in ipairs(Bars.APIs.BarSettings.GetNavigationItems()) do
        table.insert(pages,{path={"Action Bars",item.text},value=item.id,integratedOnly=true})
    end
    for _,page in ipairs(pages) do page.enabled=Bars.APIs.Lifecycle.IsAvailable end
    return {db = store, fields = fields, pages = pages, CreatePageView = Bars.APIs.Settings.CreateSettingsPage}
end
