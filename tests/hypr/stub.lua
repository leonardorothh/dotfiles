-- Test helpers: a fake `hl` that records calls, plus tiny assertions.
-- Run specs from the repo root: `lua tests/hypr/<name>_spec.lua`.

package.path = "hypr/.config/hypr/lua/?.lua;tests/hypr/?.lua;" .. package.path

local S = { calls = {}, failures = 0, passes = 0 }

local function dispatcher(name)
    return function(arg)
        return { dsp = name, arg = arg }
    end
end

function S.reset()
    S.calls = { bind = {}, unbind = {}, config = {}, gesture = {}, print = {}, seq = {}, animation = {}, curve = {}, monitor = {}, workspace_rule = {} }
    local dsp = setmetatable({
        window = setmetatable({}, { __index = function(_, k) return dispatcher("window." .. k) end }),
        workspace = setmetatable({}, { __index = function(_, k) return dispatcher("workspace." .. k) end }),
    }, { __index = function(_, k) return dispatcher(k) end })
    _G.hl = {
        dsp = dsp,
        bind = function(keys, d, opts)
            local b = { keys = keys, dsp = d, opts = opts }
            table.insert(S.calls.bind, b)
            table.insert(S.calls.seq, { op = "bind", keys = keys, b = b })
        end,
        unbind = function(keys)
            table.insert(S.calls.unbind, keys)
            table.insert(S.calls.seq, { op = "unbind", keys = keys })
        end,
        config = function(t) table.insert(S.calls.config, t) end,
        monitor = function(t) table.insert(S.calls.monitor, t) end,
        workspace_rule = function(t) table.insert(S.calls.workspace_rule, t) end,
        gesture = function(t) table.insert(S.calls.gesture, t) end,
        animation = function(t) table.insert(S.calls.animation, t) end,
        curve = function(name, t) table.insert(S.calls.curve, { name = name, def = t }) end,
        env = function() end,
        submaps = {},
        current = "",
        define_submap = function(name, fn)
            _G.hl.submaps[name] = true
            local outer = _G.hl.bind
            _G.hl.bind = function(keys, d, opts)
                table.insert(S.calls.bind, { keys = keys, dsp = d, opts = opts, submap = name })
            end
            fn()
            _G.hl.bind = outer
        end,
        dispatch = function(d) if d.dsp == "submap" then _G.hl.current = d.arg == "reset" and "" or d.arg end end,
        get_current_submap = function() return _G.hl.current end,
    }
    _G.print = function(...) table.insert(S.calls.print, table.concat({ ... }, " ")) end
    for k in pairs(package.loaded) do
        if k:match("^lib%.") or k:match("^config%.") or k:match("^theme%.") then package.loaded[k] = nil end
    end
end

-- Pins `displays.perMonitorWorkspaces`, so a spec does not depend on the
-- settings of the machine it runs on.
function S.per_monitor(on)
    local settings = require("lib.settings")
    local get = settings.get
    settings.get = function(key, ...)
        if key == "displays.perMonitorWorkspaces" then return on end
        return get(key, ...)
    end
end

function S.eq(a, b, msg)
    if a ~= b then error((msg or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end

function S.ok(v, msg)
    if not v then error(msg or "expected truthy", 2) end
end

function S.test(name, fn)
    S.reset()
    local ok, err = pcall(fn)
    if ok then
        S.passes = S.passes + 1
    else
        S.failures = S.failures + 1
        io.stderr:write("FAIL " .. name .. ": " .. tostring(err) .. "\n")
    end
end

function S.done()
    io.stdout:write(string.format("%d passed, %d failed\n", S.passes, S.failures))
    os.exit(S.failures == 0 and 0 or 1)
end

function S.last_bind(keys)
    for i = #S.calls.bind, 1, -1 do
        if S.calls.bind[i].keys == keys then -- Description of the bind left on `keys` after replaying every bind and
-- unbind in order (Hyprland's unbind removes all binds on the keys), or nil.
function S.bound_at_end(keys)
    local live = nil
    for _, e in ipairs(S.calls.seq) do
        if e.keys == keys then
            if e.op == "unbind" then live = nil else live = e.b.opts and e.b.opts.description or "?" end
        end
    end
    return live
end

return S.calls.bind[i] end
    end
end

-- Description of the bind left on `keys` after replaying every bind and
-- unbind in order (Hyprland's unbind removes all binds on the keys), or nil.
function S.bound_at_end(keys)
    local live = nil
    for _, e in ipairs(S.calls.seq) do
        if e.keys == keys then
            if e.op == "unbind" then live = nil else live = e.b.opts and e.b.opts.description or "?" end
        end
    end
    return live
end

return S
