local function to_path(u)
    local ok, url = pcall(function()
        return u.url
    end)
    if ok and url ~= nil then
        return tostring(url)
    end
    return tostring(u)
end

-- function to get selected/hovered items (path + hidden state)
local get_items = ya.sync(function()
    local items = {}
    -- get selected files
    for k, v in pairs(cx.active.selected) do
        local u = (type(v) == "userdata" or type(v) == "table" or type(v) == "string") and v or k
        local hidden = nil
        local ok, cha = pcall(function()
            return u.cha
        end)
        if ok and cha and cha.is_hidden ~= nil then
            hidden = cha.is_hidden
        end
        items[#items + 1] = { path = to_path(u), hidden = hidden }
    end
    -- if no files are selected, get hovered file
    if #items == 0 then
        local h = cx.active.current.hovered
        if h then
            local hidden = nil
            local ok, cha = pcall(function()
                return h.cha
            end)
            if ok and cha and cha.is_hidden ~= nil then
                hidden = cha.is_hidden
            end
            items[1] = { path = to_path(h), hidden = hidden }
        else
            ya.err("no selected or hovered paths")
        end
    end

    return items
end)

local function is_hidden_by_attrib(file_path)
    local res, err = Command("attrib"):arg(file_path):stdout(Command.PIPED):output()

    if err then
        ya.err("Error running attrib command: " .. err)
        return nil
    end

    local out = res.stdout
    return out:match("%sH%s") ~= nil
end

return {
    entry = function(self, job)
        if ya.target_family() ~= "windows" then
            ya.notify {
                title = "whide error",
                content = "whide only works on windows",
                timeout = 3.0,
                level = "error",
            }
            return
        end

        local mode = job.args[1]
        local base_arg = ""

        if mode == "hide" then
            base_arg = "+h"
        elseif mode == "unhide" then
            base_arg = "-h"
        elseif mode ~= "toggle" then
            ya.err("whide: no valid arg: " .. (mode or ""))
            return
        end

        local items = get_items()
        local refre = false

        for _, it in ipairs(items) do
            local cmd_arg = base_arg
            if cmd_arg == "" then
                local hidden = it.hidden
                if hidden == nil then
                    hidden = is_hidden_by_attrib(it.path)
                end
                if hidden ~= nil then
                    cmd_arg = hidden and "-h" or "+h"
                else
                    ya.err("whide: could not determine hidden state: " .. it.path)
                end
            end

            if cmd_arg ~= "" then
                local _, err = Command("attrib"):arg(cmd_arg):arg(it.path):output()
                if err ~= nil then
                    ya.err("whide: command error")
                end
                if cmd_arg == "+h" then
                    refre = true
                end
            end
        end

        if refre then
            -- doesn't work
            ya.emit("refresh", {})
        end
    end,
}
