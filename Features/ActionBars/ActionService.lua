local Bars = BootyActionBars
local ActionService = {}
Bars.Services.ActionService = ActionService

local floor = math.floor

local function Enabled(value)
    return value ~= nil and value ~= false and value ~= 0
end

local function ValidIndex(value, limit)
    return type(value) == "number" and value >= 1 and value <= limit and value == floor(value)
end

local function Nonnegative(value)
    if type(value) ~= "number" or value ~= value or value < 0 or value >= 1e300 then return 0 end
    return value
end

local function Function(api, name)
    local value = api[name]
    if type(value) == "function" then return value end
end
local function MissingMap(api)
    local owner=api.SASFrame
    if type(owner)~="table" and type(owner)~="userdata" then return end
    local saved=type(api.SAS_Saved)=="table" and api.SAS_Saved[owner.PlrName]
    return type(saved)=="table" and saved.MissingItems or nil
end
local cursorFlags={"CursorHasItem","CursorHasSpell","CursorHasMacro"}
local function CursorOccupied(api)
    local fake=api.SASFakeDragFrame
    if (type(fake)=="table" or type(fake)=="userdata") and (fake.Action or fake.Bar) then return true end
    local read=Function(api,"GetCursorInfo")
    if read and read() then return true end
    for _,name in ipairs(cursorFlags) do
        local check=Function(api,name)
        if check and Enabled(check()) then return true end
    end
    local money=Function(api,"GetCursorMoney")
    return money and Nonnegative(money())>0 or false
end

local function ReadCooldown(api, slot, target)
    target.cooldownStart, target.cooldownDuration, target.cooldownEnabled = 0, 0, false
    if not Enabled(target.hasAction) then return target end
    local getCooldown = Function(api, "GetActionCooldown")
    if getCooldown then
        local start, duration, enabled = getCooldown(slot)
        target.cooldownStart, target.cooldownDuration = Nonnegative(start), Nonnegative(duration)
        target.cooldownEnabled = Enabled(enabled)
    end
    return target
end

local function ReadUsability(api, slot, target)
    target.count, target.usable, target.noMana = 0, false, false
    if not Enabled(target.hasAction) then return target end
    local getCount = Function(api, "GetActionCount")
    local isUsable = Function(api, "IsUsableAction")
    local consumable = Function(api, "IsConsumableAction")
    if getCount and (not consumable or Enabled(consumable(slot))) then target.count = floor(Nonnegative(getCount(slot))) end
    if isUsable then
        local usable, noMana = isUsable(slot)
        target.usable, target.noMana = Enabled(usable), Enabled(noMana)
    end
    return target
end

local function ReadState(api, slot, target)
    target.current, target.autoRepeat = false, false
    if not Enabled(target.hasAction) then return target end
    local isCurrent = Function(api, "IsCurrentAction")
    local isAutoRepeat = Function(api, "IsAutoRepeatAction")
    if isCurrent then target.current = Enabled(isCurrent(slot)) end
    if isAutoRepeat then target.autoRepeat = Enabled(isAutoRepeat(slot)) end
    return target
end

local function ValidatePartial(slot, target)
    if not ValidIndex(slot, 120) then return false, "invalid-slot" end
    if type(target) ~= "table" then return false, "invalid-target" end
    return true
end

-- Keep the adapter table, not original function pointers: macro addons may
-- replace client APIs after this service is created. The controller supplies
-- and restores the current button's global `this` around hooked API calls.
-- Injected adapters remain isolated from globals.
function ActionService.Create(api)
    api = api or _G
    local service = {}
    local pending
    local macro = Bars.Services.MacroActionService and Bars.Services.MacroActionService.Create(api)

    function service.Read(slot, target)
        if not ValidIndex(slot, 120) then return nil, "invalid-slot" end
        if target ~= nil and type(target) ~= "table" then return nil, "invalid-target" end
        target = target or {}
        local hasAction = Function(api, "HasAction")
        local present = hasAction and Enabled(hasAction(slot)) or false
        target.hasAction = present
        target.texture, target.macroName = nil, nil
        if present then
            local getTexture = Function(api, "GetActionTexture")
            if getTexture then target.texture = getTexture(slot) end
            local getText = Function(api, "GetActionText")
            if getText then
                local name = getText(slot)
                if type(name) == "string" and name ~= "" then target.macroName = name end
            end
        end
        ReadUsability(api, slot, target)
        ReadState(api, slot, target)
        if macro then
            local resolved = macro.ReadCooldown(slot, target, target.macroName or false)
            if resolved then return resolved end
        end
        ReadCooldown(api, slot, target)
        if macro then return macro.Apply(slot, target, nil, target.macroName or false) end
        return target
    end

    function service.ReadCooldown(slot, target)
        local valid, reason = ValidatePartial(slot, target)
        if not valid then return nil, reason end
        if macro then
            local resolved = macro.ReadCooldown(slot, target)
            if resolved then return resolved end
        end
        ReadCooldown(api, slot, target)
        if macro then return macro.Apply(slot, target, true) end
        return target
    end

    function service.ReadUsability(slot, target)
        local valid, reason = ValidatePartial(slot, target)
        if not valid then return nil, reason end
        ReadUsability(api, slot, target)
        if macro then return macro.Apply(slot, target) end
        return target
    end

    function service.ReadAvailability(slot, target)
        local valid, reason = ValidatePartial(slot, target)
        if not valid then return nil, reason end
        ReadUsability(api, slot, target)
        if macro then
            local resolved = macro.ReadCooldown(slot, target)
            if resolved then return resolved end
        end
        ReadCooldown(api, slot, target)
        if macro then return macro.Apply(slot, target, "texture") end
        return target
    end

    function service.ReadState(slot, target)
        local valid, reason = ValidatePartial(slot, target)
        if not valid then return nil, reason end
        return ReadState(api, slot, target)
    end

    function service.Use(slot, checkCursor, selfCast)
        if not ValidIndex(slot, 120) then return false, "invalid-slot" end
        local useAction = Function(api, "UseAction")
        if not useAction then return false, "unavailable-api" end
        local saveMacro = Function(api, "MacroFrame_SaveMacro")
        if saveMacro then saveMacro() end
        useAction(slot, Enabled(checkCursor) and 1 or 0, Enabled(selfCast) and 1 or nil)
        return true
    end

    function service.Pickup(slot)
        if not ValidIndex(slot, 120) then return false, "invalid-slot" end
        pending=nil
        local missing=Function(api,"SAS_GetMissingItemInfo")
        local item=missing and missing(slot)
        if item then
            if CursorOccupied(api) then return false,"Finish the current cursor action before moving a missing item." end
            -- SAS represents absent items in its public saved-data map, not
            -- in the native action table. Its PickupAction hook deletes them.
            local map=MissingMap(api)
            local nativeHas=Function(api,"SAS_original_HasAction")
            if type(map)~="table" or map[slot]~=item or type(item)~="string" or not nativeHas then
                return false,"SimpleActionSets missing-item ownership is unavailable."
            end
            if Enabled(nativeHas(slot)) then return false,"The missing item was replaced by a native action." end
            local texture=Function(api,"GetActionTexture")
            local path=texture and texture(slot)
            if type(path)~="string" or path=="" then return false,"The missing-item icon is unavailable." end
            pending={slot=slot,item=item,map=map,texture=path}
            return true
        end
        local pickupAction = Function(api, "PickupAction")
        if not pickupAction then return false, "unavailable-api" end
        pickupAction(slot)
        return true
    end

    function service.Place(slot)
        if not ValidIndex(slot, 120) then return false, "invalid-slot" end
        if pending then
            local drag=pending
            if slot==drag.slot then pending=nil;return true end
            local missing=Function(api,"SAS_GetMissingItemInfo")
            if not missing or MissingMap(api)~=drag.map or missing(drag.slot)~=drag.item or drag.map[drag.slot]~=drag.item then
                return false,"The dragged missing item changed before drop."
            end
            if CursorOccupied(api) then return false,"The native cursor changed before the missing item was dropped." end
            local pickup,place,nativeHas=Function(api,"PickupAction"),Function(api,"PlaceAction"),Function(api,"SAS_original_HasAction")
            if not pickup or not place or not nativeHas then return false,"Missing-item drop APIs are unavailable." end
            if Enabled(nativeHas(drag.slot)) then return false,"The source was replaced by a native action before drop." end
            local displaced=drag.map[slot]
            local native=Enabled(nativeHas(slot))
            if displaced and native then return false,"The destination has conflicting native and missing-item owners." end
            local caller,callerEvent,callerArg=this,event,arg1
            local function Native(callback,index)
                this,event,arg1=caller,callerEvent,callerArg
                if callback(index)==false then error("The client declined the missing-item action transfer.") end
                this,event,arg1=caller,callerEvent,callerArg
            end
            local function Move()
                drag.map[drag.slot],drag.map[slot]=displaced,nil
                if native then
                    Native(pickup,slot);Native(place,drag.slot)
                    if not Enabled(nativeHas(drag.slot)) then error("The displaced native action was not placed.") end
                end
                drag.map[slot]=drag.item
            end
            local ok,reason=pcall(Move)
            if not ok then
                local restored,failure=pcall(function()
                    if native then
                        if Enabled(nativeHas(drag.slot)) then Native(pickup,drag.slot) end
                        if not Enabled(nativeHas(slot)) then Native(place,slot) end
                        if not Enabled(nativeHas(slot)) or Enabled(nativeHas(drag.slot)) then error("Native action restoration did not settle.") end
                    end
                end)
                drag.map[drag.slot],drag.map[slot]=drag.item,displaced
                this,event,arg1=caller,callerEvent,callerArg
                return false,tostring(reason)..(not restored and " Restoration: "..tostring(failure) or "")
            end
            this,event,arg1=caller,callerEvent,callerArg
            pending=nil;return true
        end
        local placeAction = Function(api, "PlaceAction")
        if not placeAction then return false, "unavailable-api" end
        placeAction(slot)
        return true
    end

    function service.GetPendingPickup() return pending and pending.slot,pending and pending.texture end
    function service.CancelPickup() pending=nil;return true end

    function service.ReadCursorGrid()
        -- The 1.12 client maintains this counter even while the native bar is
        -- hidden. Seed missed SHOWGRID/HIDEGRID events when BAB resumes during
        -- a cursor gesture; reading the counter never takes native ownership.
        local button = api.ActionButton1
        if type(button) ~= "table" then return 0 end
        local depth = button.showgrid
        if type(depth) ~= "number" or depth ~= depth or depth < 0 or depth >= 1e300 or depth ~= floor(depth) then return 0 end
        return depth
    end

    function service.GetBindingKeys(index, barId)
        if not ValidIndex(index, 12) then return nil, nil, "invalid-button" end
        if barId ~= nil and not Bars.Services.BarConfig.ValidID(barId) then return nil, nil, "invalid-bar" end
        local getBindingKey = Function(api, "GetBindingKey")
        if not getBindingKey then return nil, nil, "unavailable-api" end
        local command = Bars.Services.BindingService.Command(barId or 1, index)
        return getBindingKey(command)
    end

    function service.InCombat()
        local inCombat = Function(api, "UnitAffectingCombat")
        return inCombat and Enabled(inCombat("player")) or false
    end

    service.IsBusy = service.InCombat
    if macro then
        service.Tooltip, service.LeaveTooltip = macro.Tooltip, macro.LeaveTooltip
        service.EnableMacroEvents, service.DisableMacroEvents = macro.Enable, macro.Disable
        service.RefreshMacroProvider = macro.RefreshProvider
    end
    return service
end
