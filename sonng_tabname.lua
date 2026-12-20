-- Integrated Leaderboard HUD (Top 2-3 Newest RNG Event Boards) + Hard FPS Lock
if getgenv and getgenv().__ONECLICK_TAB_OVERLAY == "LB_FPS_RNG_V2" then return end
if getgenv then getgenv().__ONECLICK_TAB_OVERLAY = "LB_FPS_RNG_V2" end

if not game:IsLoaded() then
    pcall(function()
        game.Loaded:Wait()
    end)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

-- ==================== CẤU HÌNH FPS & LEADERBOARD ====================
local env = (type(getgenv) == "function" and getgenv()) or _G
local userCfg = type(env.LeaderboardConfig) == "table" and env.LeaderboardConfig or {}

local function ParseStringList(val)
    local list = {}
    if type(val) == "string" then
        for part in val:gmatch("[^,]+") do
            local trimmed = part:match("^%s*(.-)%s*$")
            if trimmed ~= "" then
                table.insert(list, trimmed)
            end
        end
    elseif type(val) == "table" then
        for _, v in ipairs(val) do
            if type(v) == "string" then
                local trimmed = v:match("^%s*(.-)%s*$")
                if trimmed ~= "" then
                    table.insert(list, trimmed)
                end
            end
        end
    end
    return list
end

local TARGET_FPS = tonumber(userCfg.TargetFPS) or 8
local FRAME_TIME = 1 / TARGET_FPS

local CONFIG = {
    MAX_BOARDS_DISPLAY = math.clamp(tonumber(userCfg.MaxBoardsDisplay) or 3, 1, 3),
    PREFERRED_KEYWORDS = ParseStringList(userCfg.PreferredKeyword or userCfg.PREFERRED_KEYWORDS),
    STRICT_TARGET_ONLY = (userCfg.StrictRngOnly ~= false), -- Mặc định chỉ lấy BXH RNG
}

if #CONFIG.PREFERRED_KEYWORDS == 0 then
    CONFIG.PREFERRED_KEYWORDS = {
        "rng",
        "dice",
        "roll",
        "lucky",
        "aura",
        "p2",
        "part2",
        "rng2",
        "rngp2",
    }
end

local EXCLUDED_BOARDS = {
    RAP = true,
    Power = true,
    Clans = true,
    BestPet = true,
    Achievements = true,
    Quests = true,
    MysteryStoreSales = true,
}

for _, extraExclude in ipairs(ParseStringList(userCfg.ExcludeBoards)) do
    EXCLUDED_BOARDS[extraExclude] = true
end

local COLOR_BLUE_MAIN = Color3.fromRGB(30, 110, 255)
local COLOR_BLUE_HEX = "#1E6EFF"
local COLOR_UP_HEX = "#3CE87A"
local COLOR_DOWN_HEX = "#FF4D4F"
local MAX_DISPLAY_ORDER = 2147483647
local GUI_NAME = "OneClickTabLabel"

-- ==================== LỚP 1 & 2: ÉP KHÓA FPS ====================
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

task.spawn(function()
    while getgenv and getgenv().__ONECLICK_TAB_OVERLAY == "LB_FPS_RNG_V2" do
        applyHardCap(TARGET_FPS)
        task.wait(5)
    end
end)

-- ==================== TIỆN ÍCH GUI & ĐỊNH DẠNG ====================
local function GetLocalPlayer()
    local lp = Players.LocalPlayer
    if not lp then
        lp = Players:GetPropertyChangedSignal("LocalPlayer"):Wait() and Players.LocalPlayer
    end
    return lp
end

local function GetSafeGuiParent()
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    local okCore = pcall(function()
        return CoreGui.Name
    end)
    if okCore then
        return CoreGui
    end
    local lp = GetLocalPlayer()
    return lp and (lp:FindFirstChild("PlayerGui") or lp:WaitForChild("PlayerGui", 15))
end

local function GetAllGuiContainers()
    local containers = {}
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then table.insert(containers, hui) end
    end
    pcall(function()
        if CoreGui and CoreGui.Name then
            table.insert(containers, CoreGui)
        end
    end)
    local lp = Players.LocalPlayer
    if lp and lp:FindFirstChild("PlayerGui") then
        table.insert(containers, lp.PlayerGui)
    end
    return containers
end

local function DemoteCompetingGui(child, mySg)
    if child and child:IsA("ScreenGui") and child ~= mySg and child.Name ~= GUI_NAME then
        if child.DisplayOrder >= MAX_DISPLAY_ORDER then
            pcall(function()
                child.DisplayOrder = MAX_DISPLAY_ORDER - 5
            end)
        end
    end
end

local function ForceHudAboveOverlays(sg)
    if not sg or not sg.Parent then return end
    sg.Enabled = true
    sg.DisplayOrder = MAX_DISPLAY_ORDER

    for _, container in ipairs(GetAllGuiContainers()) do
        pcall(function()
            for _, child in ipairs(container:GetChildren()) do
                DemoteCompetingGui(child, sg)
            end
        end)
    end
end

local function EscapeRichText(str)
    return tostring(str or "")
        :gsub("&", "&amp;")
        :gsub("<", "&lt;")
        :gsub(">", "&gt;")
end

local function FormatCommas(value, fallback)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
        return fallback or "0"
    end
    local digits = string.format("%.0f", math.floor(math.abs(value)))
    local formatted = (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
    if value < 0 then
        return "-" .. formatted
    end
    return formatted
end

local function FormatDeltaBadge(delta)
    if type(delta) ~= "number" or delta == 0 then
        return ""
    end
    if delta > 0 then
        return string.format(' (<font color="%s"><b>↑%s</b></font>)', COLOR_UP_HEX, FormatCommas(delta))
    else
        return string.format(' (<font color="%s"><b>↓%s</b></font>)', COLOR_DOWN_HEX, FormatCommas(math.abs(delta)))
    end
end

local function SafeRequire(parent, ...)
    local cur = parent
    for _, name in ipairs({ ... }) do
        if not cur then return nil end
        cur = cur:FindFirstChild(name)
    end
    if not cur or not cur:IsA("ModuleScript") then return nil end
    local ok, mod = pcall(require, cur)
    return ok and mod or nil
end

-- ==================== QUÉT 2-3 BXH RNG EVENT MỚI NHẤT ====================
local LeaderboardCmds = nil
local boardMetaCache = {}
local boardContestFlag = {}

local function GetLibrary()
    return ReplicatedStorage:FindFirstChild("Library")
end

local function GetLeaderboardCmds()
    if LeaderboardCmds then return LeaderboardCmds end
    local lib = GetLibrary()
    if lib then
        LeaderboardCmds = SafeRequire(lib, "Client", "LeaderboardCmds")
    end
    return LeaderboardCmds
end

local function CollectCandidateBoardIds()
    local ids = {}
    local seen = {}

    local function AddId(id, meta, isContest)
        if type(id) == "string" and id ~= "" and not seen[id] then
            seen[id] = true
            table.insert(ids, id)
        end
        if type(id) == "string" then
            if type(meta) == "table" and not boardMetaCache[id] then
                boardMetaCache[id] = meta
            end
            if isContest then
                boardContestFlag[id] = true
            end
        end
    end

    local dirNames = { "LeaderboardContests", "LeaderboardsV2", "Leaderboards" }
    local lib = GetLibrary()

    local dir = lib and lib:FindFirstChild("Directory")
    if dir then
        for _, dName in ipairs(dirNames) do
            local isContest = (dName == "LeaderboardContests")
            local mod = SafeRequire(dir, dName)
            if type(mod) == "table" then
                for k, v in pairs(mod) do
                    AddId(k, v, isContest)
                end
            end
        end
    end

    local rawDir = ReplicatedStorage:FindFirstChild("__DIRECTORY")
    if rawDir then
        for _, dName in ipairs(dirNames) do
            local isContest = (dName == "LeaderboardContests")
            local folder = rawDir:FindFirstChild(dName)
            if folder then
                if folder:IsA("ModuleScript") then
                    local ok, mod = pcall(require, folder)
                    if ok and type(mod) == "table" then
                        for k, v in pairs(mod) do
                            AddId(k, v, isContest)
                        end
                    end
                else
                    for _, child in ipairs(folder:GetChildren()) do
                        if child:IsA("ModuleScript") then
                            local ok, mod = pcall(require, child)
                            AddId(child.Name, ok and mod or nil, isContest)
                        end
                    end
                end
            end
        end
    end

    local cmds = GetLeaderboardCmds()
    if cmds and type(cmds.GetAll) == "function" then
        local okAll, allBoards = pcall(cmds.GetAll)
        if okAll and type(allBoards) == "table" then
            for k, v in pairs(allBoards) do
                if type(k) == "string" then
                    AddId(k, v, false)
                elseif type(v) == "string" then
                    AddId(v, nil, false)
                end
            end
        end
    end

    return ids
end

local function ExtractRankAndScore(state)
    if type(state) ~= "table" then return nil, 0 end

    local myData = type(state.LocalPlayer) == "table" and state.LocalPlayer or state
    local rank, score = nil, 0

    local r = tonumber(myData.GlobalRank or myData.Rank or myData.Position or myData.Placement)
    if r and r >= 1 and r == r and r < math.huge then
        rank = math.floor(r)
    end

    local s = tonumber(myData.Score or myData.Points or myData.Value)
    if s and s >= 0 and s == s and s < math.huge then
        score = math.floor(s)
    end

    return rank, score
end

local function QueryBoard(boardId)
    local cmds = GetLeaderboardCmds()
    if not cmds then return nil, 0, nil end

    local rank, score, rawState = nil, 0, nil

    if type(cmds.Get) == "function" then
        local okGet, state = pcall(cmds.Get, boardId)
        if okGet and type(state) == "table" then
            rawState = state
            rank, score = ExtractRankAndScore(state)
        end
    end

    if not rank and score == 0 and type(cmds.GetData) == "function" then
        local okData, stateData = pcall(cmds.GetData, boardId)
        if okData and type(stateData) == "table" then
            rawState = rawState or stateData
            rank, score = ExtractRankAndScore(stateData)
        end
    end

    return rank, score, rawState
end

local function GetBoardTimestamps(meta, state)
    local startTs, endTs = 0, 0
    local function Scan(tbl)
        if type(tbl) ~= "table" then return end
        local s = tonumber(tbl.StartTime or tbl.StartTimestamp or tbl.StartsAt or tbl.CreatedAt)
        if s and s > 1000000000 and s > startTs then
            startTs = s
        end
        local e = tonumber(tbl.EndTime or tbl.EndTimestamp or tbl.ExpireTime or tbl.EndsAt or tbl.FinishTime)
        if e and e > 1000000000 and e > endTs then
            endTs = e
        end
    end
    Scan(meta)
    Scan(state)
    if type(state) == "table" then
        Scan(state.Config)
        Scan(state.Metadata)
    end
    return startTs, endTs
end

local function IsBoardExpiredOrInactive(boardId, meta, state)
    if EXCLUDED_BOARDS[boardId] then
        return true
    end

    local nowUnix = os.time()

    local function CheckFlags(tbl)
        if type(tbl) ~= "table" then return false end
        if tbl.Ended == true or tbl.Expired == true or tbl.Archived == true or tbl.Disabled == true or tbl.Hidden == true then
            return true
        end
        if tbl.Active == false or tbl.Enabled == false then
            return true
        end
        return false
    end

    if CheckFlags(meta) or CheckFlags(state) then
        return true
    end
    if type(state) == "table" and (CheckFlags(state.Config) or CheckFlags(state.Metadata)) then
        return true
    end

    local startTs, endTs = GetBoardTimestamps(meta, state)
    if endTs > 0 and endTs <= nowUnix then
        return true
    end
    if startTs > 0 and startTs > (nowUnix + 60) then
        return true
    end

    return false
end

local cachedBoardList = nil
local lastListScan = 0

local function GetAllActiveBoards()
    local now = os.clock()
    if not cachedBoardList or #cachedBoardList == 0 or (now - lastListScan) >= 15 then
        lastListScan = now
        cachedBoardList = CollectCandidateBoardIds()
    end

    local nowUnix = os.time()
    local validBoards = {}

    for idx, boardId in ipairs(cachedBoardList) do
        local meta = boardMetaCache[boardId]
        local rank, score, rawState = QueryBoard(boardId)

        if not IsBoardExpiredOrInactive(boardId, meta, rawState) then
            local idLower = string.lower(boardId)
            local matchedKeyword = false
            for _, kw in ipairs(CONFIG.PREFERRED_KEYWORDS) do
                if kw ~= "" and string.find(idLower, string.lower(kw), 1, true) then
                    matchedKeyword = true
                    break
                end
            end

            -- Bỏ qua nếu không khớp từ khóa RNG (khi bật STRICT_TARGET_ONLY)
            if not (CONFIG.STRICT_TARGET_ONLY and not matchedKeyword) then
                local startTs, endTs = GetBoardTimestamps(meta, rawState)
                local isTimedActive = (endTs > nowUnix)
                local isContest = boardContestFlag[boardId] or (type(meta) == "table" and meta.Rewards ~= nil)
                local hasActivity = (rank ~= nil) or (score > 0)

                table.insert(validBoards, {
                    boardId = boardId,
                    rank = rank,
                    score = score,
                    matchedKeyword = matchedKeyword,
                    isTimedActive = isTimedActive,
                    isContest = isContest,
                    hasActivity = hasActivity,
                    startTs = startTs,
                    endTs = endTs,
                    order = idx,
                })
            end
        end
    end

    -- Ưu tiên sắp xếp: RNG -> Đang có thời gian đếm ngược -> Thời gian bắt đầu MỚI NHẤT -> Có điểm/rank -> Thứ tự xuất hiện sau cùng
    table.sort(validBoards, function(a, b)
        if a.matchedKeyword ~= b.matchedKeyword then
            return a.matchedKeyword
        end
        if a.isTimedActive ~= b.isTimedActive then
            return a.isTimedActive
        end
        if a.startTs ~= b.startTs then
            return a.startTs > b.startTs
        end
        if a.endTs ~= b.endTs then
            return a.endTs > b.endTs
        end
        if a.isContest ~= b.isContest then
            return a.isContest
        end
        if a.hasActivity ~= b.hasActivity then
            return a.hasActivity
        end
        return a.order > b.order
    end)

    local finalBoards = {}
    for _, item in ipairs(validBoards) do
        table.insert(finalBoards, item)
        if #finalBoards >= CONFIG.MAX_BOARDS_DISPLAY then
            break
        end
    end

    if #finalBoards == 0 then
        table.insert(finalBoards, {
            boardId = "None (RNG)",
            rank = nil,
            score = 0,
        })
    end

    return finalBoards
end

-- ==================== GIAO DIỆN GỘP: TÊN + FPS + 2-3 BXH RNG ====================
local function MakeDraggable(frame)
    local dragging = false
    local activeInput = nil
    local dragStart = Vector2.zero
    local startPos = frame.Position

    frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            dragging = true
            activeInput = input
            dragStart = Vector2.new(input.Position.X, input.Position.Y)
            startPos = frame.Position
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if not dragging or input ~= activeInput then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
        then
            local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input == activeInput then
            dragging = false
            activeInput = nil
        end
    end)
end

local function CreateIntegratedHud()
    local guiParent = GetSafeGuiParent()
    if not guiParent then return end

    for _, container in ipairs(GetAllGuiContainers()) do
        pcall(function()
            local old1 = container:FindFirstChild(GUI_NAME)
            if old1 then old1:Destroy() end
            local old2 = container:FindFirstChild("Auto_Leaderboard_HUD")
            if old2 then old2:Destroy() end
        end)
    end

    local lp = GetLocalPlayer()
    local W = 235
    local BASE_H = 26
    local ROW_H = 28

    local sg = Instance.new("ScreenGui")
    sg.Name = GUI_NAME
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true
    sg.DisplayOrder = MAX_DISPLAY_ORDER
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = guiParent

    ForceHudAboveOverlays(sg)

    for _, container in ipairs(GetAllGuiContainers()) do
        pcall(function()
            container.ChildAdded:Connect(function(child)
                if sg and sg.Parent then
                    task.defer(DemoteCompetingGui, child, sg)
                end
            end)
        end)
    end

    local frame = Instance.new("Frame")
    frame.Name = "AccountName"
    frame.Size = UDim2.new(0, W, 0, BASE_H + ROW_H * 2)
    frame.Position = UDim2.new(0.5, -(W / 2), 0, 2)
    frame.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
    frame.BackgroundTransparency = 0.15
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.ZIndex = 999998
    frame.Parent = sg

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 5)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = COLOR_BLUE_MAIN
    stroke.Thickness = 1
    stroke.Transparency = 0.45
    stroke.Parent = frame

    local headerLabel = Instance.new("TextLabel")
    headerLabel.Name = "Header"
    headerLabel.Size = UDim2.new(1, -12, 0, 18)
    headerLabel.Position = UDim2.new(0, 6, 0, 3)
    headerLabel.BackgroundTransparency = 1
    headerLabel.Font = Enum.Font.GothamBold
    headerLabel.TextSize = 11
    headerLabel.TextColor3 = COLOR_BLUE_MAIN
    headerLabel.TextXAlignment = Enum.TextXAlignment.Center
    headerLabel.TextTruncate = Enum.TextTruncate.AtEnd
    headerLabel.Text = (lp and lp.Name or "Unknown") .. " | FPS: --"
    headerLabel.ZIndex = 999999
    headerLabel.Parent = frame

    local body = Instance.new("TextLabel")
    body.Name = "LeaderboardBody"
    body.Size = UDim2.new(1, -12, 1, -24)
    body.Position = UDim2.new(0, 6, 0, 21)
    body.BackgroundTransparency = 1
    body.RichText = true
    body.Font = Enum.Font.GothamBold
    body.TextSize = 10
    body.LineHeight = 1.15
    body.TextColor3 = COLOR_BLUE_MAIN
    body.TextXAlignment = Enum.TextXAlignment.Center
    body.TextYAlignment = Enum.TextYAlignment.Top
    body.TextWrapped = true
    body.Text = "Đang quét BXH RNG..."
    body.ZIndex = 999999
    body.Parent = frame

    MakeDraggable(frame)

    local lastLbFetch = 0
    local lastLayerCheck = 0
    local cachedBoards = GetAllActiveBoards()
    local lastText = ""
    local hudTracker = {}

    local function UpdateHudDeltas(boards)
        for _, b in ipairs(boards) do
            local id = b.boardId
            if id and id ~= "None (RNG)" then
                local st = hudTracker[id]
                if not st then
                    st = {
                        lastRank = b.rank,
                        rankDelta = 0,
                        lastScore = (b.score and b.score > 0) and b.score or nil,
                        scoreDelta = 0,
                    }
                    hudTracker[id] = st
                else
                    if type(b.rank) == "number" then
                        if type(st.lastRank) == "number" and b.rank ~= st.lastRank then
                            st.rankDelta = st.lastRank - b.rank
                        end
                        st.lastRank = b.rank
                    end

                    if type(b.score) == "number" and b.score > 0 then
                        if type(st.lastScore) == "number" and b.score ~= st.lastScore then
                            st.scoreDelta = b.score - st.lastScore
                        end
                        st.lastScore = b.score
                    end
                end
            end
        end
    end

    UpdateHudDeltas(cachedBoards)

    task.spawn(function()
        task.wait(3.0)
        if not sg.Parent then return end
        ForceHudAboveOverlays(sg)
        cachedBoards = GetAllActiveBoards()
        UpdateHudDeltas(cachedBoards)
    end)

    local function RenderLeaderboard()
        local now = os.clock()

        if (now - lastLayerCheck) >= 1.0 then
            lastLayerCheck = now
            ForceHudAboveOverlays(sg)
        end

        if (now - lastLbFetch) >= 0.8 then
            lastLbFetch = now
            cachedBoards = GetAllActiveBoards()
            UpdateHudDeltas(cachedBoards)
        end

        local count = math.max(#cachedBoards, 1)
        frame.Size = UDim2.new(0, W, 0, BASE_H + (count * ROW_H))

        local lines = {}
        for _, b in ipairs(cachedBoards) do
            local st = hudTracker[b.boardId]
            local rankStr = b.rank and ("#" .. FormatCommas(b.rank)) or "Unranked"
            local scoreStr = FormatCommas(b.score)

            local rankDeltaBadge = st and FormatDeltaBadge(st.rankDelta) or ""
            local scoreDeltaBadge = st and FormatDeltaBadge(st.scoreDelta) or ""

            table.insert(lines, string.format('<font color="%s">%s</font>', COLOR_BLUE_HEX, EscapeRichText(b.boardId)))
            table.insert(lines, string.format("%s%s | %s%s", rankStr, rankDeltaBadge, scoreStr, scoreDeltaBadge))
        end

        local nextText = table.concat(lines, "\n")
        if nextText ~= lastText then
            lastText = nextText
            body.Text = nextText
        end
    end

    RenderLeaderboard()

    -- Lớp 3: Đo FPS thực tế + Phanh luồng Render nếu vượt TARGET_FPS
    local frameCount = 0
    local lastTick = os.clock()
    local frameStart = os.clock()

    RunService.RenderStepped:Connect(function()
        if not sg.Parent then return end

        frameCount += 1
        local now = os.clock()

        if now - lastTick >= 1 then
            local fps = math.floor(frameCount / (now - lastTick) + 0.5)
            local curPlayer = Players.LocalPlayer
            headerLabel.Text = string.format("%s | FPS: %d", (curPlayer and curPlayer.Name) or "Unknown", fps)
            frameCount = 0
            lastTick = now
        end

        pcall(RenderLeaderboard)

        local elapsed = os.clock() - frameStart
        if elapsed < FRAME_TIME then
            local targetEnd = frameStart + FRAME_TIME
            while os.clock() < targetEnd do
            end
        end
        frameStart = os.clock()
    end)
end

CreateIntegratedHud()
