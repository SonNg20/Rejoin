--!optimize 2
-- Managed by SONNG REJOIN v4.9: Crash-Safe Multi-Tab Headless (Zero-Thrash RAM + 5 FPS Idle)
local HEADLESS_CFG_SIG = "sonng_v91_safe_10tab_8_5"
if getgenv and getgenv().__SONNG_HEADLESS_SIG == HEADLESS_CFG_SIG and getgenv().__SONNG_HEADLESS_ACTIVE then return end
local HEADLESS_RUN_ID = 0
if getgenv then
    getgenv().__SONNG_DISABLED_RCONNS = {}
    getgenv().__SONNG_HEADLESS_RAM = true
    getgenv().__SONNG_HEADLESS_ACTIVE = true
    getgenv().__SONNG_HEADLESS_SIG = HEADLESS_CFG_SIG
    getgenv().__SONNG_HEADLESS_RUN = (tonumber(getgenv().__SONNG_HEADLESS_RUN) or 0) + 1
    HEADLESS_RUN_ID = getgenv().__SONNG_HEADLESS_RUN

    getgenv().SonngOptiStop = function(restoreFps)
        local g = getgenv()
        g.__SONNG_HEADLESS_ACTIVE = false
        g.__SONNG_HEADLESS_DONE = false
        g.__SONNG_HEADLESS_SIG = nil
        g.__SONNG_HEADLESS_RUN = (tonumber(g.__SONNG_HEADLESS_RUN) or 0) + 1
        for _, k in ipairs({ "__SONNG_HEADLESS_CONN", "__SONNG_HEADLESS_REP_CONN", "__SONNG_HEADLESS_FX_NET_CONN" }) do
            local c = g[k]
            if c then pcall(function() c:Disconnect() end) end
            g[k] = nil
        end
        pcall(function() game:GetService("RunService"):Set3dRenderingEnabled(true) end)
        pcall(function()
            local pl = game:GetService("Players").LocalPlayer
            local pg = pl and pl:FindFirstChildOfClass("PlayerGui")
            local bd = pg and pg:FindFirstChild("SonngNo3dBackdrop")
            if bd then bd:Destroy() end
        end)
        local raw = g.__SONNG_ORIG_SETFPSCAP
        g.__SONNG_FPS_WRAPPER = nil
        g.__SONNG_FPS_WRAPPED = false
        if type(raw) == "function" then
            pcall(function() g.setfpscap = raw end)
            pcall(raw, tonumber(restoreFps) or 60)
        end
        return true
    end
end

local function isCurrentRun()
    if not getgenv then return true end
    local g = getgenv()
    return g.__SONNG_HEADLESS_ACTIVE == true and g.__SONNG_HEADLESS_RUN == HEADLESS_RUN_ID
end

local DISABLE_3D_RENDER = true
local TARGET_FPS_CAP = 10
local IDLE_FPS_CAP = 5
local GOVERNOR_BOOT_CLOCK = os.clock()
local fpsBoostUntil = GOVERNOR_BOOT_CLOCK + 140

local function currentFpsCap()
    local nowC = os.clock()
    if IDLE_FPS_CAP >= TARGET_FPS_CAP or nowC < fpsBoostUntil or (nowC - GOVERNOR_BOOT_CLOCK) < 90 then
        return TARGET_FPS_CAP
    end
    local okWait, holdBoot = pcall(function()
        local rs = game:GetService("ReplicatedStorage")
        local lib = rs and rs:FindFirstChild("Library")
        if lib and (lib:FindFirstChild("Variables") or (lib:FindFirstChild("Client") and lib.Client:FindFirstChild("Variables"))) then
            local pl = game:GetService("Players").LocalPlayer
            if pl and pl:GetAttribute("__LOADED") ~= true and (nowC - GOVERNOR_BOOT_CLOCK) < 170 then
                return true
            end
        end
        return false
    end)
    if okWait and holdBoot then
        return TARGET_FPS_CAP
    end
    return IDLE_FPS_CAP
end

local FAST_FLAGS = {
    {"DFIntTextureCompositorActiveJobs", "TextureCompositorActiveJobs", "1"},
    {"DFIntPerformanceControlTextureQualityBestUtility", "PerformanceControlTextureQualityBestUtility", "-1"},
    {"DFIntCSGLevelOfDetailSwitchingDistance", "CSGLevelOfDetailSwitchingDistance", "0"},
    {"FFlagDebugSkyGray", "DebugSkyGray", "true"},
    {"DFIntDebugFRMQualityLevelOverride", "DebugFRMQualityLevelOverride", "1"},
    {"FIntFRMMinGrassDistance", "FRMMinGrassDistance", "0"},
    {"FIntFRMMaxGrassDistance", "FRMMaxGrassDistance", "0"},
    {"DFIntTaskSchedulerTargetFps", "TaskSchedulerTargetFps", "10"},
    {"FIntRenderLocalLightUpdatesMax", "RenderLocalLightUpdatesMax", "0"},
    {"FIntRenderLocalLightUpdatesMin", "RenderLocalLightUpdatesMin", "0"},
    {"DFIntHttpCacheCleanMinFilesRequired", "HttpCacheCleanMinFilesRequired", "1"},
    {"DFIntHttpCacheCleanMaxFilesToKeep", "HttpCacheCleanMaxFilesToKeep", "1"},
    {"DFIntHttpCacheCleanScheduleAfterMs", "HttpCacheCleanScheduleAfterMs", "20000"},
    {"FIntRenderMaxShadowAtlasUsageBeforeDownscale", "RenderMaxShadowAtlasUsageBeforeDownscale", "0"},
    {"FIntDebugForceMSAASamples", "DebugForceMSAASamples", "0"},
    {"FIntTerrainOTAMaxTextureSize", "TerrainOTAMaxTextureSize", "4"},
    {"DFIntTextureCompositorLowResFactor", "TextureCompositorLowResFactor", "4"},
    {"FFlagTextureCompositorEagerRebake", "TextureCompositorEagerRebake", "false"},
    {"FIntDebugTextureManagerSkipMips", "DebugTextureManagerSkipMips", "8"},
    {"DFIntDebugLimitMinTextureResolutionWhenSkipMips", "DebugLimitMinTextureResolutionWhenSkipMips", "8"},
    {"DFIntAssetPreloading", "AssetPreloading", "0"},
    {"DFIntNumAssetsMaxToPreload", "NumAssetsMaxToPreload", "0"},
    {"DFIntMaxMissedWorldStepsRemembered", "MaxMissedWorldStepsRemembered", "1"},
    {"DFFlagDisableDPIScale", "DisableDPIScale", "true"},
    {"FIntRenderMeshOptimizeVertexBuffer", "RenderMeshOptimizeVertexBuffer", "1"},
    {"FFlagVideoCaptureServiceEnabled", "VideoCaptureServiceEnabled", "false"},
    {"FIntGraphicsOptimizationModeFRMFrameRateTarget", "GraphicsOptimizationModeFRMFrameRateTarget", "1"},
    {"DFIntGraphicsOptimizationModePerformanceScalePercent", "GraphicsOptimizationModePerformanceScalePercent", "10"},
    {"FFlagFastGPULightCulling3", "FastGPULightCulling3", "true"},
    {"FFlagEnableInGameMenuChrome", "EnableInGameMenuChrome", "false"},
    {"FFlagEnableBubbleChatFromChatService", "EnableBubbleChatFromChatService", "false"},
    {"DFIntRenderClampRoughnessMax", "RenderClampRoughnessMax", "0"},
    {"DFIntPerformanceControlSoundCacheFixedHeadroomMB", "PerformanceControlSoundCacheFixedHeadroomMB", "1"},
    {"FIntVulkanAllocatorMaxPooledAllocationKB", "VulkanAllocatorMaxPooledAllocationKB", "32"},
    {"FIntLuauGcGoal", "LuauGcGoal", "105"},
    {"FIntLuauGcGoalStartup", "LuauGcGoalStartup", "130"},
    {"FIntLuauGcStartupWorkingSetMb", "LuauGcStartupWorkingSetMb", "24"},
    {"DFIntLuauGcStepMul", "LuauGcStepMul", "300"},
    {"DFIntLuauGcStepSizeKb", "LuauGcStepSizeKb", "16"},
    {"FIntDefaultMeshCacheSizeMB", "DefaultMeshCacheSizeMB", "2"},
    {"DFIntNetworkStreamingGCMaxMicroSecondLimit", "NetworkStreamingGCMaxMicroSecondLimit", "8000"},
    {"DFIntNetworkStreamingGCUrgentMaxMicroSecondLimit", "NetworkStreamingGCUrgentMaxMicroSecondLimit", "12000"},
    {"DFIntStreamJobNOUVolumeCap", "StreamJobNOUVolumeCap", "1000"},
    {"DFIntMaxClientSimulationRadius", "MaxClientSimulationRadius", "120"},
    {"FFlagAdServiceEnabled", "AdServiceEnabled", "false"},
    {"FFlagAnimationClipMemCacheEnabled", "AnimationClipMemCacheEnabled", "false"},
    {"FFlagRenderNoLowFrmBloom", "RenderNoLowFrmBloom", "true"},
    {"FFlagRenderReleaseDeviceCacheOnGarbageCollect", "RenderReleaseDeviceCacheOnGarbageCollect", "true"},
    {"DFIntUITextureHighMaxTotalTextureMemoryMB", "UITextureHighMaxTotalTextureMemoryMB", "8"},
    {"DFIntUITextureLowMaxTotalTextureMemoryMB", "UITextureLowMaxTotalTextureMemoryMB", "4"},
    {"DFIntRenderTextureTargetPercentUsageOfRam", "RenderTextureTargetPercentUsageOfRam", "8"},
    {"DFIntRenderTextureMipBias", "RenderTextureMipBias", "4"},
    {"FFlagRenderParticlesCapNonVisibleEmission", "RenderParticlesCapNonVisibleEmission", "true"},
    {"DFIntMaxAudibleSoundChannels", "MaxAudibleSoundChannels", "2"},
    {"FIntSoundCacheMinBudgetMB", "SoundCacheMinBudgetMB", "1"},
    {"FIntAnimationClipCacheBytes", "AnimationClipCacheBytes", "2097152"},
    {"DFIntTerrainGpuMeshMemoryTargetMib", "TerrainGpuMeshMemoryTargetMib", "2"},
    {"DFFlagStreamingUnsubscribedTerrainGCEveryStep", "StreamingUnsubscribedTerrainGCEveryStep", "true"},
    {"DFIntMemCacheMaxCapacityMB", "MemCacheMaxCapacityMB", "2"},
    {"FFlagHttpCacheForcedAssetEviction", "HttpCacheForcedAssetEviction", "true"},
    {"FFlagFixTextureCompositorFramebufferManagement2", "FixTextureCompositorFramebufferManagement2", "true"},
    {"DFIntMaxCompressedStreamsMemory", "MaxCompressedStreamsMemory", "16777216"},
    {"DFIntPhysicsStepLimitMaxFPS", "PhysicsStepLimitMaxFPS", "25"},
    {"DFIntPhysicsStepLimitDutyPercent", "PhysicsStepLimitDutyPercent", "50"},
    {"DFFlagRakNetCapSplitPacketAllocation", "RakNetCapSplitPacketAllocation", "true"},
    {"DFFlagRakNetLimitReceiveQueue", "RakNetLimitReceiveQueue", "true"},
    {"DFFlagRakNetEnsureAckSendLoopIsFinite", "RakNetEnsureAckSendLoopIsFinite", "true"},
    {"DFFlagRakNetDetectRecvThreadOverload", "RakNetDetectRecvThreadOverload", "true"},
    {"DFFlagPerformanceControlLowPowerTextureQualityEnabled", "PerformanceControlLowPowerTextureQualityEnabled", "true"},
    {"DFIntPerformanceControlLowPowerTextureQualityPercent", "PerformanceControlLowPowerTextureQualityPercent", "20"},
    {"DFFlagDebugMuteVoiceOutputThroughFmod", "DebugMuteVoiceOutputThroughFmod", "true"},
}

local function applyFastFlags()
    if not setfflag then return end
    for _, item in ipairs(FAST_FLAGS) do
        pcall(setfflag, item[2], item[3])
        pcall(setfflag, item[1], item[3])
    end
end

local function reapplyDynamicFastFlags()
    if not setfflag then return end
    for _, item in ipairs(FAST_FLAGS) do
        if item[1]:sub(1, 1) == "D" then
            pcall(setfflag, item[2], item[3])
            pcall(setfflag, item[1], item[3])
        end
    end
end

local function enforceFpsGovernor()
    local g = getgenv and getgenv() or nil
    local capNow = currentFpsCap()
    local rawCap = (g and g.__SONNG_ORIG_SETFPSCAP) or setfpscap
    if g and type(rawCap) == "function" then
        g.__SONNG_ORIG_SETFPSCAP = rawCap
        g.__SONNG_FPS_CAP = capNow
        if not g.__SONNG_FPS_WRAPPED or g.setfpscap ~= g.__SONNG_FPS_WRAPPER then
            local wrapper = function(n)
                local cap = tonumber(g.__SONNG_FPS_CAP) or 0
                local v = tonumber(n) or cap
                if g.__SONNG_HEADLESS_ACTIVE and cap > 0 and (v <= 0 or v > cap) then
                    v = cap
                end
                return rawCap(v)
            end
            local fnWrap = wrapper
            if newcclosure then
                local okW, cw = pcall(newcclosure, wrapper)
                if okW and type(cw) == "function" then fnWrap = cw end
            end
            g.__SONNG_FPS_WRAPPER = fnWrap
            g.__SONNG_FPS_WRAPPED = true
            pcall(function() g.setfpscap = fnWrap end)
        end
    end
    if type(rawCap) == "function" then
        pcall(rawCap, capNow)
    end
end

local function applyEngineCaps(allowDisable3D)
    enforceFpsGovernor()
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
    end)
    pcall(function()
        local ugs = UserSettings():GetService("UserGameSettings")
        ugs.MasterVolume = 0
        ugs.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1
        pcall(function() ugs.ReducedMotion = true end)
        pcall(function() ugs.VignetteEnabled = false end)
    end)
    if allowDisable3D then
        pcall(function()
            local rs = game:GetService("RunService")
            rs:Set3dRenderingEnabled(not DISABLE_3D_RENDER)
        end)
    end
    pcall(function()
        local ws = game:GetService("Workspace")
        local lt = game:GetService("Lighting")
        if sethiddenproperty then
            pcall(sethiddenproperty, lt, "Technology", Enum.Technology.Compatibility)
            pcall(sethiddenproperty, lt, "PrioritizeLightingQuality", false)
            pcall(sethiddenproperty, ws, "PhysicsSteppingMethod", Enum.PhysicsSteppingMethod.Adaptive)
            pcall(sethiddenproperty, ws, "InterpolationThrottling", Enum.InterpolationThrottlingMode.Enabled)
            pcall(sethiddenproperty, ws, "MeshPartHeadsAndAccessories", Enum.MeshPartHeadsAndAccessories.Disabled)
            pcall(sethiddenproperty, ws, "ClientAnimatorThrottling", Enum.ClientAnimatorThrottlingMode.Enabled)
            pcall(sethiddenproperty, ws, "Retargeting", Enum.AnimatorRetargetingMode.Disabled)
        end
        lt.GlobalShadows = false
        lt.FogEnd = 9e9
        lt.Brightness = 0
        pcall(function() lt.EnvironmentDiffuseScale = 0; lt.EnvironmentSpecularScale = 0 end)
        if ws.StreamingEnabled then
            pcall(function() ws.StreamingMinRadius = 64; ws.StreamingTargetRadius = 128 end)
        end
    end)
    pcall(function()
        local stg = game:GetService("StarterGui")
        stg:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
        pcall(function() stg:SetCore("BadgesNotificationsActive", false) end)
        pcall(function() stg:SetCore("PointsNotificationsActive", false) end)
    end)
end

local PS99_RUNTIME_MUTE_GUIS = {
    ["GUIFX Holder"] = true, ["WelcomeBackFlyLayer"] = true, ["EggOpenAnimation"] = true,
    ["ArrowHolder"] = true, ["RandomDrops"] = true, ["GoalsSide"] = true, ["MainLeft"] = true,
    ["ProgressBars"] = true, ["Notifications"] = true, ["Tutorial"] = true, ["DummyGui"] = true,
    ["IslandChanged"] = true, ["RankUp"] = true, ["MasteryPerk"] = true, ["Rebirth"] = true,
    ["_PETMODELS"] = true, ["ExclusiveShop"] = true, ["Inventory"] = true, ["_MACHINES"] = true,
    ["Guilds"] = true, ["Rank"] = true, ["Leagues"] = true, ["_INSTANCES"] = true,
    ["_MISC"] = true, ["EventPass"] = true, ["InventorySelect"] = true, ["PaidPowerup"] = true,
    ["TradeWindow"] = true, ["ExclusiveRaffle"] = true, ["FeastPass"] = true, ["WagerWindow"] = true,
    ["Enchants"] = true, ["Mastery"] = true, ["Ultimates"] = true, ["TeleportMap"] = true,
    ["BoothHistory"] = true, ["SecurityPin"] = true, ["Message"] = true, ["BoothPrompt"] = true,
    ["FarmInventory"] = true, ["Box"] = true, ["FreePet"] = true, ["PlayerProfile"] = true,
    ["LoginStreak"] = true, ["InviteFriends"] = true, ["TradeHistory"] = true, ["Settings"] = true,
    ["LuckyBlockDeal"] = true, ["FantasypackDeal"] = true, ["StarterpackDeal"] = true,
    ["Changelog"] = true, ["RaidSummary"] = true, ["Keybinds"] = true, ["Goal"] = true,
}

task.spawn(function()
    if not game:IsLoaded() then game.Loaded:Wait() end
    task.wait(2.5)
    if not isCurrentRun() then return end

    applyFastFlags()
    applyEngineCaps(false)

    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Lighting = game:GetService("Lighting")
    local Workspace = game:GetService("Workspace")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local SoundService = game:GetService("SoundService")
    local VirtualUser = game:GetService("VirtualUser")

    local lp = Players.LocalPlayer
    while not lp do
        Players.PlayerAdded:Wait()
        lp = Players.LocalPlayer
    end

    task.wait(3.0)
    if not isCurrentRun() then return end
    applyEngineCaps(true)

    pcall(function()
        lp.Idled:Connect(function()
            if not isCurrentRun() then return end
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.zero)
            end)
        end)
    end)

    pcall(function()
        local lib = ReplicatedStorage:FindFirstChild("Library")
        local varsInst = lib and (lib:FindFirstChild("Variables") or (lib:FindFirstChild("Client") and lib.Client:FindFirstChild("Variables")))
        if varsInst and varsInst:IsA("ModuleScript") then
            local okV, vars = pcall(require, varsInst)
            if okV and type(vars) == "table" then vars.PotatoMode = true end
        end
    end)

    pcall(function()
        local pg = lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 5)
        if pg and not pg:FindFirstChild("SonngNo3dBackdrop") then
            local sg = Instance.new("ScreenGui")
            sg.Name = "SonngNo3dBackdrop"
            sg.DisplayOrder = -2147483648
            sg.IgnoreGuiInset = true
            sg.ResetOnSpawn = false
            local fr = Instance.new("Frame")
            fr.Size = UDim2.fromScale(1, 1)
            fr.BorderSizePixel = 0
            fr.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
            fr.Parent = sg
            sg.Parent = pg
        end
        if pg then
            for _, sg in ipairs(pg:GetChildren()) do
                if sg:IsA("ScreenGui") and PS99_RUNTIME_MUTE_GUIS[sg.Name] then
                    pcall(function() sg.Enabled = false end)
                end
            end
            pg.ChildAdded:Connect(function(sg)
                if isCurrentRun() and sg:IsA("ScreenGui") and PS99_RUNTIME_MUTE_GUIS[sg.Name] then
                    pcall(function() sg.Enabled = false end)
                end
            end)
        end
    end)

    local function stripInst(inst)
        if not inst then return end
        local cls = inst.ClassName
        if cls == "ParticleEmitter" or cls == "Trail" or cls == "Beam" or cls == "Fire" or cls == "Smoke" or cls == "Sparkles" then
            pcall(function() inst.Enabled = false end)
        elseif cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" or cls == "Highlight" then
            pcall(function() inst.Enabled = false end)
        elseif cls == "BillboardGui" or cls == "SurfaceGui" then
            pcall(function() inst.Enabled = false end)
        elseif cls == "Decal" or cls == "Texture" then
            pcall(function() inst.Transparency = 1; inst.Texture = "" end)
        elseif cls == "Sound" then
            pcall(function()
                inst.Volume = 0
                if inst.Looped then inst.Looped = false; inst:Stop(); inst.SoundId = "" end
            end)
        elseif cls == "MeshPart" then
            pcall(function()
                inst.Material = Enum.Material.SmoothPlastic
                inst.CastShadow = false
                inst.Reflectance = 0
                inst.TextureID = ""
            end)
        elseif cls == "Part" or cls == "WedgePart" or cls == "CornerWedgePart" then
            pcall(function()
                inst.Material = Enum.Material.SmoothPlastic
                inst.CastShadow = false
                inst.Reflectance = 0
            end)
        end
    end

    pcall(function()
        for _, c in ipairs(Lighting:GetChildren()) do
            if c:IsA("PostEffect") then pcall(function() c.Enabled = false end) end
        end
        local ter = Workspace:FindFirstChildOfClass("Terrain")
        if ter then
            ter.WaterWaveSize = 0
            ter.WaterWaveSpeed = 0
            ter.WaterReflectance = 0
            ter.WaterTransparency = 1
            pcall(function() ter.Decoration = false end)
        end
        SoundService.AmbientReverb = Enum.ReverbType.NoReverb
    end)

    task.spawn(function()
        local okD, desc = pcall(function() return Workspace:GetDescendants() end)
        if okD and desc then
            local t0 = os.clock()
            for i, inst in ipairs(desc) do
                if not isCurrentRun() then break end
                stripInst(inst)
                if (i % 64) == 0 and (os.clock() - t0) >= 0.002 then
                    task.wait()
                    t0 = os.clock()
                end
            end
        end
    end)

    local conn = Workspace.DescendantAdded:Connect(function(inst)
        if isCurrentRun() then stripInst(inst) end
    end)
    if getgenv then getgenv().__SONNG_HEADLESS_CONN = conn end
    if getgenv then getgenv().__SONNG_HEADLESS_DONE = true end

    local tickCount = 0
    while isCurrentRun() do
        task.wait(15)
        if not isCurrentRun() then break end
        tickCount = tickCount + 1
        enforceFpsGovernor()
        if DISABLE_3D_RENDER then
            pcall(function() RunService:Set3dRenderingEnabled(false) end)
        end
        if (tickCount % 2) == 0 then
            pcall(collectgarbage, "step", 200)
        end
        if (tickCount % 20) == 0 then
            reapplyDynamicFastFlags()
        end
    end
end)
