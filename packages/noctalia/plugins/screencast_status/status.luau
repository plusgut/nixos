--!nonstrict

local checking = false

local function showStatus(active)
    if active == true then
        barWidget.setGlyph("video-filled")
        barWidget.setGlyphColor("error")
        barWidget.setTooltip("Screen capture active")
    elseif active == false then
        barWidget.setGlyph("video-off")
        barWidget.setGlyphColor("on_surface_variant")
        barWidget.setTooltip("Screen capture inactive")
    else
        barWidget.setGlyph("alert-circle")
        barWidget.setGlyphColor("on_surface_variant")
        barWidget.setTooltip("PipeWire screen capture status unavailable")
    end
end

local function isPortalScreenSource(props)
    if props["media.class"] ~= "Video/Source" then return false end

    -- Umbriel identifies screen streams by role rather than a portal node name.
    if props["media.role"] == "Screen" then return true end

    local name = props["node.name"] or ""
    local mediaName = props["media.name"] or ""
    return name:find("xdg-desktop-portal", 1, true) ~= nil
        or mediaName:find("xdpw-stream-", 1, true) == 1
end

local function hasActiveScreenCapture(objects)
    local sources = {}
    local consumers = {}

    for _, object in ipairs(objects) do
        if object.type == "PipeWire:Interface:Node" and object.info then
            local props = object.info.props or {}
            if object.info.state == "running" and isPortalScreenSource(props) then
                sources[object.id] = true
            elseif object.info.state == "running" and props["media.class"] == "Stream/Input/Video" then
                consumers[object.id] = true
            end
        end
    end

    for _, object in ipairs(objects) do
        if object.type == "PipeWire:Interface:Link" and object.info and object.info.state == "active" then
            local props = object.info.props or {}
            if sources[props["link.output.node"]] and consumers[props["link.input.node"]] then
                return true
            end
        end
    end

    return false
end

function update()
    if checking then return end
    checking = true

    local launched = noctalia.runAsync({ "pw-dump" }, function(result)
        checking = false
        if result.exitCode == 0 and not result.stdoutTruncated then
            local objects = noctalia.json.decode(result.stdout)
            if type(objects) == "table" then
                showStatus(hasActiveScreenCapture(objects))
                return
            end
        end
        showStatus(nil)
    end)

    if not launched then
        checking = false
        showStatus(nil)
    end
end

showStatus(nil)
noctalia.setUpdateInterval(2000)
update()
