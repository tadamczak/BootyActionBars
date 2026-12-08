local Bars = BootyActionBars
local Groups = {}
Bars.Modules.BarGroups = Groups
local Merging, UI = Bars.Services.BarMerging, Bars.UI.ComponentsAPI
local state = {links = {}, extents = {}, decorations = {}}

local function View(id)
    if type(id) == "string" then return Bars.Modules.NativeUtilityBars.GetView(id) end
    if id == 7 or id == 8 then return Bars.Modules.SpecialBars.GetView(id) end
    local engine = Bars.Core.Engine.GetState()
    local owner = engine.mergeOwners[id] or id
    return engine.views[owner]
end
local function Decoration(view,descriptor)
    local owner=view.id
    local module=type(owner)=="string" and Bars.Modules.NativeUtilityBars or Bars.Modules.ButtonAppearance
    local ok,reason=module.SetDecorationGroup(view,descriptor)
    if ok==false then error(reason) end
end
local function Level(view)
    local level=view.frame:GetFrameLevel()
    for _,button in ipairs(view.layoutButtons or view.buttons or {}) do
        level=math.max(level,button:GetFrameLevel(),button.cooldown and button.cooldown:GetFrameLevel() or 0,
            button.cooldownTextHolder and button.cooldownTextHolder:GetFrameLevel() or 0)
    end
    for _,record in ipairs(view.records or {}) do level=math.max(level,record.frame:GetFrameLevel()) end
    return level
end
local function Capture(frame)
    local result = {frame = frame, points = {}}
    for index = 1, frame:GetNumPoints() do
        local point, relative, anchor, x, y = frame:GetPoint(index)
        result.points[index] = {point, relative, anchor, x, y}
    end
    return result
end
local function Restore(record)
    local frame = record.frame
    if frame:ClearAllPoints() == false then error("Group anchor reset was declined.") end
    for _, point in ipairs(record.points) do if frame:SetPoint(point[1], point[2], point[3], point[4], point[5]) == false then error("Group anchor restoration was declined.") end end
    if record.width then
        if frame:SetWidth(record.width) == false or frame:SetHeight(record.height) == false then error("Group handle restoration was declined.") end
    end
end
local function Extent(id, view, width, height, left, top)
    if type(id) == "string" then
        if view.handle then
            if view.handle:ClearAllPoints() == false or view.handle:SetPoint("TOPLEFT", view.frame, "TOPLEFT", left or 0, -(top or 0)) == false
                or view.handle:SetWidth(width) == false or view.handle:SetHeight(height) == false then error("Merged utility handle sizing was declined.") end
        end
    else
        local ok, failure = Bars.Modules.Editor.SetGroupExtent(id, width, height, left, top)
        if ok == false then error(failure) end
    end
end
function Groups.Configure(store)
    local ok, failure = Merging.Validate(store and store.barMerges)
    if not ok then return false, failure end
    ok, failure = Merging.ValidateOverrides(store and store.mergeStyleOverrides)
    if not ok then return false, failure end
    ok, failure = Merging.ValidateSides(store and store.mergeSides)
    if not ok then return false, failure end
    state.store = store; return true
end
function Groups.Release()
    local oldThis, oldEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9 = this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
    local failure
    for frame, record in pairs(state.links) do
        local ok, reason = pcall(Restore, record)
        if ok then state.links[frame] = nil else failure = failure or tostring(reason) end
    end
    for view in pairs(state.decorations) do
        local ok,reason=pcall(Decoration,view,nil)
        if ok then state.decorations[view]=nil else failure=failure or tostring(reason) end
    end
    for id, view in pairs(state.extents) do
        local ok, reason = pcall(Extent, id, view, view.frame:GetWidth(), view.frame:GetHeight())
        if ok then state.extents[id] = nil else failure = failure or tostring(reason) end
    end
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = oldThis, oldEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
    return failure == nil, failure
end
local function Refresh()
    if not state.store or not Bars.Core.Engine.GetState().active then return Groups.Release() end
    if not state.store.barMerges or not next(state.store.barMerges) then return Groups.Release() end
    local plans, extents, seen, decorations = {}, {}, {}, {}
    for _, id in ipairs(Merging.IDs) do
        if state.store.barMerges and state.store.barMerges[id] then
            local primary = View(id)
            if not primary and type(id) == "number" then
                local failure; primary, failure = Bars.Modules.Editor.GetGroupAnchor(id)
                if not primary then return false, failure end
            end
            if primary then
                if type(id) == "number" and not primary.frame:IsVisible() then
                    local applied, reason = Bars.Modules.Editor.ApplyView(primary, true)
                    if not applied then return false, reason end
                end
                local frame, members = primary.frame, Merging.Members(state.store.barMerges, id)
                local scale = frame:GetScale()
                local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
                local left, top, right, bottom = 0, 0, width, height
                local gap = (primary.layoutDrawing and primary.layoutDrawing.spacing or primary.preferences and primary.preferences.spacing or 4) * scale
                local groupViews={primary};local groupLevel=Level(primary)
                seen[frame] = true
                for index = 2, table.getn(members) do
                    local child = View(members[index])
                    if child and not seen[child.frame] and child.frame:IsVisible() then
                        seen[child.frame] = true
                        table.insert(groupViews,child);groupLevel=math.max(groupLevel,Level(child))
                        local childScale = child.frame:GetScale()
                        local childWidth, childHeight = child.frame:GetWidth() * childScale, child.frame:GetHeight() * childScale
                        local side = state.store.mergeSides and state.store.mergeSides[members[index]] or "bottom"
                        local x, y = 0, bottom + gap
                        if side == "top" then y = top - gap - childHeight
                        elseif side == "left" then x, y = left - gap - childWidth, 0
                        elseif side == "right" then x, y = right + gap, 0 end
                        plans[table.getn(plans) + 1] = {frame = child.frame, primary = frame, left = x, top = y, scale = childScale}
                        left, top = math.min(left, x), math.min(top, y)
                        right, bottom = math.max(right, x + childWidth), math.max(bottom, y + childHeight)
                    end
                end
                extents[id] = {view = primary, primary=primary, level=groupLevel, width = (right - left) / scale, height = (bottom - top) / scale, left = left / scale, top = top / scale}
                for _,member in ipairs(groupViews) do decorations[member]=extents[id] end
            end
        end
    end
    local snapshots, linked, previousDecorations = {}, {}, {}
    for view in pairs(decorations) do previousDecorations[view]={value=view.decorationGroup} end
    for view in pairs(state.decorations) do if not previousDecorations[view] then previousDecorations[view]={value=view.decorationGroup} end end
    for _, plan in ipairs(plans) do
        snapshots[plan.frame] = Capture(plan.frame)
        linked[plan.frame] = true
    end
    for frame, record in pairs(state.links) do if not linked[frame] then snapshots[frame] = Capture(frame) end end
    local function CaptureHandle(id, view)
        local handle = type(id) == "string" and view.handle or Bars.Modules.Editor.GetGroupHandle(id)
        if handle and not snapshots[handle] then
            local record = Capture(handle); record.width, record.height = handle:GetWidth(), handle:GetHeight()
            snapshots[handle] = record
        end
    end
    for id, previous in pairs(state.extents) do CaptureHandle(id, previous) end
    for id, value in pairs(extents) do CaptureHandle(id, value.view) end
    local ok, failure = pcall(function()
        for frame, record in pairs(state.links) do if not linked[frame] then Restore(record) end end
        for _, plan in ipairs(plans) do
            local frame = plan.frame
            if frame:ClearAllPoints() == false or frame:SetPoint("TOPLEFT", plan.primary, "TOPLEFT", plan.left / plan.scale, -plan.top / plan.scale) == false then error("Merged bar positioning was declined.") end
            local point, relative, anchor, x, y = frame:GetPoint(1)
            if point ~= "TOPLEFT" or relative ~= plan.primary or anchor ~= "TOPLEFT" or math.abs(x - plan.left / plan.scale) > 0.001 or math.abs(y + plan.top / plan.scale) > 0.001 then error("Merged bar positioning did not apply.") end
        end
        for id, previous in pairs(state.extents) do
            if not extents[id] then Extent(id, previous, previous.frame:GetWidth(), previous.frame:GetHeight()) end
        end
        for id, value in pairs(extents) do Extent(id, value.view, value.width, value.height, value.left, value.top) end
        for view in pairs(state.decorations) do if not decorations[view] then Decoration(view,nil) end end
        for view,descriptor in pairs(decorations) do Decoration(view,descriptor) end
    end)
    if not ok then
        local restoration
        for view,record in pairs(previousDecorations) do local restored,reason=pcall(Decoration,view,record.value);if not restored then restoration=restoration or tostring(reason) end end
        for _, record in pairs(snapshots) do local restored, reason = pcall(Restore, record); if not restored then restoration = restoration or tostring(reason) end end
        return false, tostring(failure) .. (restoration and " Restoration: " .. restoration or "")
    end
    for frame in pairs(state.links) do if not linked[frame] then state.links[frame] = nil end end
    for _, plan in ipairs(plans) do if not state.links[plan.frame] then state.links[plan.frame] = snapshots[plan.frame] end end
    for view in pairs(state.decorations) do state.decorations[view]=nil end
    for view in pairs(decorations) do state.decorations[view]=true end
    for id in pairs(state.extents) do state.extents[id] = nil end
    for id, value in pairs(extents) do state.extents[id] = value.view end
    return true
end
function Groups.Refresh()
    if state.busy then return true end
    state.busy = true
    local oldThis, oldEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9 = this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
    local ran, ok, failure = pcall(Refresh)
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = oldThis, oldEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
    state.busy = nil
    if not ran then return false, tostring(ok) end
    return ok, failure
end
