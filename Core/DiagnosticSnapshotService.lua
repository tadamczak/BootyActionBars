local Bars = BootyActionBars
local Snapshot = {}
Bars.Services.DiagnosticSnapshot = Snapshot

local function Copy(value, seen)
    local kind = type(value)
    if kind == "string" or kind == "number" or kind == "boolean" then return value end
    if kind ~= "table" then return nil end
    -- Frame capabilities, callbacks and metatables are never inspection data.
    -- This reads resource identity only; it does not call client methods.
    if type(rawget(value, 0)) == "userdata" or type(rawget(value, "GetObjectType")) == "function"
        or type(rawget(value, "SetPoint")) == "function" and type(rawget(value, "GetFrameLevel")) == "function" then return nil end
    if seen[value] then return seen[value] end
    local result = {}
    seen[value] = result
    -- Raw iteration also bypasses __pairs on modern offline/client adapters.
    for key, item in next, value do
        local keyType = type(key)
        if keyType == "string" or keyType == "number" or keyType == "boolean" then result[key] = Copy(item, seen) end
    end
    return result
end

function Snapshot.Copy(value) return Copy(value, {}) end
