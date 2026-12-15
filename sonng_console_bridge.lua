wait(10)
-- Managed by SONNG REJOIN v4.9: 100% Local File-System Heartbeat Bridge (Zero Network Upload)
local BRIDGE_VER = 16
if getgenv and getgenv().__SONNG_CONSOLE_BRIDGE_VER == BRIDGE_VER then return end
if getgenv then
    getgenv().__SONNG_CONSOLE_BRIDGE = true
    getgenv().__SONNG_CONSOLE_BRIDGE_VER = BRIDGE_VER
end

task.spawn(function()
    local Players = game:GetService("Players")
    local HttpService = game:GetService("HttpService")
    local RunService = game:GetService("RunService")
    local GuiService = game:GetService("GuiService")
    local CoreGui = nil
    pcall(function() CoreGui = game:GetService("CoreGui") end)
    local ReplicatedStorage = nil
    pcall(function() ReplicatedStorage = game:GetService("ReplicatedStorage") end)

    local lp = Players.LocalPlayer
    while not lp do
        Players.PlayerAdded:Wait()
        lp = Players.LocalPlayer
    end

    if not writefile then return end

    local uid = tostring(lp.UserId)
    local rootDir = "oc_bridge"
    local acctDir = rootDir .. "/" .. uid
    local function ensureDirs()
        if makefolder then
            if not (isfolder and isfolder(rootDir)) then pcall(makefolder, rootDir) end
            if not (isfolder and isfolder(acctDir)) then pcall(makefolder, acctDir) end
        end
    end
    ensureDirs()
    local hbPath = acctDir .. "/heartbeat.json"

    local frames = 0
    local lastWin = os.clock()
    RunService.Heartbeat:Connect(function()
        frames = frames + 1
    end)

    local function detectDisconnect()
        local errCode = 0
        pcall(function()
            local ec = GuiService:GetErrorCode()
            if ec and ec.Value and ec.Value > 0 then errCode = ec.Value end
        end)
        if errCode > 0 then return tostring(errCode), true end

        local hasPrompt = false
        local promptCode = ""
        pcall(function()
            if not CoreGui then return end
            local rpq = CoreGui:FindFirstChild("RobloxPromptGui")
            local ov = rpq and rpq:FindFirstChild("promptOverlay")
            local ep = ov and ov:FindFirstChild("ErrorPrompt")
            if ep and (not ep:IsA("GuiObject") or ep.Visible) then
                hasPrompt = true
                for _, d in ipairs(ep:GetDescendants()) do
                    if d:IsA("TextLabel") and type(d.Text) == "string" and d.Text ~= "" then
                        local hit = string.match(d.Text, "Error Code:%s*(%d+)") or string.match(d.Text, "%((%d%d%d)%)")
                        if hit then promptCode = hit break end
                    end
                end
            end
        end)
        if hasPrompt then
            return (promptCode ~= "" and promptCode or "PROMPT"), true
        end
        return "", false
    end

    local function writeHb()
        local now = os.clock()
        local dt = math.max(now - lastWin, 0.5)
        local fps = math.floor((frames / dt) + 0.5)
        frames = 0
        lastWin = now

        local pingMs = 0
        pcall(function()
            if lp.GetNetworkPing then
                pingMs = math.floor(lp:GetNetworkPing() * 1000 + 0.5)
            end
        end)

        local gameLoaded = false
        pcall(function() gameLoaded = (game:IsLoaded() == true) end)
        local worldReady = gameLoaded
        if gameLoaded and tonumber(game.GameId) == 3317771874 then
            pcall(function()
                local lib = ReplicatedStorage and ReplicatedStorage:FindFirstChild("Library")
                if lib and lib:GetAttribute("IsLoaded") == true and lp:GetAttribute("__LOADED") == true then
                    worldReady = true
                elseif lp.Character ~= nil and (tonumber(game.PlaceId) or 0) > 0 then
                    worldReady = true
                else
                    worldReady = false
                end
            end)
        end

        local errStr, hasPrompt = detectDisconnect()
        local payload = {
            user_id = uid,
            username = lp.Name,
            game_id = game.GameId,
            place_id = game.PlaceId,
            job_id = game.JobId,
            fps = fps,
            ping_ms = pingMs,
            headless = (getgenv and getgenv().__SONNG_HEADLESS_DONE == true) or false,
            game_loaded = gameLoaded,
            world_ready = worldReady,
            error_prompt = hasPrompt,
            error_code = errStr,
            ts = os.time(),
        }
        local ok, enc = pcall(HttpService.JSONEncode, HttpService, payload)
        if ok and enc then
            if not pcall(writefile, hbPath, enc) then
                ensureDirs()
                pcall(writefile, hbPath, enc)
            end
        end
    end

    pcall(writeHb)
    while getgenv and getgenv().__SONNG_CONSOLE_BRIDGE_VER == BRIDGE_VER do
        task.wait(5.0)
        pcall(writeHb)
    end
end)
