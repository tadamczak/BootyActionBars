local Bars = BootyActionBars
local API = {}
Bars.Modules.BarSurface = API

-- A bar owner lends one geometry surface, never its views/buttons/records table.
-- frame and id are the declared layout resources; drawing/preview/decoration
-- state stays behind this port. No frame or per-tick closure is allocated here.
function API.Create(options)
    local surface = {id = options.id, frame = options.frame}
    local drawing
    function surface:GetLayoutSurface() return self end
    function surface:GetDrawing() return drawing end
    function surface:SetDrawing(value) drawing = value end
    function surface:InvalidateDrawing() drawing = nil end
    function surface:IsDisplayReady() return not options.isDisplayReady or options.isDisplayReady() end
    function surface:IsPreview() return options.isPreview and options.isPreview() or false end
    function surface:IsGeometryAnchor() return options.geometryAnchor == true end
    function surface:SetGrid(value) return options.setGrid(value) end
    function surface:SetDisplay(value, repair) return options.setDisplay(value, repair) end
    function surface:CancelInput(skip, preserveHover) return options.cancelInput(skip, preserveHover) end
    function surface:SetEditing(value) if options.setEditing then return options.setEditing(value) end; return true end
    function surface:GetLevel() return options.getLevel and options.getLevel() or options.frame:GetFrameLevel() end
    function surface:GetSpacing() return drawing and drawing.spacing or options.getSpacing and options.getSpacing() or 4 end
    function surface:GetDecoration() return options.getDecoration and options.getDecoration() end
    function surface:SetDecoration(value) if options.setDecoration then return options.setDecoration(value) end; return true end
    function surface:GetHandle() return options.getHandle and options.getHandle() end
    function surface:SetExtent(width, height, left, top) if options.setExtent then return options.setExtent(width, height, left, top) end; return true end
    return surface
end

Bars.APIs = Bars.APIs or {}
Bars.APIs.BarSurface = {
    Create = API.Create,
}
