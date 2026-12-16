--!nonstrict

local fetching = false
local boardUrl = "https://jira.scn.local/secure/RapidBoard.jspa?rapidView=46"
local refreshHint = "Refreshes every minute. Click to refresh. Right-click to open the board."

local function showUnavailable(message)
    barWidget.setText("—")
    barWidget.setColor("on_surface_variant")
    barWidget.setGlyphColor("on_surface_variant")
    barWidget.setTooltip("Jira To Do count unavailable\n" .. message .. "\n" .. refreshHint)
end

function update()
    if fetching then return end
    local directory = noctalia.pluginDir()
    if not directory then
        showUnavailable("Plugin directory unavailable.")
        return
    end
    local tokenFile = noctalia.expandPath(noctalia.getConfig("token_file"))
    if not noctalia.fileExists(tokenFile) then
        showUnavailable("Add your Jira personal access token to " .. tokenFile .. ".")
        return
    end
    fetching = true

    local launched = noctalia.runAsync({ "bash", directory .. "/fetch-count.sh", tokenFile }, function(result)
        fetching = false
        if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
            showUnavailable("Could not read the board. Check your connection, token, and board access.")
            return
        end

        local data = noctalia.json.decode(result.stdout)
        if type(data) ~= "table" or type(data.count) ~= "number" or data.count < 0
            or data.count >= math.huge or data.count % 1 ~= 0
            or type(data.board) ~= "string" or type(data.column) ~= "string" then
            showUnavailable("Jira did not return a valid column count.")
            return
        end

        local color = "on_surface"
        if data.count > 5 then
            color = "error"
        elseif data.count > 0 then
            color = "#aa9222"
        end

        barWidget.setText(string.format("%.0f", data.count))
        barWidget.setColor(color)
        barWidget.setGlyphColor(color)
        barWidget.setTooltip(string.format("Unassigned in %s: %.0f\n%s · Board 46\n%s", data.column, data.count, data.board, refreshHint))
    end)

    if not launched then
        fetching = false
        showUnavailable("Could not start the Jira request.")
    end
end

function onClick()
    update()
end

function onRightClick()
    noctalia.runAsync({ "xdg-open", boardUrl })
end

function onIpc(event)
    if event == "refresh" then update() end
end

barWidget.setGlyph("clipboard-list")
showUnavailable("Loading the To Do count…")
noctalia.setUpdateInterval(60000)
update()
