local Bars = BootyActionBars
local UI = Bars.UI.ComponentsAPI
local Appearance = {}
Bars.Modules.ButtonAppearance = Appearance
local NativeLayout = Bars.Services.NativeDecorationLayout
local buttonTargets = setmetatable({}, {__mode = "k"})
local buttonStates = setmetatable({}, {__mode = "k"})
local targetStates = setmetatable({}, {__mode = "k"})
local function Controls(button) return buttonStates[button].controls end
local fields = {"hoverMode", "hoverSize", "hoverBackgroundShadow", "hoverBorderShadow", "hoverBorder", "hoverBorderSize", "hoverRadius",
    "barBorderTexture", "barBackgroundTexture", "buttonBackgroundTexture", "showButtonBorder", "borderSize", "borderRadius", "buttonRadius", "buttonBackground", "nativeTexture", "nativeBackground", "nativeBorder", "nativeSlotArtwork",
    "nativeTextureScalePct", "nativeBorderScalePct", "nativeButtonScalePct", "gryphons", "gryphonScalePct", "gryphonLeftX", "gryphonLeftY", "gryphonRightX", "gryphonRightY", "columns", "spacing", "iconZoomPct", "clickNative", "clickHighlight", "clickBorder", "clickBorderSize", "clickHighlightSize", "clickHighlightRadius", "clickOutlineSize", "clickOutlineRadius"}
for _, prefix in ipairs({"rangeIn", "rangeOut", "hover", "border", "titleText", "hotkeyText", "countText", "macroText", "clickHighlight", "clickOutline"}) do
    for _, channel in ipairs({"R", "G", "B", "A"}) do table.insert(fields, prefix .. channel) end
end
local borderFields = {hoverMode = true, hoverBorder = true, hoverSize = true, hoverBorderSize = true, hoverRadius = true, showButtonBorder = true, borderSize = true, borderRadius = true, buttonRadius = true,
    hoverR = true, hoverG = true, hoverB = true, hoverA = true, borderR = true, borderG = true, borderB = true, borderA = true}
local hoverFields = {hoverMode = true, hoverSize = true, hoverBackgroundShadow = true, hoverBorderShadow = true,
    hoverBorder = true, hoverBorderSize = true, hoverRadius = true, hoverR = true, hoverG = true, hoverB = true, hoverA = true}
local legacyHover = {}
for _, prefix in ipairs({"hoverBackground", "hoverShadow", "hoverOutline"}) do
    for _, suffix in ipairs({"Size", "Radius", "R", "G", "B", "A"}) do
        local key = prefix .. suffix
        table.insert(fields, key); hoverFields[key] = true
        if prefix == "hoverOutline" then borderFields[key] = true end
        legacyHover[key] = "hover" .. suffix
    end
end
local sides = {"left", "right", "top", "bottom"}
for _, key in ipairs(NativeLayout.OrnamentKeys) do table.insert(fields,key) end
local function Style(target, drawing)
    local style = target.buttonAppearance
    if not style then
        style = {borderColor = {}, hoverColor = {}, hoverOutlineColor = {}, borderRevision = 0, hoverRevision = 0}
        target.buttonAppearance = style
    end
    local borderChanged, hoverChanged = false, false
    for _, key in ipairs(fields) do
        local value = drawing and drawing[key]
        if value == nil then
            if legacyHover[key] then
                value = drawing and drawing[legacyHover[key]]
                if value == nil then value = Bars.Services.BarLayout.DefaultValue(legacyHover[key]) end
            elseif key == "nativeSlotArtwork" then value = drawing and drawing.nativeTexture == true and drawing.nativeTextureBackground ~= false or false
            elseif key == "nativeBackground" or key == "nativeBorder" then value = drawing and drawing.nativeTexture == true or false
            elseif key == "nativeButtonScalePct" or key == "nativeBorderScalePct" then value = drawing and drawing.nativeTextureScalePct or Bars.Services.BarLayout.DefaultValue("nativeTextureScalePct")
            elseif key == "hoverBackgroundShadow" then value = drawing and drawing.hoverMode == "shadow" or false
            elseif key == "hoverBorderShadow" then value = not drawing or not drawing.hoverMode or drawing.hoverMode == "default"
            elseif key == "hoverBorder" then value = drawing and drawing.hoverMode == "border" or false
            else value = Bars.Services.BarLayout.DefaultValue(key) end
        end
        if style[key] ~= value then
            if borderFields[key] then borderChanged = true end
            if hoverFields[key] then hoverChanged = true end
        end
        style[key] = value
    end
    style.borderColor[1], style.borderColor[2], style.borderColor[3] = style.borderR, style.borderG, style.borderB
    style.hoverColor[1], style.hoverColor[2], style.hoverColor[3] = style.hoverR, style.hoverG, style.hoverB
    style.hoverOutlineColor[1], style.hoverOutlineColor[2], style.hoverOutlineColor[3] = style.hoverOutlineR, style.hoverOutlineG, style.hoverOutlineB
    local size, inset = drawing and drawing.buttonSize or 40, drawing and drawing.iconInset or 4
    if style.buttonSize ~= size or style.iconInset ~= inset then hoverChanged, borderChanged = true, true end
    if drawing then
        style.width, style.height = drawing.barWidth or style.width, drawing.barHeight or style.height
    end
    style.buttonSize, style.iconInset = size, inset
    if borderChanged then style.borderRevision = style.borderRevision + 1 end
    if hoverChanged then style.hoverRevision = style.hoverRevision + 1 end
    return style
end
local function Border(button, repair)
    local style = buttonTargets[button].buttonAppearance
    local hover = button.appearanceHovered and style.hoverBorder
    local visible = style.showButtonBorder or hover
    local size = hover and style.hoverBorderSize or style.borderSize
    local color = hover and style.hoverOutlineColor or style.borderColor
    local alpha = hover and style.hoverOutlineA or style.borderA
    if not repair and button.appearanceBorderReady and button.appearanceBorderRevision == style.borderRevision
        and button.appearanceBorderHovered == hover then return end
    button.appearanceBorderReady = false
    if visible or button.bootyProjectOutline then
        local minimum = math.max(button:GetFrameLevel(), Controls(button).cooldown and Controls(button).cooldown:GetFrameLevel() or 0) + 1
        UI.SetProjectButtonOutline(button, visible, size, color, nil, minimum, hover and style.hoverOutlineRadius or style.borderRadius > 0 and style.borderRadius or nil, style.buttonSize + (hover and 2 * (style.hoverOutlineSize-1) or 0))
        local outline = button.bootyProjectOutline
        if hover then
            local expansion = style.hoverOutlineSize - 1
            outline:ClearAllPoints(); outline:SetPoint("TOPLEFT", button, "TOPLEFT", -expansion, expansion)
            outline:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", expansion, -expansion)
            outline:SetAlpha(alpha)
        else
            UI.SetActionButtonOutlineOpacity(outline, alpha, style.borderRadius <= 0 and color or nil)
        end
    end
    button.appearanceBorderRevision, button.appearanceBorderHovered = style.borderRevision, hover
    button.appearanceBorderReady = true
end
local function Feedback(button, repair)
    local style, feedback = buttonTargets[button].buttonAppearance, Controls(button).hoverFeedback
    local shown = button.appearanceHovered and style.hoverBorderShadow
    local backgroundShown = button.appearanceHovered and style.hoverBackgroundShadow
    if not repair and button.appearanceHoverReady and button.appearanceHoverRevision == style.hoverRevision
        and button.appearanceHoverShown == shown and button.appearanceBackgroundHoverShown == backgroundShown then return end
    button.appearanceHoverReady = false
    local savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9 = this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
    local background = button.backgroundHoverFeedback
    if backgroundShown and not background then
        background = UI.CreateTexture(button, nil, "ARTWORK"); button.backgroundHoverFeedback = background
    end
    local failure
    if background then
        if repair and background.bootyRoundedHover then background.bootyRoundedHover.ready = false end
        local ok, reason = pcall(UI.SetRoundedHoverSurface, button, background, backgroundShown, "background",
            style.buttonSize * style.hoverBackgroundSize / 5, style.hoverBackgroundRadius,
            style.hoverBackgroundR, style.hoverBackgroundG, style.hoverBackgroundB, style.hoverBackgroundA)
        if not ok then failure = tostring(reason) end
    end
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
    if repair and feedback.bootyRoundedHover then feedback.bootyRoundedHover.ready = false end
    local native = style.hoverShadowSize == 1 and style.hoverShadowRadius == 0
    local ok, reason
    if native then
        ok, reason = pcall(UI.SetRoundedHoverSurface, button, feedback, false, "shadow", 0, 0, 1, 1, 1, 1)
        if ok then
            UI.SetNativeActionButtonHover(button, feedback, shown, style.hoverShadowR, style.hoverShadowG, style.hoverShadowB, style.hoverShadowA)
            if feedback.bootyRoundedHover then feedback.bootyRoundedHover.ready = false end
        end
    else
        ok, reason = pcall(UI.SetRoundedHoverSurface, button, feedback, shown, "shadow",
            style.buttonSize + 2 * (style.hoverShadowSize - 1), style.hoverShadowRadius,
            style.hoverShadowR, style.hoverShadowG, style.hoverShadowB, style.hoverShadowA)
    end
    if not ok then failure = failure or tostring(reason) end
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
    if failure then error(failure) end
    button.appearanceHoverRevision, button.appearanceHoverShown = style.hoverRevision, shown
    button.appearanceBackgroundHoverShown = backgroundShown
    button.appearanceHoverReady = true
end
function Appearance.ApplyColor(button, data, repair)
    local style = buttonTargets[button].buttonAppearance
    local state = data.usable and (data.inRange == 0 and 2 or 1) or data.noMana and 3 or 4
    local red, green, blue, alpha
    if state == 1 then red, green, blue, alpha = style.rangeInR, style.rangeInG, style.rangeInB, style.rangeInA
    elseif state == 2 then red, green, blue, alpha = style.rangeOutR, style.rangeOutG, style.rangeOutB, style.rangeOutA
    elseif state == 3 then red, green, blue, alpha = 0.5, 0.5, 1, 1
    else red, green, blue, alpha = 0.4, 0.4, 0.4, 1 end
    if repair or not button.appearanceTintReady or button.appearanceR ~= red or button.appearanceG ~= green
        or button.appearanceB ~= blue or button.appearanceA ~= alpha then
        -- A setter can mutate the widget before throwing. A failed write must
        -- leave this cache dirty so restoring the previous style repaints it.
        button.appearanceTintReady = false
        UI.SetRoundedTextureColor(Controls(button).icon, red, green, blue, alpha)
        button.appearanceR, button.appearanceG, button.appearanceB, button.appearanceA = red, green, blue, alpha
        button.appearanceTintReady = true
    end
    local outOfRange = data.inRange == 0
    if Controls(button).hotkey and (repair or button.appearanceOutOfRange ~= outOfRange or button.hotkeyR ~= style.hotkeyTextR
        or button.hotkeyG ~= style.hotkeyTextG or button.hotkeyB ~= style.hotkeyTextB or button.hotkeyA ~= style.hotkeyTextA) then
        Controls(button).hotkey:SetTextColor(outOfRange and 1 or style.hotkeyTextR,outOfRange and 0.1 or style.hotkeyTextG,outOfRange and 0.1 or style.hotkeyTextB,style.hotkeyTextA)
        button.appearanceOutOfRange = outOfRange
        button.hotkeyR,button.hotkeyG,button.hotkeyB,button.hotkeyA=style.hotkeyTextR,style.hotkeyTextG,style.hotkeyTextB,style.hotkeyTextA
    end
    button.appearanceHasState = true
    local values = buttonStates[button].color
    values.usable, values.noMana, values.inRange = data.usable, data.noMana, data.inRange
    return state
end
function Appearance.Hover(button, enabled)
    button.appearanceHovered = enabled == true
    local savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9 = this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
    local ok, reason = pcall(Border, button)
    local painted, failure = pcall(Feedback, button)
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
    if not ok then error(reason) elseif not painted then error(failure) end
end
local function Shape(button,primary,path,visible,inset,radius,layer,blend,r,g,b,a)
    local style=buttonTargets[button].buttonAppearance
    local options=primary.babShapeSpec or {};primary.babShapeSpec=options
    options.owner,options.path,options.visible=button,path,visible
    options.width,options.height=style.buttonSize-2*inset,style.buttonSize-2*inset
    options.x,options.y,options.radius=inset,-inset,math.max(0,radius-inset)
    options.layer,options.blend,options.r,options.g,options.b,options.a=layer,blend,r or 1,g or 1,b or 1,a or 1
    UI.SetRoundedTexture(primary,options)
end
function Appearance.SetIcon(button,path)
    local style=buttonTargets[button].buttonAppearance
    local crop=(1-100/style.iconZoomPct)/2
    local options=Controls(button).icon.babShapeSpec or {};Controls(button).icon.babShapeSpec=options
    options.left,options.right,options.top,options.bottom=crop,1-crop,crop,1-crop
    Shape(button,Controls(button).icon,path,path~=nil,style.iconInset,style.buttonRadius,"ARTWORK","BLEND",button.appearanceR,button.appearanceG,button.appearanceB,button.appearanceA)
    buttonStates[button].texture = path
end
function Appearance.SetPressed(button,visible,selected)
    local state = buttonStates[button]
    if selected ~= nil then state.selected = selected == true end
    state.pressed = visible ~= nil and visible ~= false and visible ~= 0
    visible=visible~=nil and visible~=false and visible~=0
    local style=buttonTargets[button].buttonAppearance
    button.appearancePressed=visible==true
    Shape(button,Controls(button).pressFeedback,UI.NativeActionButtonTextures.pressed,visible and (style.clickNative or buttonStates[button].selected),0,style.buttonRadius,"OVERLAY")
    local highlight=button.clickFeedback
    if visible and style.clickHighlight and not highlight then highlight=UI.CreateTexture(button,nil,"OVERLAY");button.clickFeedback=highlight end
    if highlight then UI.SetRoundedHoverSurface(button,highlight,visible and style.clickHighlight,"shadow",style.buttonSize+2*(style.clickHighlightSize-1),style.clickHighlightRadius,style.clickHighlightR,style.clickHighlightG,style.clickHighlightB,style.clickHighlightA) end
    local host=button.clickOutlineHost
    if visible and style.clickBorder and not host then host=UI.CreateContainer(nil,button);host:EnableMouse(false);button.clickOutlineHost=host end
    if host then
        local expansion=style.clickOutlineSize-1;local extent=style.buttonSize+2*expansion
        host:ClearAllPoints();host:SetPoint("TOPLEFT",button,"TOPLEFT",-expansion,expansion);host:SetWidth(extent);host:SetHeight(extent)
        host:SetFrameLevel(button:GetFrameLevel()+1)
        button.clickOutlineColor=button.clickOutlineColor or {}
        local color=button.clickOutlineColor;color[1],color[2],color[3]=style.clickOutlineR,style.clickOutlineG,style.clickOutlineB
        UI.SetProjectButtonOutline(host,visible and style.clickBorder,style.clickBorderSize,color,nil,nil,style.clickOutlineRadius,extent)
        host.bootyProjectOutline:SetAlpha(style.clickOutlineA)
        if visible and style.clickBorder then host:Show() else host:Hide() end
    end
end
function Appearance.CancelPressed(button)
    buttonStates[button].pressed = false
    Controls(button).pressFeedback:Hide()
end
function Appearance.SetChecked(button,checked)
    checked=checked~=nil and checked~=false and checked~=0
    button:SetChecked(checked and 1 or 0)
    if buttonTargets[button].buttonAppearance.buttonRadius>0 or Controls(button).checkedTexture.bootyRoundedTexture then
        Shape(button,Controls(button).checkedTexture,UI.NativeActionButtonTextures.checked,checked,0,buttonTargets[button].buttonAppearance.buttonRadius,"OVERLAY","ADD")
    end
end
function Appearance.Empty(button,visible)
    buttonStates[button].emptyVisible = visible == true
    if not button.emptyTexture and not visible then return end
    local texture=button.emptyTexture or UI.CreateTexture(button,nil,"BACKGROUND");button.emptyTexture=texture
    if not texture.babEmptyAnchored then texture:SetAllPoints(button);texture.babEmptyAnchored=true end
    -- Verified37px native socket, excluding the transparent64px texture margin.
    local options=texture.babShapeSpec or {};texture.babShapeSpec=options
    options.left,options.right,options.top,options.bottom=13/64,50/64,13/64,50/64
    Shape(button,texture,"Interface\\Buttons\\UI-Quickslot",visible,0,buttonTargets[button].buttonAppearance.buttonRadius,"BACKGROUND")
end
function Appearance.InitializeButton(button, api, icon)
    local target = targetStates[api]
    if not target then error("The button rendering target is unavailable.") end
    buttonTargets[button] = target
    buttonStates[button] = {controls = {icon = icon}, color = {}}
    table.insert(target.buttons, button)
    local holder=UI.CreateContainer(nil,button)
    holder:SetAllPoints(button);holder:SetFrameLevel(button:GetFrameLevel()+8);holder:EnableMouse(false)
    Controls(button).cooldownTextHolder=holder
    if not buttonTargets[button].buttonAppearance then Style(buttonTargets[button]) end
    UI.ApplyNativeActionButtonSurface(button)
    Controls(button).checkedTexture = UI.CreateNativeActionButtonFeedback(button, "checked")
    Controls(button).hoverFeedback = UI.CreateNativeActionButtonFeedback(button, "hover", Controls(button).icon)
    button.appearanceHovered = false
    Border(button, true); Feedback(button, true)
    button.appearanceBackground = true
    return {cooldownTextHolder = Controls(button).cooldownTextHolder, checkedTexture = Controls(button).checkedTexture, hoverFeedback = Controls(button).hoverFeedback}
end
function Appearance.ConfigureButton(button, resources)
    local controls = Controls(button)
    for _, key in ipairs({"cooldown", "hotkey", "count", "nameLabel", "pressFeedback"}) do controls[key] = resources[key] end
    return true
end
local function ShowArt(texture, shown, repair)
    if repair or not texture.appearanceReady or texture.appearanceShown ~= shown then
        texture.appearanceReady = false
        if shown then texture:Show() else texture:Hide() end
        local actual = texture:IsShown()
        if (actual == true or actual == 1) ~= shown then error("Native action-bar decoration visibility was rejected.") end
        texture.appearanceShown, texture.appearanceReady = shown, true
    end
end
local function Foreground(target, scene, repair)
    local art = target.buttonDecorations
    local shown = NativeLayout.HasOrnaments(scene) or scene.nativeBorder
    if shown and not art.foreground then
        art.foreground = UI.CreateContainer(nil, target.frame)
        art.foreground.appearanceInitialLevel = art.foreground:GetFrameLevel()
        art.foreground.appearanceInitialStrata = art.foreground:GetFrameStrata()
    end
    local host = art.foreground
    if not host then return end
    if shown then
        host.appearanceReady = false
        if not host.appearanceMouseConfigured then host:EnableMouse(false); host.appearanceMouseConfigured = true end
        host:SetFrameStrata(scene.strata); host:SetFrameLevel(scene.level)
        host:SetAllPoints(target.frame)
    elseif repair then
        host:SetFrameStrata(host.appearanceCommittedStrata or host.appearanceInitialStrata)
        host:SetFrameLevel(host.appearanceCommittedLevel or host.appearanceInitialLevel)
        if host.appearanceCommittedLevel then host:SetAllPoints(target.frame) else host:ClearAllPoints() end
    end
end
local paintKeys = {"path", "x", "y", "width", "height", "left", "right", "top", "bottom", "anchor", "rotated"}
local function CopyPaint(source, target)
    for _, key in ipairs(paintKeys) do target[key] = source[key] end
end
local function Geometry(texture, frame, paint)
    texture.appearanceReady = false
    if UI.SetTextureSource(texture, paint.path) == false then error("Native action-bar decoration texture was rejected.") end
    if paint.rotated then
        -- Stock 1.12 TaxiFrame.DrawRouteLine uses the eight-coordinate form
        -- in TL,BL,TR,BR order. Rotate stone uniformly; never stretch its grain.
        UI.SetTextureCoordinates(texture, paint.left, paint.bottom, paint.right, paint.bottom,
            paint.left, paint.top, paint.right, paint.top)
    else UI.SetTextureCoordinates(texture, paint.left, paint.right, paint.top, paint.bottom) end
    texture:ClearAllPoints(); texture:SetPoint(paint.anchor, frame, "TOPLEFT", paint.x, paint.y)
    texture:SetWidth(paint.width); texture:SetHeight(paint.height)
end
local function Piece(target, scene, kind, index, repair, cleanup)
    local art, shown, texture = target.buttonDecorations
    local x, y, width, height, left, right, top, bottom, rotated
    local path = NativeLayout.Texture
    local parent, side = target.frame
    if kind == "tile" then
        shown = scene.slotArtwork and index <= scene.count
        texture = art.panels[index]
        parent = (target:GetLayoutButtons())[index]
        if shown then
            -- A socket is pooled with its button, never with a temporary grid index.
            -- Releasing a former grid must not hide a socket acquired by its new owner.
            if texture and texture~=parent.nativeSlotTexture and texture.nativeSlotOwner==target then ShowArt(texture,false,true);texture.nativeSlotOwner=nil end
            texture=parent.nativeSlotTexture;art.panels[index]=texture
        elseif texture and (texture.nativeSlotOwner~=target or scene.slotArtwork and index>scene.count
            and texture.nativeSlotButton and target.layoutIndices[texture.nativeSlotButton] ~= nil) then return end
        x, y, width, height, left, right, top, bottom, path = NativeLayout.Tile(scene, index)
        path = path or NativeLayout.Texture
    elseif kind == "edge" then
        shown, texture = scene.nativeBorder and index<=NativeLayout.EdgeCount(scene), art.edges[index]
        parent = art.foreground
        x, y, width, height, left, right, top, bottom, path = NativeLayout.Edge(scene, index)
        path = path or NativeLayout.Texture
    elseif kind == "backing" then
        shown, texture = scene.nativeBackground and index <= scene.backingCount, art.backings[index]
        x, y, width, height, left, right, top, bottom, rotated, path = NativeLayout.Backing(scene, index)
        path = path or NativeLayout.Texture
    else
        side = sides[index]
        shown = NativeLayout.OrnamentVisible(scene,index)
        texture, parent = art[side], art.foreground
        path,x,y,width,height,left,right,top,bottom = NativeLayout.Ornament(scene,index)
    end
    if shown and not texture then
        texture = UI.CreateTexture(parent, nil, side and "OVERLAY" or kind == "tile" and "BORDER" or "BACKGROUND")
        texture.appearancePaint, texture.appearanceCommittedPaint = {}, {}
        if kind == "tile" then parent.nativeSlotTexture=texture;art.panels[index] = texture
        elseif kind == "edge" then art.edges[index] = texture
        elseif kind == "backing" then art.backings[index] = texture; if index == 1 then art.backing = texture end
        else art[side] = texture end
    end
    if not texture then return end
    if kind=="tile" then texture.nativeSlotOwner=shown and target or nil;if shown then texture.nativeSlotButton=parent end end
    local paint
    if shown then
        paint = texture.appearancePaint
        paint.path, paint.width, paint.height = path, width, height
        paint.left, paint.right, paint.top, paint.bottom = left, right, top, bottom
        paint.rotated = rotated == true
        if side and index<=2 and (scene.gryphons=="both" or scene.gryphons=="left" or scene.gryphons=="right") then
            paint.anchor, paint.x, paint.y = side == "left" and "BOTTOMRIGHT" or "BOTTOMLEFT",
                side == "left" and scene.left + scene.gryphonOverlap or scene.right - scene.gryphonOverlap, -scene.gryphonBottom
            paint.x = paint.x + (side == "left" and scene.gryphonLeftX or scene.gryphonRightX)
            paint.y = paint.y + (side == "left" and scene.gryphonLeftY or scene.gryphonRightY)
        else paint.anchor, paint.x, paint.y = "TOPLEFT", x, -y end
    elseif repair and texture.appearanceHasPaint then
        -- Hidden regions can retain a previously painted geometry. Rollback
        -- restores that geometry as well as their visibility.
        paint = texture.appearanceCommittedPaint
    end
    if cleanup then
        local ok, reason = true
        if paint then ok, reason = pcall(Geometry, texture, target.frame, paint) end
        local visible, visibilityReason = pcall(ShowArt, texture, shown, repair)
        if not ok then error(reason) elseif not visible then error(visibilityReason) end
    else
        if paint then Geometry(texture, target.frame, paint) end
        ShowArt(texture, shown, repair)
    end
    if paint and paint ~= texture.appearancePaint then CopyPaint(paint, texture.appearancePaint) end
end
local function CommitPiece(texture)
    if texture and texture.appearancePaint.path then
        CopyPaint(texture.appearancePaint, texture.appearanceCommittedPaint); texture.appearanceHasPaint = true
    end
end
local function CommitPaint(target, scene)
    local art = target.buttonDecorations
    for _, texture in ipairs(art.backings) do CommitPiece(texture) end
    for _, texture in ipairs(art.panels) do CommitPiece(texture) end
    for _, texture in ipairs(art.edges) do CommitPiece(texture) end
    CommitPiece(art.left); CommitPiece(art.right); CommitPiece(art.top); CommitPiece(art.bottom)
    if art.foreground and (NativeLayout.HasOrnaments(scene) or scene.nativeBorder) then
        art.foreground.appearanceCommittedLevel, art.foreground.appearanceCommittedStrata = scene.level, scene.strata
    end
end
local function DrawScene(target, scene, repair, cleanup)
    -- Cleanup attempts every pooled region even when an individual native
    -- setter fails, retaining the original error for the caller's transaction.
    local failure
    local ok, reason = pcall(Foreground, target, scene, repair)
    if not ok then if not cleanup then error(reason) end; failure = reason end
    if target.buttonDecorations.foreground then
        ok, reason = pcall(ShowArt, target.buttonDecorations.foreground, NativeLayout.HasOrnaments(scene) or scene.nativeBorder, repair)
        if not ok then if not cleanup then error(reason) end; failure = failure or reason end
    end
    local art = target.buttonDecorations
    for index = 1, math.max(scene.backingCount, table.getn(art.backings)) do
        ok, reason = pcall(Piece, target, scene, "backing", index, repair, cleanup)
        if not ok then if not cleanup then error(reason) end; failure = failure or reason end
    end
    for index = 1, math.max(scene.count, table.getn(art.panels)) do
        ok, reason = pcall(Piece, target, scene, "tile", index, repair, cleanup)
        if not ok then if not cleanup then error(reason) end; failure = failure or reason end
    end
    for index = 1, math.max(NativeLayout.EdgeCount(scene),table.getn(art.edges)) do
        ok, reason = pcall(Piece, target, scene, "edge", index, repair, cleanup)
        if not ok then if not cleanup then error(reason) end; failure = failure or reason end
    end
    for index = 1, 4 do
        ok, reason = pcall(Piece, target, scene, "gryphon", index, repair, cleanup)
        if not ok then if not cleanup then error(reason) end; failure = failure or reason end
    end
    return failure == nil, failure
end
local function Decorations(target, style, repair)
    local art = target.buttonDecorations
    local mergedChild = target:IsMergedChild()
    if not art and (mergedChild or not style.nativeBackground and not style.nativeBorder and not style.nativeSlotArtwork and not NativeLayout.HasOrnaments(style)) then return end
    target:ResolveLayout()
    local buttons = target:GetLayoutButtons()
    if not art then
        art = {panels = {}, edges = {}, backings = {}, current = {}, committed = {}, off = {}}
        target.buttonDecorations = art
        NativeLayout.Resolve({nativeTexture = false, nativeBackground = false, nativeBorder = false, nativeSlotArtwork = false, gryphons = "none"}, table.getn(buttons), art.off)
    end
    local scene
    if mergedChild then scene = NativeLayout.Copy(art.off, art.current)
    else scene = NativeLayout.Resolve(style, table.getn(buttons), art.current) end
    local group=target.decorationGroup
    if not mergedChild and group and group.primaryID~=target.id then
        scene.nativeBackground,scene.nativeBorder,scene.gryphons,scene.backingCount=false,false,"none",0
        scene.topOrnament,scene.bottomOrnament="none","none"
    elseif not mergedChild and group then
        NativeLayout.ExtendGroup(scene,group,style.nativeTextureScalePct,scene.nativeBackground)
    end
    if NativeLayout.HasOrnaments(scene) or scene.nativeBorder then
        scene.strata, scene.level = "MEDIUM", math.max(target.frame:GetFrameLevel(),group and group.level or 0)
        for _, button in ipairs(buttons) do
            scene.level = math.max(scene.level, button:GetFrameLevel(), Controls(button).cooldown:GetFrameLevel(),
                Controls(button).cooldownTextHolder and Controls(button).cooldownTextHolder:GetFrameLevel() or 0)
        end
        scene.level = scene.level + 1
    else scene.strata, scene.level = nil, nil end
    if not repair and art.ready and NativeLayout.Equal(scene, art.committed) then return end
    -- A client setter can mutate both a region and legacy callback globals
    -- before raising. Restore the last complete decoration scene atomically.
    local savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9 = this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
    local previous = art.hasCommitted and art.committed or art.off
    art.ready = false
    local ok, reason = pcall(DrawScene, target, scene, repair, false)
    if not ok then
        local restored, restoreReason = DrawScene(target, previous, true, true)
        art.ready = restored and art.hasCommitted == true
        this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
        if not restored then reason = tostring(reason) .. "; decoration restoration failed: " .. tostring(restoreReason) end
        error(reason)
    end
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
    CommitPaint(target, scene); NativeLayout.Copy(scene, art.committed); art.ready, art.hasCommitted = true, true
end
function Appearance.SetDecorationGroup(target, group)
    if not target.buttonAppearance then target.decorationGroup=group;return true end
    local previous=target.decorationGroup;target.decorationGroup=group
    local ok,reason=pcall(Decorations,target,target.buttonAppearance,false)
    if not ok then
        target.decorationGroup=previous
        local restored,failure=pcall(Decorations,target,target.buttonAppearance,true)
        return false,tostring(reason)..(not restored and " Restoration: "..tostring(failure) or "")
    end
    return true
end
function Appearance.ApplyFont(label, choice, size, role)
    if not label then return end
    if not label.babOriginalFont then
        local face, originalSize, flags = label:GetFont()
        label.babOriginalFont, label.babOriginalSize, label.babOriginalFlags = face, originalSize, flags
        label.babAppliedFont, label.babAppliedSize, label.babAppliedFlags = face, originalSize, flags
    end
    local face, failure = Bars.Services.TextStyle.Font(choice, label.babOriginalFont, role)
    if not face then error(failure or "The button font is unavailable.") end
    local native = choice == "native" and Bars.Services.TextStyle.Native[role]
    local flags = native and native.flags or label.babOriginalFlags
    size = size or (native and native.size) or label.babOriginalSize
    if label.babAppliedFont ~= face or label.babAppliedSize ~= size or label.babAppliedFlags ~= flags or native and not label.babNativeFontDetached then
        label.babAppliedFont, label.babAppliedSize, label.babAppliedFlags = nil, nil, nil
        local ok = label:SetFont(face, size, flags)
        if ok == false then error("The button font was declined.") end
        label.babAppliedFont, label.babAppliedSize, label.babAppliedFlags = face, size, flags
        label.babNativeFontDetached = native ~= nil and native ~= false
    end
    if role == "macro" or role == "hotkey" then
        local height = native and role == "hotkey" and size == native.size and 10 or size
        if label.babAppliedTextHeight ~= height then label:SetHeight(height);label.babAppliedTextHeight=height end
    end
    if native and not label.babNativeVisuals then
        if role == "macro" or role == "count" then
            if label:SetTextColor(1,1,1,1) == false then error("Native label color was declined.") end
        end
        if label.SetShadowOffset then label:SetShadowOffset(role == "macro" and 1 or 0, role == "macro" and -1 or 0) end
        if label.SetShadowColor then label:SetShadowColor(0,0,0,role == "macro" and 1 or 0) end
        label.babNativeVisuals = true
    end
end
local function ApplyView(target, drawing, repair)
    local style = Style(target, drawing)
    target.title = target:GetTitle()
    Appearance.ApplyFont(target.title, drawing.titleFont)
    target.title:SetTextColor(style.titleTextR,style.titleTextG,style.titleTextB,style.titleTextA)
    for _, button in ipairs(target.buttons) do
        Appearance.ApplyFont(Controls(button).hotkey, drawing.hotkeyFont, drawing.hotkeyFontSize or drawing.labelFontSize, "hotkey")
        Appearance.ApplyFont(Controls(button).count, drawing.countFont, drawing.countFontSize or drawing.labelFontSize, "count")
        Appearance.ApplyFont(Controls(button).nameLabel, drawing.macroFont, drawing.macroFontSize or drawing.labelFontSize, "macro")
        if Controls(button).count then Controls(button).count:SetTextColor(style.countTextR,style.countTextG,style.countTextB,style.countTextA) end
        if Controls(button).nameLabel then Controls(button).nameLabel:SetTextColor(style.macroTextR,style.macroTextG,style.macroTextB,style.macroTextA) end
        Appearance.SetIcon(button,buttonStates[button].texture)
        if button.emptyTexture then Appearance.Empty(button,buttonStates[button].emptyVisible) end
        if style.buttonRadius>0 or button.backgroundTexture then
            local background=button.backgroundTexture or UI.CreateTexture(button,nil,"BACKGROUND");button.backgroundTexture=background
            background:SetAllPoints(button)
            Shape(button,background,"Interface\\Buttons\\WHITE8X8",style.buttonBackground and style.buttonRadius>0,0,style.buttonRadius,"BACKGROUND",nil,0.08,0.08,0.08,0.95)
        end
        if repair or button.appearanceBackground ~= style.buttonBackground or button.appearanceButtonRadius ~= style.buttonRadius then
            button.appearanceBackground = nil
            Appearance.SetPressed(button,buttonStates[button].pressed or buttonStates[button].selected)
            Appearance.SetChecked(button,button:GetChecked())
            UI.SetNativeActionButtonBackground(button, style.buttonBackground and style.buttonRadius == 0)
            button.appearanceBackground = style.buttonBackground;button.appearanceButtonRadius=style.buttonRadius
        end
        Appearance.SetPressed(button,buttonStates[button].pressed or buttonStates[button].selected or false)
        Border(button, repair); Feedback(button, repair)
        if button.appearanceHasState then Appearance.ApplyColor(button, buttonStates[button].color, repair) end
    end
    Decorations(target, style, repair)
    return true
end
function Appearance.ApplyView(target, drawing, repair)
    local savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9 = this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
    local ok, reason = pcall(ApplyView, target, drawing, repair)
    this, event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = savedThis, savedEvent, a1, a2, a3, a4, a5, a6, a7, a8, a9
    if not ok then error(reason) end
    return true
end

-- Owners supply declared UI resources and topology queries. The style cache,
-- decoration pool and group descriptor belong to this rendering target, not
-- the action/pet view or the layout controller.
function Appearance.CreateTarget(options)
    local target = {id = options.id, frame = options.frame, buttons = {}, layoutButtons = {}, layoutIndices = {}}
    function target:ResolveLayout()
        for frame in pairs(self.layoutIndices) do self.layoutIndices[frame] = nil end
        local count = options.getLayoutCount()
        for index = 1, math.max(count, table.getn(self.layoutButtons)) do
            local frame = index <= count and options.getLayoutFrame(index) or nil
            self.layoutButtons[index] = frame
            if frame then self.layoutIndices[frame] = index end
        end
    end
    function target:GetLayoutButtons() return self.layoutButtons end
    function target:IsMergedChild() return options.isMergedChild and options.isMergedChild() or false end
    function target:GetTitle() return options.getTitle() end
    local api = {id = options.id}
    targetStates[api] = target
    function api:GetVisibleCount() return options.getVisibleCount() end
    function api:IsButtonVisible(index) return options.isButtonVisible(index) end
    function api:Apply(drawing, repair) return Appearance.ApplyView(target, drawing, repair) end
    function api:SetGroup(value) return Appearance.SetDecorationGroup(target, value) end
    function api:GetGroup() return target.decorationGroup end
    return api
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.ButtonAppearance = {
    CreateTarget = Appearance.CreateTarget,
    ApplyColor = Appearance.ApplyColor,
    Hover = Appearance.Hover,
    SetIcon = Appearance.SetIcon,
    SetPressed = Appearance.SetPressed,
    CancelPressed = Appearance.CancelPressed,
    SetChecked = Appearance.SetChecked,
    Empty = Appearance.Empty,
    InitializeButton = Appearance.InitializeButton,
    ConfigureButton = Appearance.ConfigureButton,
    ApplyFont = Appearance.ApplyFont,
}
