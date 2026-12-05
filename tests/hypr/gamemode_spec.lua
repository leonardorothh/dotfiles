package.path = "tests/hypr/?.lua;" .. package.path
local S = require("stub")

local getenv = os.getenv
local function with_runtime(marker, fn)
    local dir = os.tmpname()
    os.remove(dir)
    os.execute("mkdir -p " .. dir)
    if marker then assert(io.open(dir .. "/rice-game-mode", "w")):close() end
    os.getenv = function(k)
        if k == "XDG_RUNTIME_DIR" then return dir end
        -- The versioned defaults of this repo (the preview checks against them).
        if k == "HOME" then return "rice" end
        return getenv(k)
    end
    local ok, err = pcall(fn)
    os.getenv = getenv
    os.execute("rm -rf " .. dir)
    if not ok then error(err, 0) end
end

local function merged()
    local out = {}
    local function merge(into, t)
        for k, v in pairs(t) do
            if type(v) == "table" then
                into[k] = into[k] or {}
                merge(into[k], v)
            else
                into[k] = v
            end
        end
    end
    for _, t in ipairs(S.calls.config) do merge(out, t) end
    return out
end

S.test("marker turns the effects off", function()
    with_runtime(true, function()
        require("lib.gamemode").apply_if_on()
        local c = merged()
        S.eq(c.decoration.blur.enabled, false, "blur")
        S.eq(c.decoration.shadow.enabled, false, "shadow")
        S.eq(c.animations and c.animations.enabled, false, "animations")
    end)
end)

S.test("no marker changes nothing", function()
    with_runtime(false, function()
        require("lib.gamemode").apply_if_on()
        S.eq(#S.calls.config, 0, "config calls")
    end)
end)

S.done()
