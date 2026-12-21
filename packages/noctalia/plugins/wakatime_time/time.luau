--!nonstrict

local fetching = false
local refreshHint = "Refreshes every 3 minutes. Click to refresh."

local function showUnavailable(message)
    barWidget.setText("—")
    barWidget.setColor("on_surface_variant")
    barWidget.setGlyphColor("on_surface_variant")
    barWidget.setTooltip("WakaTime coding time unavailable\n" .. message .. "\n" .. refreshHint)
end

local function isDuration(value)
    return type(value) == "number" and value >= 0 and value < math.huge
end

local function formatDuration(seconds)
    local minutes = math.floor(seconds / 60)
    local hours = math.floor(minutes / 60)
    if hours == 0 then return string.format("%dm", minutes) end
    return string.format("%dh %02dm", hours, minutes % 60)
end

local function showTime(data)
    local duration = formatDuration(data.grand_total.total_seconds)
    barWidget.setText(duration)
    barWidget.setColor("on_surface")
    barWidget.setGlyphColor("on_surface")

    local lines = { "Today's total coding time: " .. duration }
    local range = data.range
    if type(range) == "table" and type(range.date) == "string" and type(range.timezone) == "string" then
        table.insert(lines, range.date .. " · " .. range.timezone)
    end
    if type(data.categories) == "table" then
        for _, category in ipairs(data.categories) do
            if type(category) == "table" and type(category.name) == "string" and isDuration(category.total_seconds) then
                table.insert(lines, category.name .. ": " .. formatDuration(category.total_seconds))
            end
        end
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

    local launched = noctalia.runAsync({ "bash", directory .. "/fetch-time.sh" }, function(result)
        fetching = false
        if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
            showUnavailable("Could not fetch today's time. Check your connection and WakaTime credentials.")
            return
        end

        local data = noctalia.json.decode(result.stdout)
        if type(data) ~= "table" or type(data.grand_total) ~= "table" or not isDuration(data.grand_total.total_seconds) then
            showUnavailable("WakaTime did not return today's coding time.")
            return
        end
        showTime(data)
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

barWidget.setGlyph("code")
showUnavailable("Loading today's coding time…")
noctalia.setUpdateInterval(180000)
update()
