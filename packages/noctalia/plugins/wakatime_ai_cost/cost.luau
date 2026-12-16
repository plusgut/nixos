--!nonstrict

local fetching = false
local refreshHint = "Refreshes every 5 minutes. Click to refresh."

local function showUnavailable(message)
    barWidget.setText("—")
    barWidget.setColor("on_surface_variant")
    barWidget.setGlyphColor("on_surface_variant")
    barWidget.setTooltip("WakaTime AI cost unavailable\n" .. message .. "\n" .. refreshHint)
end

local function isCost(value)
    return type(value) == "number" and value >= 0 and value < math.huge
end

local function showCost(data)
    local color = "on_surface"
    if data.cost > 50 then
        color = "error"
    elseif data.cost > 20 then
        color = "warning"
    end

    barWidget.setText(string.format("$%.2f", data.cost))
    barWidget.setColor(color)
    barWidget.setGlyphColor(color)

    local lines = { string.format("Today's estimated AI cost: $%.2f USD", data.cost) }
    if type(data.date) == "string" and type(data.timezone) == "string" then
        table.insert(lines, data.date .. " · " .. data.timezone)
    end

    local models = {}
    if type(data.models) == "table" then
        for name, cost in pairs(data.models) do
            if type(name) == "string" and isCost(cost) then
                table.insert(models, { name = name, cost = cost })
            end
        end
    end
    table.sort(models, function(a, b) return a.name < b.name end)
    for _, model in ipairs(models) do
        table.insert(lines, string.format("%s: $%.2f", model.name, model.cost))
    end
    table.insert(lines, refreshHint)
    barWidget.setTooltip(table.concat(lines, "\n"))
end

function update()
    if fetching then return end
    local directory = noctalia.pluginDir()
    if not directory then
        showUnavailable("Plugin directory unavailable.")
        return
    end
    fetching = true

    local launched = noctalia.runAsync({ "bash", directory .. "/fetch-cost.sh" }, function(result)
        fetching = false
        if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
            showUnavailable("Could not fetch today's estimate. Check your connection and WakaTime credentials.")
            return
        end

        local data = noctalia.json.decode(result.stdout)
        if type(data) ~= "table" or not isCost(data.cost) then
            showUnavailable("WakaTime did not return an AI cost estimate.")
            return
        end
        showCost(data)
    end)

    if not launched then
        fetching = false
        showUnavailable("Could not start the WakaTime request.")
    end
end

function onClick()
    update()
end

function onIpc(event)
    if event == "refresh" then update() end
end

barWidget.setGlyph("robot")
showUnavailable("Loading today's estimate…")
noctalia.setUpdateInterval(300000)
update()
