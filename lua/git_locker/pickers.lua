-- Adapter to try multiple picker backends (snaks, fzf-lua) then fallback to vim.ui.select
local M = {}

-- Suppression state for noisy deprecation messages (sign_define)
local suppression_count = 0
local orig_notify, orig_err_writeln

local function append_log(line)
    pcall(function()
        local path = vim.fn.expand('~/.cache/git_locker_debug.log')
        local f, err = io.open(path, 'a')
        if not f then return end
        f:write(tostring(line) .. '\n')
        f:close()
    end)
end

local function start_suppression()
    if suppression_count == 0 then
        orig_notify = vim.notify
        orig_err_writeln = vim.api.nvim_err_writeln

        vim.notify = function(msg, level, opts)
            if type(msg) == 'string' then
                local s = msg:lower()
                if s:match('sign[_-]?define') or s:match('defining diagnostic signs') then
                    append_log('SUPPRESSED_NOTIFY '..tostring(msg)..' '..os.time())
                    return
                end
            end
            return orig_notify(msg, level, opts)
        end

        vim.api.nvim_err_writeln = function(msg)
            if type(msg) == 'string' then
                local s = msg:lower()
                if s:match('sign[_-]?define') or s:match('defining diagnostic signs') then
                    append_log('SUPPRESSED_ERRWRITELN '..tostring(msg)..' '..os.time())
                    return
                end
            end
            return orig_err_writeln(msg)
        end
    end
    suppression_count = suppression_count + 1
end

local function stop_suppression()
    suppression_count = math.max(0, suppression_count - 1)
    append_log('STOP_SUPPRESSION '..os.time())
    if suppression_count == 0 then
        if orig_notify then vim.notify = orig_notify end
        if orig_err_writeln then vim.api.nvim_err_writeln = orig_err_writeln end
    end
end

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
        append_log('SAFE_ON_CHOICE_ENTER '..tostring(choice)..' '..os.time())
        -- restore any suppressed notifications as soon as a choice is made
        stop_suppression()
        if opts.on_choice and type(opts.on_choice) == 'function' then
            vim.schedule(function() pcall(opts.on_choice, choice) end)
        end
    end

    -- Start suppression while we invoke picker backends so deprecation
    -- messages about sign_define don't interrupt vim.ui.input/select.
    append_log('START_SUPPRESSION '..os.time())
    start_suppression()
    -- Ensure suppression does not stay forever if backend never responds
    pcall(vim.defer_fn, stop_suppression, 2000)

    -- Attempt snaks first
    local snaks = try_require('snaks')
    if snaks then
        for _, fname in ipairs({ 'pick', 'select', 'picker' }) do
            local f = snaks[fname]
            if f then
                -- Provide a safe opts table so backends receive the scheduled callback
                local safe_opts = { items = opts.items, prompt = opts.prompt, on_choice = safe_on_choice }
                local ok, _ = pcall(try_backend_func, f, safe_opts)
                append_log('BACKEND_CALLED snaks.'..tostring(fname)..' '..os.time())
                if ok then
                    return true
                end
            end
        end
        -- some snaks variants expose a module function callable directly
        if type(snaks) == 'function' then
            local ok, _ = pcall(snaks, opts.items, { prompt = opts.prompt, on_choice = safe_on_choice })
            append_log('BACKEND_CALLED snaks.func '..os.time())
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
                    append_log('BACKEND_CALLED fzf.'..tostring(fname)..' '..os.time())
                    if ok then
                        return true
                    end
                end
            end

            -- some wrappers accept a single call like fzf(opts)
            if type(fzf) == 'function' then
                local ok, _ = pcall(fzf, opts.items, { prompt = opts.prompt, on_choice = safe_on_choice })
                append_log('BACKEND_CALLED fzf.func '..os.time())
                if ok then return true end
            end
        end
    end

    -- Fallback to vim.ui.select
    local ok, res = pcall(function()
        append_log('BACKEND_CALLED vim.ui.select '..os.time())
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
