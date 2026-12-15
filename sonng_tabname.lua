-- Managed by One-Click Rejoin: Hard 10 FPS Lock + Navy Overlay
if getgenv and getgenv().__ONECLICK_TAB_OVERLAY == "SONNG_V3" then return end
if getgenv then getgenv().__ONECLICK_TAB_OVERLAY = "SONNG_V3" end

local TARGET_FPS = 8
local FRAME_TIME = 1 / TARGET_FPS

-- Lớp 1: Ép FFlag nội bộ + gọi đa biến thể hàm setfpscap
local function applyHardCap(fps)
    local capFn = setfpscap or set_fps_cap or (syn and syn.set_fps_cap)
    if capFn then
        pcall(capFn, fps)
    end
    if setfflag then
        pcall(setfflag, "DFIntTaskSchedulerTargetFps", tostring(fps))
        pcall(setfflag, "FFlagTaskSchedulerLimitTargetFpsTo2402", "False")
    end
end

applyHardCap(TARGET_FPS)

-- Lớp 2: Vòng lặp duy trì mỗi 5s chống game tự reset FPS
task.spawn(function()
    while getgenv and getgenv().__ONECLICK_TAB_OVERLAY == "SONNG_V3" do
        applyHardCap(TARGET_FPS)
        task.wait(5)
    end
end)

task.spawn(function()
    local Players = game:GetService("Players")
    local CoreGui = game:GetService("CoreGui")
    local RunService = game:GetService("RunService")

    local lp = Players.LocalPlayer
    while not lp do
        Players.PlayerAdded:Wait()
        lp = Players.LocalPlayer
    end

    local parentGui = (gethui and gethui()) or CoreGui
    local old = parentGui:FindFirstChild("OneClickTabLabel")
    if old then old:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "OneClickTabLabel"
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true
    sg.DisplayOrder = 999999
    sg.Parent = parentGui

    local lbl = Instance.new("TextLabel")
    lbl.Name = "AccountName"
    lbl.Size = UDim2.new(0, 230, 0, 20)
    lbl.Position = UDim2.new(0.5, -115, 0, 2)
    lbl.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
    lbl.BackgroundTransparency = 0.15
    lbl.BorderSizePixel = 0
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 11
    lbl.TextColor3 = Color3.fromRGB(30, 110, 255)
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Text = "SONNG | " .. lp.Name .. " | FPS: --"
    lbl.Parent = sg

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 5)
    corner.Parent = lbl

    local frameCount = 0
    local lastTick = os.clock()
    local frameStart = os.clock()

    -- Lớp 3: Đo FPS thực tế + Phanh luồng Render nếu Engine vẫn chạy vượt 10 FPS
    RunService.RenderStepped:Connect(function()
        frameCount += 1
        local now = os.clock()

        if now - lastTick >= 1 then
            local fps = math.floor(frameCount / (now - lastTick) + 0.5)
            lbl.Text = string.format("SONNG | %s | FPS: %d", lp.Name, fps)
            frameCount = 0
            lastTick = now
        end

        -- Nếu frame kết thúc quá nhanh (chứng tỏ setfflag/setfpscap bị executor bỏ qua), giữ nhịp lại cho đủ 0.1s/frame
        local elapsed = os.clock() - frameStart
        if elapsed < FRAME_TIME then
            local targetEnd = frameStart + FRAME_TIME
            while os.clock() < targetEnd do
                -- Ngắt sớm nếu đã đủ thời gian khung hình
            end
        end
        frameStart = os.clock()
    end)
end)
