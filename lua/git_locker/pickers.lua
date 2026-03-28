-- Adapter to try multiple picker backends (snaks, fzf-lua) then fallback to vim.ui.select
local M = {}

-- Utility: safe pcall wrapper for calling a function with args
local function try_call(fn, ...)
    if type(fn) ~= 'function' then
        return false, 'not a function'
    end
    local ok, res = pcall(fn, ...)
    if ok then
        return true, res
    end
    return false, res
end

-- Try to call a backend function with several common signatures
local function try_backend_func(fn, opts)
    -- try as (items, opts_table)
    local ok = false
    ok = try_call(fn, opts.items, { prompt = opts.prompt, on_choice = opts.on_choice })
    if ok and ok ~= false then return true end

    -- try as (items, prompt, on_choice)
    ok = try_call(fn, opts.items, opts.prompt, opts.on_choice)
    if ok and ok ~= false then return true end

    -- try as single opts table
    ok = try_call(fn, opts)
    if ok and ok ~= false then return true end

    return false
end

-- Try to require a module name safely
local function try_require(name)
    local ok, mod = pcall(require, name)
    if ok then return mod end
    return nil
end

-- Public API: pick
-- opts = { items = table, prompt = string, on_choice = function(choice) end }
function M.pick(opts)
    opts = opts or {}
    opts.items = opts.items or {}

    -- Ensure the callback is always scheduled on the main loop to avoid
    -- opening UI (vim.ui.input/select) from non-main contexts.
    local function safe_on_choice(choice)
        if opts.on_choice and type(opts.on_choice) == 'function' then
            vim.schedule(function() pcall(opts.on_choice, choice) end)
        end
    end

    -- Attempt snaks first
    local snaks = try_require('snaks')
    if snaks then
        for _, fname in ipairs({ 'pick', 'select', 'picker' }) do
            local f = snaks[fname]
            if f then
                -- Provide a safe opts table so backends receive the scheduled callback
                local safe_opts = { items = opts.items, prompt = opts.prompt, on_choice = safe_on_choice }
                local ok, _ = pcall(try_backend_func, f, safe_opts)
                if ok then
                    return true
                end
            end
        end
        -- some snaks variants expose a module function callable directly
        if type(snaks) == 'function' then
            local ok, _ = pcall(snaks, opts.items, { prompt = opts.prompt, on_choice = safe_on_choice })
            if ok then return true end
        end
    end

    -- Next try fzf-lua variants
    for _, modname in ipairs({ 'fzf-lua', 'fzf_lua', 'fzf' }) do
        local fzf = try_require(modname)
        if fzf then
            -- common function names in fzf-lua like 'fzf_exec', 'run', 'fzf', 'select'
            for _, fname in ipairs({ 'fzf_exec', 'run', 'fzf', 'select' }) do
                local f = fzf[fname]
                if f then
                    local safe_opts = { items = opts.items, prompt = opts.prompt, on_choice = safe_on_choice }
                    local ok, _ = pcall(try_backend_func, f, safe_opts)
                    if ok then
                        return true
                    end
                end
            end

            -- some wrappers accept a single call like fzf(opts)
            if type(fzf) == 'function' then
                local ok, _ = pcall(fzf, opts.items, { prompt = opts.prompt, on_choice = safe_on_choice })
                if ok then return true end
            end
        end
    end

    -- Fallback to vim.ui.select
    local ok, res = pcall(function()
        vim.ui.select(opts.items, { prompt = opts.prompt }, function(choice)
            safe_on_choice(choice)
        end)
    end)

    if ok then
        return true
    end

    return false
end

return M
