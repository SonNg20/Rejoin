-- Managed by One-Click Rejoin: displays account username & FPS at top of each tab
if getgenv and getgenv().__ONECLICK_TAB_OVERLAY == "SONNG_V2" then return end
if getgenv then getgenv().__ONECLICK_TAB_OVERLAY = "SONNG_V2" end

-- Khóa FPS ở mức 10
if setfpscap then
    pcall(setfpscap, 10)
end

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
    lbl.Size = UDim2.new(0, 230, 0, 20) -- Nới rộng khung để chứa thêm chỉ số FPS
    lbl.Position = UDim2.new(0.5, -115, 0, 2) -- Căn giữa lại theo chiều rộng mới
    lbl.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
    lbl.BackgroundTransparency = 0.15
    lbl.BorderSizePixel = 0
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 11
    lbl.TextColor3 = Color3.fromRGB(30, 110, 255) -- Màu xanh navy sáng (dễ đọc trên nền đen)
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Text = "SONNG | " .. lp.Name .. " | FPS: --"
    lbl.Parent = sg

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 5)
    corner.Parent = lbl

    -- Đếm và cập nhật FPS mỗi giây
    local frameCount = 0
    local lastTick = os.clock()

    RunService.RenderStepped:Connect(function()
        frameCount += 1
        local now = os.clock()
        if now - lastTick >= 1 then
            local fps = math.floor(frameCount / (now - lastTick) + 0.5)
            lbl.Text = string.format("SONNG | %s | FPS: %d", lp.Name, fps)
            frameCount = 0
            lastTick = now
        end
    end)
end)
