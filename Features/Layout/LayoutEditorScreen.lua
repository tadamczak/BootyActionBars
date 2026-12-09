local Bars = BootyActionBars
local UI, Layout, Config = Bars.UI.ComponentsAPI, Bars.Services.BarLayout, Bars.Services.BarConfig
local Screen = {}
Bars.Modules.LayoutEditorScreen = Screen
function Screen.Create(callbacks)
    local state = {handles = {}, anchors = {}, handleFailures = {}, anchorFailures = {}}
    local api = {}
    local function Run(callback, first, second, third, fourth)
        local oldThis, oldEvent, oldArg = this, event, arg1
        local ran, result, detail, extra = pcall(callback, first, second, third, fourth)
        this, event, arg1 = oldThis, oldEvent, oldArg
        if not ran then return false, tostring(result) end
        return true, result, detail, extra
    end
    local function Try(callback, first, second, third, fourth)
        local ran, result, detail = Run(callback, first, second, third, fourth)
        if not ran then return false, result end
        if result == false then return false, detail or "Action bar editing could not be completed." end
        return true, result, detail
    end
    local function ScreenContext(withCenter)
        local width, height = UI.GetFrameSpan(UIParent)
        local scale = UIParent:GetEffectiveScale()
        if not Layout.Finite(width) or width <= 0 or not Layout.Finite(height) or height <= 0
            or not Layout.Finite(scale) or scale <= 0 then error("Action bar screen context is unavailable.") end
        local context = {width = width, height = height, scale = scale}
        if withCenter then
            context.x, context.y = UIParent:GetCenter()
            if not Layout.Finite(context.x) or not Layout.Finite(context.y) then error("The screen center is unavailable.") end
        end
        return context
    end
    local function Start()
        local ran, ok, failure = Run(callbacks.start, this.editBarId)
        if not ran then ok, failure = false, ok end
        if not ok then callbacks.report(failure); callbacks.cancelAll() end
    end
    local function Stop()
        local ran, ok, failure = Run(callbacks.stop, this.editBarId)
        if not ran then ok, failure = false, ok end
        if not ok then callbacks.report(failure); callbacks.cancelAll() end
    end
    local function Hidden()
        local ok, failure = callbacks.cancel(this.editBarId)
        if not ok then callbacks.report(failure) end
    end
    local function CreateHandle(view)
        local name = "BootyActionBarsBar" .. view.id .. "MoveHandle"
        if _G[name] then error("An action bar editing handle already owns this name.") end
        local drawing = view:GetDrawing()
        if not drawing then error("Action bar geometry is unavailable for its editing handle.") end
        -- A transparent hit target intercepts the whole bar while its live icons
        -- and cooldowns remain visible below it. The existing outline owns gold.
        local handle = UI.CreateControl(name, view.frame)
        state.handles[view.id] = handle
        handle:Hide()
        handle:SetWidth(drawing.barWidth); handle:SetHeight(drawing.barHeight)
        handle:EnableMouse(true)
        handle.editBarId = view.id; handle:SetAllPoints(view.frame)
        handle:SetFrameLevel(view.frame:GetFrameLevel() + 10)
        UI.SetProjectButtonOutline(handle, true)
        handle:RegisterForDrag("LeftButton"); handle:Hide()
        return handle
    end
    local function EnsureHandle(view)
        local id = view.id
        if state.handleFailures[id] then return false, state.handleFailures[id] end
        local handle = state.handles[id]
        if not handle then
            local ran, created = Run(CreateHandle, view)
            if not ran then
                -- Native named frames survive a failed Lua styling factory. Keep
                -- only our own partial control so End can hide/detach it; do not
                -- allocate another handle on the next attempt.
                local partial = _G["BootyActionBarsBar" .. id .. "MoveHandle"]
                if partial and type(partial.GetParent) == "function" then
                    local inspected, parent = Run(partial.GetParent, partial)
                    if inspected and parent == view.frame then state.handles[id] = partial end
                end
                state.handleFailures[id] = created
                return false, created
            end
            handle, state.handles[id] = created, created
        end
        if handle:GetParent() ~= view.frame then
            local cancelled, failure = callbacks.cancel(id)
            if not cancelled then return false, failure end
            handle:SetScript("OnHide", nil); handle:Hide()
            handle:SetParent(view.frame); handle:SetAllPoints(view.frame)
            handle:SetFrameLevel(view.frame:GetFrameLevel() + 10)
            UI.SetProjectButtonOutline(handle, true)
        end
        handle:SetScript("OnDragStart", Start); handle:SetScript("OnDragStop", Stop); handle:SetScript("OnHide", Hidden)
        handle:Show()
        return true
    end
    local function CreateAnchor(id)
        local name = "BootyActionBarsBar" .. id .. "LayoutAnchor"
        if _G[name] then error("An action bar layout anchor already owns this name.") end
        local frame = UI.CreateContainer(name, UIParent)
        local view = {id = id, frame = frame, geometryAnchor = true, displayReady = true}
        frame:Hide(); frame:SetMovable(true)
        if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
        if frame.SetUserPlaced then frame:SetUserPlaced(false) end
        if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
        local text = Config.Name(id)
        view.label = UI.CreateComponentLabel(frame, text, "gold")
        view.label:SetPoint("CENTER", frame, "CENTER", 0, 0)
        function view:SetGrid(value)
            self.frame:SetWidth(value.barWidth); self.frame:SetHeight(value.barHeight)
            self.label:SetWidth(math.max(1, value.barWidth - 8)); self.label:SetHeight(math.max(16, value.barHeight - 4))
            return true
        end
        function view:SetDisplay() self.displayReady = true; return true end
        function view:CancelInput() return true end
        local surface = Bars.APIs.BarSurface.Create({id = id, frame = frame, geometryAnchor = true,
            setGrid = function(value) return view:SetGrid(value) end,
            setDisplay = function(value, repair) return view:SetDisplay(value, repair) end,
            cancelInput = function() return true end})
        state.anchors[id] = surface
        return surface
    end
    local function Anchor(id)
        if state.anchorFailures[id] then return nil, state.anchorFailures[id] end
        if state.anchors[id] then return state.anchors[id] end
        local ran, view = Run(CreateAnchor, id)
        if not ran then state.anchorFailures[id] = view; return nil, view end
        return view
    end
    local function GridLine(grid, list, index, vertical)
        local line = list[index]
        if not line then
            line = UI.CreateTexture(grid.frame, nil, "BACKGROUND")
            list[index] = line
            UI.SetTextureFill(line, 0.6, 0.6, 0.6)
            line:SetAlpha(0.35)
            if vertical then line:SetWidth(1) else line:SetHeight(1) end
        end
        return line
    end
    local function DrawGrid(enabled, width, height, scale)
        if not enabled then
            if state.grid then state.grid.frame:Hide() end
            return true
        end
        local context = {width = width, height = height, scale = scale}
        local grid = state.grid
        if not grid then
            local frame = UI.CreateContainer("BootyActionBarsLayoutGrid", UIParent)
            grid = {frame = frame, vertical = {}, horizontal = {}}
            state.grid = grid
        end
        if not grid.ready then
            grid.frame:Hide(); grid.frame:SetAllPoints(UIParent); grid.frame:EnableMouse(false)
            grid.frame:SetFrameStrata("BACKGROUND"); grid.frame:SetFrameLevel(1)
            grid.ready = true
        end
        if grid.width ~= context.width or grid.height ~= context.height or grid.scale ~= context.scale then
            local width, height = context.width, context.height
            -- Fixed square guides for ordinary displays; cap each pooled axis at
            -- 256 textures even if a hooked API reports an unusually large span.
            local step = math.max(32, math.ceil(math.max(width, height) / 255))
            local startX, startY = math.mod(width / 2, step), math.mod(height / 2, step)
            local vertical, horizontal = math.floor((width - startX) / step) + 1, math.floor((height - startY) / step) + 1
            for index = 1, vertical do
                local line, x = GridLine(grid, grid.vertical, index, true), startX + (index - 1) * step
                line:ClearAllPoints(); line:SetPoint("TOPLEFT", grid.frame, "TOPLEFT", x, 0)
                line:SetPoint("BOTTOMLEFT", grid.frame, "BOTTOMLEFT", x, 0); line:Show()
            end
            for index = vertical + 1, table.getn(grid.vertical) do grid.vertical[index]:Hide() end
            for index = 1, horizontal do
                local line, y = GridLine(grid, grid.horizontal, index, false), startY + (index - 1) * step
                line:ClearAllPoints(); line:SetPoint("TOPLEFT", grid.frame, "TOPLEFT", 0, -y)
                line:SetPoint("TOPRIGHT", grid.frame, "TOPRIGHT", 0, -y); line:Show()
            end
            for index = horizontal + 1, table.getn(grid.horizontal) do grid.horizontal[index]:Hide() end
            grid.centres = grid.centres or {}
            local verticalCentre = GridLine(grid, grid.centres, 1, true)
            local horizontalCentre = GridLine(grid, grid.centres, 2, false)
            verticalCentre:SetWidth(3); horizontalCentre:SetHeight(3)
            verticalCentre:SetAlpha(0.7); horizontalCentre:SetAlpha(0.7)
            verticalCentre:ClearAllPoints(); verticalCentre:SetPoint("TOP", grid.frame, "TOP", 0, 0)
            verticalCentre:SetPoint("BOTTOM", grid.frame, "BOTTOM", 0, 0)
            horizontalCentre:ClearAllPoints(); horizontalCentre:SetPoint("LEFT", grid.frame, "LEFT", 0, 0)
            horizontalCentre:SetPoint("RIGHT", grid.frame, "RIGHT", 0, 0)
            verticalCentre:Show(); horizontalCentre:Show()
            grid.width, grid.height, grid.scale = width, height, context.scale
        end
        grid.frame:Show()
        return true
    end
    function api:SetGroupExtent(id, view, width, height, left, top)
        local handle = state.handles[id]
        if not handle then return true end
        if not view then return true end
        if handle:ClearAllPoints() == false or handle:SetPoint("TOPLEFT", view.frame, "TOPLEFT", left or 0, -(top or 0)) == false
            or handle:SetWidth(width) == false or handle:SetHeight(height) == false then
            return false, "Merged layout handle sizing was declined."
        end
        return true
    end


    function api:GetContext(value) return ScreenContext(value) end
    function api:GetAnchor(id) return Anchor(id) end
    function api:PeekAnchor(id) return state.anchors[id] end
    function api:GetHandle(id) return state.handles[id] end
    function api:EnsureHandle(surface) return EnsureHandle(surface) end
    function api:HideAnchor(id) local anchor = state.anchors[id]; if anchor then return anchor.frame:Hide() end; return true end
    function api:HideGrid() if state.grid then return state.grid.frame:Hide() end; return true end
    function api:DrawGrid(enabled, width, height, scale) return DrawGrid(enabled, width, height, scale) end
    function api:DetachHandle(id)
        local handle, failure = state.handles[id]
        if handle then
            for _, name in ipairs({"OnDragStart", "OnDragStop", "OnHide"}) do
                local ok, reason = Try(handle.SetScript, handle, name, nil)
                if not ok then failure = failure or reason end
            end
            local ok, reason = Try(handle.Hide, handle)
            if not ok then failure = failure or reason end
        end
        return failure == nil, failure
    end
    return api
end
Bars.APIs.LayoutEditorScreen = {Create = Screen.Create}
