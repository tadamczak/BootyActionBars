local Bars = BootyActionBars
local UI, Layout = Bars.UI.ComponentsAPI, Bars.Services.UtilityLayout
local Screen = {}
Bars.Modules.NativeUtilityScreen = Screen
local pooled = {}
local function Enabled(value) return value ~= nil and value ~= false and value ~= 0 end
function Screen.Create(options)
    if pooled[options.id] then pooled[options.id].initialize(); return pooled[options.id].api end
    local group = {id = options.id, frame = UI.CreateContainer("BootyActionBarsUtility_" .. options.id, UIParent)}
    local Failure = options.failure
local function Call(callback, owner, first, second, third, fourth, fifth)
    local previousThis, previousEvent, previousArg = this, event, arg1
    local ok, failure = pcall(callback, owner, first, second, third, fourth, fifth)
    this, event, arg1 = previousThis, previousEvent, previousArg
    if not ok then Failure(failure) end
    return ok, failure
end
local artworkFields = Layout.ArtworkFields
local paintFields = {"path", "x", "y", "width", "height", "left", "right", "top", "bottom", "rotated", "foreground"}
local function CopyFields(source, target, fields)
    for _, key in ipairs(fields) do target[key] = source[key] end
end
local function SameArtwork(first, second)
    for _, key in ipairs(artworkFields) do if first[key] ~= second[key] then return false end end
    return true
end
local function ArtworkVisibility(texture, shown, repair)
    if not repair and texture.utilityArtReady and texture.utilityArtShown == shown then return end
    texture.utilityArtReady = false
    if shown then texture:Show() else texture:Hide() end
    if Enabled(texture:IsShown()) ~= shown then error("Native utility artwork visibility was declined.") end
    texture.utilityArtShown, texture.utilityArtReady = shown, true
end
local function Foreground(group)
    local art, frame = group.artwork, group.frame
    if not art.foreground then art.foreground = UI.CreateContainer(nil, frame) end
    if not art.foregroundReady then art.foreground:EnableMouse(false);art.foreground:SetAllPoints(frame);art.foreground:SetFrameStrata("MEDIUM");art.foregroundReady=true end
    local level = frame:GetFrameLevel()
    level = math.max(level, options.nativeLevel())
    local wanted=math.max(level,group.decorationGroup and group.decorationGroup.level or 0)+4
    if art.foregroundLevel~=wanted then art.foreground:SetFrameLevel(wanted);art.foregroundLevel=wanted end
    return art.foreground
end
local function ArtworkGeometry(texture, group, paint)
    local frame = group.frame
    if paint.foreground then Foreground(group) end
    texture.utilityArtReady = false
    texture.utilityArtPaintComplete = false
    if UI.SetTextureSource(texture, paint.path) == false then error("Native utility artwork texture is unavailable.") end
    local coordinates
    if paint.rotated then
        coordinates = UI.SetTextureCoordinates(texture, paint.left, paint.bottom, paint.right, paint.bottom,
            paint.left, paint.top, paint.right, paint.top)
    else coordinates = UI.SetTextureCoordinates(texture, paint.left, paint.right, paint.top, paint.bottom) end
    if coordinates == false then error("Native utility artwork coordinates were declined.") end
    if texture:ClearAllPoints() == false or texture:SetPoint("TOPLEFT", frame, "TOPLEFT", paint.x, -paint.y) == false then
        error("Native utility artwork anchors were declined.")
    end
    if texture:SetWidth(paint.width) == false or texture:SetHeight(paint.height) == false then
        error("Native utility artwork dimensions were declined.")
    end
end
local function ArtworkPiece(group, scene, index, repair, cleanup, frontIndex, edgeIndex)
    local art = group.artwork
    local foreground = frontIndex or edgeIndex
    local shown = scene.shown and (edgeIndex and scene.edgeForeground and edgeIndex <= (scene.edgeCount or 0)
        or not edgeIndex and frontIndex and frontIndex <= (scene.frontCount or 0)
        or not foreground and index <= (scene.regularCount or scene.count)
            and not (scene.edgeForeground and index > scene.backingCount and index <= scene.backingCount + scene.edgeCount))
    shown = shown == true
    local pool, slot = edgeIndex and art.edgePieces or frontIndex and art.frontPieces or art.pieces, edgeIndex or frontIndex or index
    local texture = pool[slot]
    if shown and not texture then
        texture = UI.CreateTexture(foreground and Foreground(group) or group.frame, nil, frontIndex and "OVERLAY" or "BACKGROUND")
        texture.utilityArtPaint, texture.utilityArtCommittedPaint = {}, {}
        pool[slot] = texture
        if not foreground then art.regularCapacity = math.max(art.regularCapacity or 0,index) end
    end
    if not texture then return end
    local paint
    if shown then
        paint = texture.utilityArtPaint
        Layout.ArtworkPiece(scene, index, paint)
    elseif repair and texture.utilityArtHasPaint then paint = texture.utilityArtCommittedPaint end
    if cleanup then
        local ok, reason = true
        if paint then ok, reason = pcall(ArtworkGeometry, texture, group, paint) end
        local visible, failure = pcall(ArtworkVisibility, texture, shown, true)
        if not ok then error(reason) elseif not visible then error(failure) end
    else
        if paint then ArtworkGeometry(texture, group, paint) end
        ArtworkVisibility(texture, shown, repair)
    end
    if paint and paint ~= texture.utilityArtPaint then CopyFields(paint, texture.utilityArtPaint, paintFields) end
    if paint then texture.utilityArtPaintComplete = true end
end
local function DrawArtwork(group, scene, repair, cleanup)
    local failure
    -- Foreground edges leave intentional holes in the body/socket pool.
    -- Track its largest allocated slot so shrinking and rollback hide every region.
    for index = 1, math.max(scene.regularCount or scene.count or 0, group.artwork.regularCapacity or 0) do
        local ok, reason = pcall(ArtworkPiece, group, scene, index, repair, cleanup)
        if not ok then if not cleanup then error(reason) end; failure = failure or reason end
    end
    for index = 1, math.max(scene.edgeCount or 0, table.getn(group.artwork.edgePieces)) do
        local ok, reason = pcall(ArtworkPiece, group, scene, (scene.backingCount or 0) + index, repair, cleanup, nil, index)
        if not ok then if not cleanup then error(reason) end; failure = failure or reason end
    end
    for index = 1, 4 do
        local ok, reason = pcall(ArtworkPiece, group, scene, (scene.regularCount or 0) + index, repair, cleanup, index)
        if not ok then if not cleanup then error(reason) end; failure = failure or reason end
    end
    return failure == nil, failure
end
local function HideArtwork(group)
    local art = group.artwork
    if not art then return end
    local savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9 = this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
    art.ready = false
    for _, texture in pairs(art.pieces) do
        Call(ArtworkVisibility, texture, false, false)
    end
    for _, texture in ipairs(art.frontPieces) do Call(ArtworkVisibility, texture, false, false) end
    for _, texture in ipairs(art.edgePieces) do Call(ArtworkVisibility, texture, false, false) end
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
end
local function PaintArtwork(group, wanted)
    local art = group.artwork
    local value = group.preferences
    local shown = wanted and (value.nativeBackground or value.nativeBorder or value.nativeSlotArtwork or Bars.Services.NativeDecorationLayout.HasOrnaments(value))
    if not art and not shown then return end
    if not art then
        art = {pieces = {}, frontPieces = {}, edgePieces = {}, current = {}, committed = {}, off = {id = group.id, shown = false, count = 0}}
        group.artwork = art
    end
    local scene, failure = Layout.ResolveArtwork(group.id, group.preferences, group.width, group.height, shown, art.current)
    if not scene then error(failure) end
    local merged=group.decorationGroup
    if merged and merged.primaryID~=group.id then
        scene.backingCount,scene.edgeCount,scene.frontCount,scene.gryphons=0,0,0,"none"
        scene.topOrnament,scene.bottomOrnament="none","none"
    elseif merged then
        Bars.Services.NativeDecorationLayout.ExtendGroup(scene,merged,value.nativeTextureScalePct,value.nativeBackground)
        if scene.edgeCount > 0 then scene.edgeCount = Bars.Services.NativeDecorationLayout.EdgeCount(scene) end
    end
    scene.regularCount=scene.backingCount+scene.edgeCount+scene.slotCount;scene.count=scene.regularCount+scene.frontCount
    if art.foreground then Foreground(group) end
    if art.ready and SameArtwork(scene, art.committed) then return end
    local previous = art.hasCommitted and art.committed or art.off
    local savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9 = this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
    art.ready = false
    local ok, reason = pcall(DrawArtwork, group, scene, false, false)
    if not ok then
        local restored, failure = DrawArtwork(group, previous, true, true)
        art.ready = restored and art.hasCommitted == true
        this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
        if not restored then reason = tostring(reason) .. "; utility artwork restoration failed: " .. tostring(failure) end
        error(reason)
    end
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
    for _, texture in pairs(art.pieces) do
        if texture.utilityArtPaintComplete and texture.utilityArtPaint.path then
            CopyFields(texture.utilityArtPaint, texture.utilityArtCommittedPaint, paintFields); texture.utilityArtHasPaint = true
        end
    end
    for _, texture in ipairs(art.frontPieces) do
        if texture.utilityArtPaintComplete and texture.utilityArtPaint.path then
            CopyFields(texture.utilityArtPaint, texture.utilityArtCommittedPaint, paintFields); texture.utilityArtHasPaint = true
        end
    end
    for _, texture in ipairs(art.edgePieces) do
        if texture.utilityArtPaintComplete and texture.utilityArtPaint.path then
            CopyFields(texture.utilityArtPaint, texture.utilityArtCommittedPaint, paintFields); texture.utilityArtHasPaint = true
        end
    end
    CopyFields(scene, art.committed, artworkFields); art.ready, art.hasCommitted = true, true
end

    local frame = group.frame
    local api = {id = options.id}
    function api:GetFrame() return group.frame end
    function api:Show() return group.frame:Show() end
    function api:Hide() return group.frame:Hide() end
    function api:StartMoving() return group.frame:StartMoving() end
    function api:StopMoving() return group.frame:StopMovingOrSizing() end
    function api:GetCenter() return group.frame:GetCenter() end
    function api:GetEffectiveScale() return group.frame:GetEffectiveScale() end
    function api:SetGeometry(preferences, xp, reputation)
        local definition = Layout.Definition(group.id)
        local columns = math.min(preferences.columns, definition.count)
        local rows = math.ceil(definition.count / columns)
        local width = columns * (definition.visualWidth or definition.width) + math.max(0, columns - 1) * preferences.spacing
        local height = rows * (definition.visualHeight or definition.height) + math.max(0, rows - 1) * preferences.spacing
        if group.id == "experience" then height = definition.rowHeight * (xp and reputation and 2 or 1) end
        local screenWidth, screenHeight = UI.GetFrameSpan(UIParent)
        local drawing, failure = Layout.Resolve(preferences, width, height, screenWidth, screenHeight)
        if not drawing then error(failure) end
        group.width, group.height, group.preferences = width, height, preferences
        frame:SetWidth(width); frame:SetHeight(height); frame:SetScale(drawing.scale)
        frame:ClearAllPoints(); frame:SetPoint("CENTER", UIParent, "CENTER", drawing.anchorX, drawing.anchorY)
        return width, height
    end
    function api:Paint(wanted) group.presentationActive = wanted == true; return PaintArtwork(group, wanted) end
    function api:HideArtwork() return HideArtwork(group) end
    function api:HideHandle() if group.handle then return group.handle:Hide() end end
    function api:SetEditing(wanted, label, leased)
        if not wanted then
            if group.handle then group.handle:Hide() end
            if not leased then frame:Hide() end
            return
        end
        local handle = group.handle
        if not handle then
            handle = UI.CreateControl("BootyActionBarsUtility_" .. group.id .. "MoveHandle", frame)
            group.handle = handle
            handle:EnableMouse(true); handle:RegisterForDrag("LeftButton")
            handle:SetFrameStrata("DIALOG"); handle:SetFrameLevel(frame:GetFrameLevel() + 50)
            handle:SetScript("OnDragStart", options.dragStart); handle:SetScript("OnDragStop", options.dragStop); handle:SetScript("OnHide", options.dragHidden)
            UI.SetProjectButtonOutline(handle, true)
            group.label = UI.CreateComponentLabel(handle, Layout.Name(group.id), "white")
            group.label:SetPoint("CENTER", handle, "CENTER", 0, 0)
        end
        handle:SetAllPoints(frame)
        if label then group.label:Show() else group.label:Hide() end
        frame:Show(); handle:Show()
    end
    function api:ObserveExperience(first, second)
        if group.id ~= "experience" then return end
        local observers = group.experienceObservers
        if not observers then observers = {}; group.experienceObservers = observers end
        for index = 1, 2 do
            local parent = index == 1 and first or second
            local observer = observers[index]
            if not observer then observer = UI.CreateContainer(nil, parent); observers[index] = observer end
            if not observer.experienceReady then
                if observer:SetParent(parent) == false or observer:EnableMouse(false) == false
                    or observer:GetParent() ~= parent then error("Experience visibility observer parent was declined.") end
                if observer:SetScript("OnShow", options.experienceChanged) == false or observer:SetScript("OnHide", options.experienceChanged) == false
                    or observer:Show() == false then error("Experience visibility observer was declined.") end
                observer.experienceReady = true
            end
        end
    end
    function api:DetachObservers()
        for _, observer in ipairs(group.experienceObservers or {}) do
            observer.experienceReady = nil
            local ok, accepted = Call(observer.SetScript, observer, "OnShow", nil)
            if ok and accepted == false then Failure("Experience observer Show callback cleanup was declined.") end
            ok, accepted = Call(observer.SetScript, observer, "OnHide", nil)
            if ok and accepted == false then Failure("Experience observer Hide callback cleanup was declined.") end
            ok, accepted = Call(observer.Hide, observer)
            if ok and accepted == false then Failure("Experience observer hiding was declined.") end
        end
    end
    function api:SetDecorationGroup(descriptor)
        local previous = group.decorationGroup; group.decorationGroup = descriptor
        local ok, reason = pcall(PaintArtwork, group, group.presentationActive == true)
        if not ok then
            group.decorationGroup = previous
            local restored, failure = pcall(PaintArtwork, group, group.presentationActive == true)
            return false, tostring(reason) .. (not restored and " Restoration: " .. tostring(failure) or "")
        end
        return true
    end
    function api:GetLayoutSurface() return group.layoutSurface end
    local initialized = false
    local function Initialize()
        if initialized then return end
        local ok, reason = pcall(function()
    frame:Hide(); frame:SetMovable(true)
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    if frame.SetUserPlaced then frame:SetUserPlaced(false) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(false) end
    frame:SetFrameStrata("LOW")
    group.layoutSurface = Bars.APIs.BarSurface.Create({id = group.id, frame = frame,
        getSpacing = function() return group.preferences and group.preferences.spacing or 4 end,
        getDecoration = function() return group.decorationGroup end,
        setDecoration = function(value) return api:SetDecorationGroup(value) end,
        getHandle = function() return group.handle end,
        getLevel = function() return math.max(frame:GetFrameLevel(), options.nativeLevel()) end,
        setExtent = function(width, height, left, top)
            local handle = group.handle
            if handle and (handle:ClearAllPoints() == false or handle:SetPoint("TOPLEFT", frame, "TOPLEFT", left or 0, -(top or 0)) == false
                or handle:SetWidth(width) == false or handle:SetHeight(height) == false) then error("Merged utility handle sizing was declined.") end
            return true
        end})

        end)
        if not ok then
            local hidden, failure = pcall(frame.Hide, frame)
            if not hidden then reason = tostring(reason) .. " Cleanup: " .. tostring(failure) end
            error(reason, 0)
        end
        initialized = true
    end
    pooled[options.id] = {api = api, initialize = Initialize}
    Initialize()
    return api
end
local Create = Screen.Create
function Screen.Create(options)
    local savedThis, savedEvent, savedArg = this, event, arg1
    local ok, api = pcall(Create, options)
    this, event, arg1 = savedThis, savedEvent, savedArg
    if not ok then error(api, 0) end
    return api
end
Bars.APIs.NativeUtilityScreen = {Create = Screen.Create}
