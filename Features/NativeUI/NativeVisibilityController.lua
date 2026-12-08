local Bars = BootyActionBars
local Controller = {}
Bars.Modules.NativeVisibility = Controller

function Controller.Create(dependencies)
    local api, state = {}, {}
    local RefreshGroups = dependencies.refreshGroups
    local RefreshView = dependencies.Settings.Refresh
    local CallLifecycle = dependencies.call

    local nativeEvents = {"PLAYER_ENTERING_WORLD", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORMS", "ADDON_LOADED"}
    local hiddenNativeBars = {[3] = true, [4] = true, [5] = true, [6] = true}
    local function NativeFailure(failure)
        failure = tostring(failure or "Native action buttons could not be restored. Reload before continuing.")
        if state.nativeFailure ~= failure then BootyLib.Print("BootyActionBars: " .. failure) end
        state.nativeFailure = failure
        -- Keep one bounded diagnostic across /reload; the original cause otherwise
        -- disappears while the safety fallback remains saved as native-visible.
        if state.store then state.store.lastNativeFailure = string.sub(failure,1,2048) end
        return false, failure
    end
    local function UnsubscribeNative()
        if not state.nativeSubscribed then return end
        for _, name in ipairs(nativeEvents) do BootyLib.Unsubscribe(name, api) end
        state.nativeSubscribed = false
    end
    local function ReleaseNative()
        -- Every owner must release even if another restoration fails.
        local ok, failure = CallLifecycle(Bars.APIs.NativeBar.Release)
        local artwork = Bars.APIs.NativeArtwork
        if artwork then
            local restored, reason = CallLifecycle(artwork.Release)
            if not restored then
                if ok then failure = reason else failure = tostring(failure) .. " Artwork: " .. tostring(reason) end
                ok = false
            end
        end
        local special = Bars.APIs.NativeSpecialBars
        if special then
            local restored, reason = CallLifecycle(special.Release)
            if not restored then
                if ok then failure = reason else failure = tostring(failure) .. " Special bars: " .. tostring(reason) end
                ok = false
            end
        end
        return ok, failure
    end
    local function AbortNative(failure)
        if state.store then state.store.nativeMainBarEnabled = false end
        UnsubscribeNative()
        local restored, reason = ReleaseNative()
        local utilities = Bars.APIs.NativeUtilityBars
        if utilities then
            local released, detail = CallLifecycle(utilities.Release)
            if not released then restored, reason = false, tostring(reason or "") .. " Utilities: " .. tostring(detail) end
        end
        if not restored and tostring(reason) ~= tostring(failure) then
            failure = tostring(failure) .. " Restoration: " .. tostring(reason)
        end
        return NativeFailure(failure)
    end
    local function NativeLeaseFailure(failure)
        -- Retained native Show can fail outside this product's event dispatcher.
        -- End every lease immediately rather than waiting for another client event.
        local _, diagnostic = AbortNative(failure)
        RefreshView()
        return true, diagnostic
    end
    local function NativeRequested()
        local store = state.store
        return store ~= nil and not dependencies.Lifecycle.IsStopped() and store.nativeMainBarEnabled == true
    end
    local function SyncNativeSpecial(pet, stance)
        local controller = Bars.APIs.NativeSpecialBars
        if not controller then return true end
        local requested = NativeRequested()
        local ok, failure = CallLifecycle(controller.Sync, requested, requested, requested)
        if not ok then return AbortNative(failure) end
        return true
    end
    local function SpecialVisibilityChanged(pet, stance)
        -- A delivered visibility notification is independent of an optional native
        -- lease. Its refusal is reported and restored without disabling healthy BAB bars.
        local ok = SyncNativeSpecial(pet, stance)
        if not ok then RefreshView() end
        return RefreshGroups()
    end
    local SyncNative
    local function NativeEvent()
        -- Stock events may show native frames again; the independent master switch
        -- retains their visibility lease without reading BAB action mappings.
        SyncNative(); RefreshGroups(); RefreshView()
    end
    SyncNative = function()
        state.utilityFailure = nil
        local controller = Bars.APIs.NativeBar
        local utilities = Bars.APIs.NativeUtilityBars
        if utilities then
            local configured, failure = CallLifecycle(utilities.Configure, state.store)
            if not configured then state.utilityFailure = failure; return AbortNative(failure) end
            local active = not state.stopped and state.store and state.store.trialBarEnabled == true
                and Bars.APIs.Engine.IsActive() == true
            local ok, reason = CallLifecycle(utilities.Sync, active == true, NativeRequested())
            if not ok then state.utilityFailure = reason; return AbortNative(reason) end
        end
        if not NativeRequested() then
            UnsubscribeNative()
            local ok, failure = ReleaseNative()
            if not ok then return AbortNative(failure) end
            return true
        end
        local safe, reason = CallLifecycle(Bars.Services.NativeBarPolicy.CheckCompeting)
        if not safe then return AbortNative(reason) end
        -- The two master switches are independent, including both sets hidden.
        -- Hiding a BAB identity never releases a requested native visibility lease.
        local acquired, acquireFailure = CallLifecycle(controller.Sync, true, hiddenNativeBars)
        if not acquired then return AbortNative(acquireFailure) end
        local artwork = Bars.APIs.NativeArtwork
        if artwork then
            acquired, acquireFailure = CallLifecycle(artwork.Sync, true)
            if not acquired then return AbortNative(acquireFailure) end
        end
        local specialOK, specialFailure = SyncNativeSpecial(true, true)
        if not specialOK then return false, specialFailure end
        if not NativeRequested() then
            return AbortNative("Native replacement was cancelled while changing visibility.")
        end
        if not state.nativeSubscribed then
            for _, name in ipairs(nativeEvents) do BootyLib.Subscribe(name, api, NativeEvent) end
            state.nativeSubscribed = true
        end
        state.nativeFailure = nil
        state.store.lastNativeFailure = nil
        return true
    end
    local function OrdinaryVisibilityChanged()
        local ok = SyncNative()
        if not ok then RefreshView() end
        -- Native replacement is optional: refusal preserves healthy BAB gameplay.
        return RefreshGroups()
    end
    function api.SetNativeEnabled(value)
        if not dependencies.Lifecycle.IsAvailable() then return false, "BootyActionBars is stopped or waiting for login." end
        local store = Bars.Database.Ensure()
        if not store then return false, "BootyActionBars settings are unavailable." end
        state.store = store
        local previous = store.nativeMainBarEnabled
        store.nativeMainBarEnabled = value == true
        local ok, failure = SyncNative()
        -- Utility synchronization reapplies their standalone geometry. Restore the
        -- saved merged layout in the same checkbox transaction, not a later event.
        if ok then
            ok, failure = CallLifecycle(RefreshGroups)
            if not ok then
                store.nativeMainBarEnabled = previous
                local restored, detail = SyncNative()
                if restored then restored, detail = CallLifecycle(RefreshGroups) end
                if not restored then failure=tostring(failure).." Restoration: "..tostring(detail) end
            end
        end
        if ok and value ~= true then state.nativeFailure = nil;store.lastNativeFailure=nil end
        RefreshView()
        return ok, failure
    end

    function api.ConfigureStore(store)
        state.store = store
        if type(store.lastNativeFailure) == "string" then state.nativeFailure = string.sub(store.lastNativeFailure, 1, 2048) end
    end
    function api.GetFailure() return state.nativeFailure end
    function api.GetUtilityFailure() return state.utilityFailure end
    function api.IsSubscribed() return state.nativeSubscribed == true end
    api.Sync, api.OnLeaseFailure = SyncNative, NativeLeaseFailure
    api.OnSpecialVisibility, api.OnOrdinaryVisibility = SpecialVisibilityChanged, OrdinaryVisibilityChanged
    return api
end
