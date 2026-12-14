--!optimize 2
-- Managed by One-Click Rejoin: Peak Headless v8.3 (Zero-Thrash RAM-First + Budgeted Queue Strip + Telemetry Bridge)
local HEADLESS_CFG_SIG = "v83_true_12_8_192_opt118"
if getgenv and getgenv().__ONECLICK_HEADLESS_SIG == HEADLESS_CFG_SIG and getgenv().__ONECLICK_HEADLESS_ACTIVE then return end
local HEADLESS_RUN_ID = 0
if getgenv then
    -- Safe live signature upgrade: never call :Enable() on cached connection userdata (prevents native SIGSEGV on freed remotes in Delta)
    -- Newly-whitelisted scripts & RunService connections are selectively restored below via live Instance/getconnections queries.
    getgenv().__ONECLICK_DISABLED_RCONNS = {}
    getgenv().__ONECLICK_HEADLESS_RAM = true
    getgenv().__ONECLICK_HEADLESS_ACTIVE = true
    getgenv().__ONECLICK_HEADLESS_SIG = HEADLESS_CFG_SIG
    getgenv().__ONECLICK_HEADLESS_RUN = (tonumber(getgenv().__ONECLICK_HEADLESS_RUN) or 0) + 1
    HEADLESS_RUN_ID = getgenv().__ONECLICK_HEADLESS_RUN
    -- Clean stop toggle: getgenv().DuckkyOptiStop() disconnects all optimizer listeners, re-enables 3D/GUIs/scripts and restores setfpscap
    getgenv().DuckkyOptiStop = function(restoreFps)
        local g = getgenv()
        g.__ONECLICK_HEADLESS_ACTIVE = false
        g.__ONECLICK_HEADLESS_DONE = false
        g.__ONECLICK_HEADLESS_SIG = nil
        g.__ONECLICK_HEADLESS_RUN = (tonumber(g.__ONECLICK_HEADLESS_RUN) or 0) + 1
        for _, k in ipairs({ "__ONECLICK_HEADLESS_CONN", "__ONECLICK_HEADLESS_REP_CONN", "__ONECLICK_HEADLESS_FX_NET_CONN" }) do
            local c = g[k]
            if c then pcall(function() c:Disconnect() end) end
            g[k] = nil
        end
        for _, k in ipairs({ "__ONECLICK_HEADLESS_EXTRA_CONNS", "__ONECLICK_HEADLESS_PLAYER_CONNS", "__ONECLICK_HEADLESS_ANIM_CONNS" }) do
            local t = g[k]
            if type(t) == "table" then
                for _, c in pairs(t) do pcall(function() c:Disconnect() end) end
            end
            g[k] = nil
        end
        if type(g.__ONECLICK_DISABLED_SCRIPTS) == "table" then
            for _, s in ipairs(g.__ONECLICK_DISABLED_SCRIPTS) do
                pcall(function() if s and s.Parent then s.Disabled = false end end)
            end
            g.__ONECLICK_DISABLED_SCRIPTS = {}
        end
        if type(g.__ONECLICK_DISABLED_GUIS) == "table" then
            for sg in pairs(g.__ONECLICK_DISABLED_GUIS) do
                pcall(function() if sg and sg.Parent then sg.Enabled = true end end)
            end
            g.__ONECLICK_DISABLED_GUIS = {}
        end
        if type(g.__ONECLICK_DISABLED_CGUIS) == "table" then
            for cg in pairs(g.__ONECLICK_DISABLED_CGUIS) do
                pcall(function() if cg and cg.Parent then cg.Enabled = true end end)
            end
            g.__ONECLICK_DISABLED_CGUIS = {}
        end
        if type(g.__ONECLICK_HIDDEN_RGUI_FRAMES) == "table" then
            for rf in pairs(g.__ONECLICK_HIDDEN_RGUI_FRAMES) do
                pcall(function() if rf and rf.Parent then rf.Visible = true end end)
            end
            g.__ONECLICK_HIDDEN_RGUI_FRAMES = {}
        end
        if g.__ONECLICK_ORIG_CAM_TYPE ~= nil then
            pcall(function()
                local cam = game:GetService("Workspace").CurrentCamera
                if cam then cam.CameraType = g.__ONECLICK_ORIG_CAM_TYPE end
            end)
            g.__ONECLICK_ORIG_CAM_TYPE = nil
        end
        g.__ONECLICK_MUTED_WORLDFX = {}
        if type(g.__ONECLICK_HEADLESS_FX_STUBS) == "table" then
            for _, sc in pairs(g.__ONECLICK_HEADLESS_FX_STUBS) do pcall(function() sc:Disconnect() end) end
        end
        g.__ONECLICK_HEADLESS_FX_STUBS = nil
        pcall(function() game:GetService("RunService"):Set3dRenderingEnabled(true) end)
        pcall(function()
            local pl = game:GetService("Players").LocalPlayer
            local pg = pl and pl:FindFirstChildOfClass("PlayerGui")
            local bd = pg and pg:FindFirstChild("OneClickNo3dBackdrop")
            if bd then bd:Destroy() end
        end)
        pcall(function()
            local gs = game:GetService("GuiService")
            gs.TouchControlsEnabled = true
            gs.AutoSelectGuiEnabled = true
            pcall(function() gs.GuiNavigationEnabled = true end)
        end)
        pcall(function() game:GetService("Chat").BubbleChatEnabled = true end)
        pcall(function()
            local ss = game:GetService("SoundService")
            pcall(function() ss.DefaultListenerLocation = Enum.ListenerLocation.Default end)
            pcall(function() ss.DopplerScale = 1 end)
            pcall(function() ss.RolloffScale = 1 end)
        end)
        pcall(function()
            local stg = game:GetService("StarterGui")
            pcall(function() stg:SetCore("BadgesNotificationsActive", true) end)
            pcall(function() stg:SetCore("PointsNotificationsActive", true) end)
        end)
        local raw = g.__ONECLICK_ORIG_SETFPSCAP
        g.__ONECLICK_FPS_WRAPPER = nil
        g.__ONECLICK_FPS_WRAPPED = false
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
    return g.__ONECLICK_HEADLESS_ACTIVE == true and g.__ONECLICK_HEADLESS_RUN == HEADLESS_RUN_ID
end

local DISABLE_3D_RENDER = true
local TARGET_FPS_CAP = 12
-- Dynamic FPS: full cap while booting / Delta key / teleport settle, idle cap once the tab is steady in-game
local IDLE_FPS_CAP = 8
local GOVERNOR_BOOT_CLOCK = os.clock()
local fpsBoostUntil = GOVERNOR_BOOT_CLOCK + 150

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
            if pl and pl:GetAttribute("__LOADED") ~= true and (nowC - GOVERNOR_BOOT_CLOCK) < 180 then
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
    {"DFFlagDebugPauseVoxelizer", "DebugPauseVoxelizer", "true"},
    {"DFIntTextureCompositorActiveJobs", "TextureCompositorActiveJobs", "1"},
    {"DFIntPerformanceControlTextureQualityBestUtility", "PerformanceControlTextureQualityBestUtility", "-1"},
    {"DFIntCSGLevelOfDetailSwitchingDistance", "CSGLevelOfDetailSwitchingDistance", "0"},
    {"DFIntCSGLevelOfDetailSwitchingDistanceL12", "CSGLevelOfDetailSwitchingDistanceL12", "0"},
    {"DFIntCSGLevelOfDetailSwitchingDistanceL23", "CSGLevelOfDetailSwitchingDistanceL23", "0"},
    {"DFIntCSGLevelOfDetailSwitchingDistanceL34", "CSGLevelOfDetailSwitchingDistanceL34", "0"},
    {"FFlagDebugSkyGray", "DebugSkyGray", "true"},
    {"DFIntDebugFRMQualityLevelOverride", "DebugFRMQualityLevelOverride", "1"},
    {"FIntFRMMinGrassDistance", "FRMMinGrassDistance", "0"},
    {"FIntFRMMaxGrassDistance", "FRMMaxGrassDistance", "0"},
    {"FIntTaskSchedulerAutoThreadLimit", "TaskSchedulerAutoThreadLimit", "2"},
    {"DFIntTaskSchedulerTargetFps", "TaskSchedulerTargetFps", tostring(math.max(8, tonumber(TARGET_FPS_CAP) or 12))},
    {"FIntTaskSchedulerThreadMin", "TaskSchedulerThreadMin", "1"},
    {"DFIntDebugDynamicRenderKiloPixels", "DebugDynamicRenderKiloPixels", "16"},
    {"DFIntMaxFrameBufferSize", "MaxFrameBufferSize", "1"},
    {"FIntRenderLocalLightUpdatesMax", "RenderLocalLightUpdatesMax", "0"},
    {"FIntRenderLocalLightUpdatesMin", "RenderLocalLightUpdatesMin", "0"},
    {"DFIntHttpCacheCleanMinFilesRequired", "HttpCacheCleanMinFilesRequired", "1"},
    {"DFIntHttpCacheCleanMaxFilesToKeep", "HttpCacheCleanMaxFilesToKeep", "1"},
    {"DFIntHttpCacheAsyncWriterMaxPendingSize", "HttpCacheAsyncWriterMaxPendingSize", "1048576"},
    {"DFIntHttpCacheCleanScheduleAfterMs", "HttpCacheCleanScheduleAfterMs", "30000"},
    {"DFIntHttpCurlMaxCachedHandlesPerHost", "HttpCurlMaxCachedHandlesPerHost", "2"},
    {"DFIntHttpCurlConnectionCacheSize", "HttpCurlConnectionCacheSize", "4"},
    {"FIntGrassMovementReducedMotionFactor", "GrassMovementReducedMotionFactor", "0"},
    {"DFIntBatchThumbnailResultsSizeCap", "BatchThumbnailResultsSizeCap", "1"},
    {"DFIntContentProviderPreloadHangTelemetryHundredthsPercentage", "ContentProviderPreloadHangTelemetryHundredthsPercentage", "0"},
    {"FIntRenderMaxShadowAtlasUsageBeforeDownscale", "RenderMaxShadowAtlasUsageBeforeDownscale", "0"},
    {"FIntDebugForceMSAASamples", "DebugForceMSAASamples", "0"},
    {"FIntTerrainOTAMaxTextureSize", "TerrainOTAMaxTextureSize", "4"},
    {"FIntRenderLocalLightFadeInMs", "RenderLocalLightFadeInMs", "0"},
    {"DFIntTextureCompositorLowResFactor", "TextureCompositorLowResFactor", "4"},
    {"FFlagTextureCompositorEagerRebake", "TextureCompositorEagerRebake", "false"},
    {"FIntDebugTextureManagerSkipMips", "DebugTextureManagerSkipMips", "8"},
    {"DFIntDebugLimitMinTextureResolutionWhenSkipMips", "DebugLimitMinTextureResolutionWhenSkipMips", "8"},
    {"FIntTerrainArraySliceSize", "TerrainArraySliceSize", "0"},
    {"DFIntAssetPreloading", "AssetPreloading", "0"},
    {"DFIntNumAssetsMaxToPreload", "NumAssetsMaxToPreload", "0"},
    {"DFIntMaxMissedWorldStepsRemembered", "MaxMissedWorldStepsRemembered", "1"},
    {"DFFlagDisableDPIScale", "DisableDPIScale", "true"},
    {"FIntRenderMeshOptimizeVertexBuffer", "RenderMeshOptimizeVertexBuffer", "1"},
    {"FFlagVideoCaptureServiceEnabled", "VideoCaptureServiceEnabled", "false"},
    {"FIntGraphicsOptimizationModeFRMFrameRateTarget", "GraphicsOptimizationModeFRMFrameRateTarget", "1"},
    {"FIntGraphicsOptimizationModeMaxFrameTimeTargetMs", "GraphicsOptimizationModeMaxFrameTimeTargetMs", "1000"},
    {"DFIntGraphicsOptimizationModePerformanceScalePercent", "GraphicsOptimizationModePerformanceScalePercent", "10"},
    {"FFlagFastGPULightCulling3", "FastGPULightCulling3", "true"},
    {"FFlagUserSoundsUseRelativeVelocity2", "UserSoundsUseRelativeVelocity2", "true"},
    {"FFlagEnableInGameMenuChrome", "EnableInGameMenuChrome", "false"},
    {"FFlagEnableInGameMenuModernization", "EnableInGameMenuModernization", "false"},
    {"FFlagEnableBubbleChatFromChatService", "EnableBubbleChatFromChatService", "false"},
    {"DFIntRenderClampRoughnessMax", "RenderClampRoughnessMax", "0"},
    {"DFIntClusterCompressionLevel", "ClusterCompressionLevel", "0"},
    {"DFIntClientLightingTechnologyChangedTelemetryHundredthsPercent", "ClientLightingTechnologyChangedTelemetryHundredthsPercent", "0"},
    {"DFIntMemoryUtilityCurveTotalMemoryReserve", "MemoryUtilityCurveTotalMemoryReserve", "1800000000"},
    {"DFIntInitialAudioAssetCacheSize", "InitialAudioAssetCacheSize", "4000000"},
    {"DFIntPerformanceControlSoundCacheFixedHeadroomMB", "PerformanceControlSoundCacheFixedHeadroomMB", "1"},
    {"DFIntFontSubsystemEvictionThresholdMs", "FontSubsystemEvictionThresholdMs", "10000"},
    {"DFIntWrapContentProviderHotCacheSize", "WrapContentProviderHotCacheSize", "262144"},
    {"FIntWrapContentProviderMaxBundleCount", "WrapContentProviderMaxBundleCount", "2"},
    {"FIntVulkanAllocatorMaxPooledAllocationKB", "VulkanAllocatorMaxPooledAllocationKB", "32"},
    {"FIntLuauGcGoal", "LuauGcGoal", "105"},
    {"FIntLuauGcGoalStartup", "LuauGcGoalStartup", "140"},
    {"FIntLuauGcStartupWorkingSetMb", "LuauGcStartupWorkingSetMb", "32"},
    {"DFIntLuauGcStepMul", "LuauGcStepMul", "350"},
    {"DFIntLuauGcStepSizeKb", "LuauGcStepSizeKb", "16"},
    {"FIntMeshContentProviderForceCacheSize", "MeshContentProviderForceCacheSize", "4194304"},
    {"FIntDefaultMeshCacheSizeMB", "DefaultMeshCacheSizeMB", "2"},
    {"FIntSmoothClusterTaskQueueMaxParallelTasks", "SmoothClusterTaskQueueMaxParallelTasks", "1"},
    {"DFIntNetworkStreamingGCMaxMicroSecondLimit", "NetworkStreamingGCMaxMicroSecondLimit", "8000"},
    {"DFIntNetworkStreamingGCUrgentMaxMicroSecondLimit", "NetworkStreamingGCUrgentMaxMicroSecondLimit", "12000"},
    {"DFIntStreamJobNOUVolumeCap", "StreamJobNOUVolumeCap", "1500"},
    {"DFIntStreamJobNOUVolumeLengthCap", "StreamJobNOUVolumeLengthCap", "64"},
    {"DFIntMaxClientSimulationRadius", "MaxClientSimulationRadius", "200"},
    {"DFIntMaxProcessPacketsStepsPerCyclic", "MaxProcessPacketsStepsPerCyclic", "20"},
    {"DFIntMaxProcessPacketsStepsAccumulated", "MaxProcessPacketsStepsAccumulated", "60"},
    {"DFIntMaxProcessPacketsJobScaling", "MaxProcessPacketsJobScaling", "20"},
    {"DFIntClientPacketMaxDelayMs", "ClientPacketMaxDelayMs", "30"},
    {"DFIntRakNetResendRttMultiple", "RakNetResendRttMultiple", "2"},
    {"DFIntMaxFramesToSend", "MaxFramesToSend", "4"},
    {"DFIntWaitOnRecvFromLoopEndedMS", "WaitOnRecvFromLoopEndedMS", "1500"},
    {"DFIntWaitOnUpdateNetworkLoopEndedMS", "WaitOnUpdateNetworkLoopEndedMS", "1500"},
    {"DFIntWorldStepMax", "WorldStepMax", "4"},
    {"DFIntInterpolationNumParallelTasks", "InterpolationNumParallelTasks", "2"},
    {"FFlagAdServiceEnabled", "AdServiceEnabled", "false"},
    {"FFlagEnableExperienceNotificationOptInPrompt", "EnableExperienceNotificationOptInPrompt", "false"},
    {"FFlagEnableChromeAudioFocusManagement", "EnableChromeAudioFocusManagement", "false"},
    {"DFIntTrackCountryRegionAPIHundredthsPercent", "TrackCountryRegionAPIHundredthsPercent", "0"},
    {"DFIntHttpInfluxHundredthsPercentage", "HttpInfluxHundredthsPercentage", "0"},
    {"FFlagAnimationClipMemCacheEnabled", "AnimationClipMemCacheEnabled", "false"},
    {"FFlagRenderDebugCheckThreading2", "RenderDebugCheckThreading2", "false"},
    {"FFlagDebugCheckRenderThreading", "DebugCheckRenderThreading", "false"},
    {"FFlagEnableInGameMenuDurationLogger", "EnableInGameMenuDurationLogger", "false"},
    {"FFlagEnablePreferredTextSizeGuiService", "EnablePreferredTextSizeGuiService", "false"},
    {"FFlagEnableMaterialGenerator", "EnableMaterialGenerator", "false"},
    {"FFlagEnablePerfAudioCollection", "EnablePerfAudioCollection", "false"},
    {"FFlagRenderNoLowFrmBloom", "RenderNoLowFrmBloom", "true"},
    {"FFlagRenderAllocateShadowMapResourcesOnDemand2", "RenderAllocateShadowMapResourcesOnDemand2", "true"},
    {"FIntRenderShadowMapDepthCacheMemLimit", "RenderShadowMapDepthCacheMemLimit", "524288"},
    {"FIntRenderShadowMapDepthCacheMinNodes", "RenderShadowMapDepthCacheMinNodes", "1"},
    {"FIntGraphicsVulkanARMVaryingBufferMb", "GraphicsVulkanARMVaryingBufferMb", "32"},
    {"FFlagRenderReleaseDeviceCacheOnGarbageCollect", "RenderReleaseDeviceCacheOnGarbageCollect", "true"},
    {"FFlagGpuGeometryManagerSizeBucketing", "GpuGeometryManagerSizeBucketing", "true"},
    {"FFlagVulkanCompressedTextureAliasing", "VulkanCompressedTextureAliasing", "true"},
    {"DFIntUITextureHighMaxTotalTextureMemoryMB", "UITextureHighMaxTotalTextureMemoryMB", "12"},
    {"DFIntUITextureMediumMaxTotalTextureMemoryMB", "UITextureMediumMaxTotalTextureMemoryMB", "8"},
    {"DFIntUITextureLowMaxTotalTextureMemoryMB", "UITextureLowMaxTotalTextureMemoryMB", "4"},
    {"DFIntUITextureHighMaxSingleTextureMemoryMB", "UITextureHighMaxSingleTextureMemoryMB", "2"},
    {"DFIntUITextureHighMaxRenderTextureSize", "UITextureHighMaxRenderTextureSize", "512"},
    {"DFIntUITextureLowMaxRenderTextureSize", "UITextureLowMaxRenderTextureSize", "256"},
    {"DFIntUITextureGCFrameCount", "UITextureGCFrameCount", "10"},
    {"DFIntUIGradientCacheResolution", "UIGradientCacheResolution", "64"},
    {"FFlagCanvasGroupSkipCacheForDefaults", "CanvasGroupSkipCacheForDefaults", "true"},
    {"FFlagCanvasGroupSkipCacheOrphansTexture2", "CanvasGroupSkipCacheOrphansTexture2", "true"},
    {"DFFlagCanvasGroupIndividualDrawWhenOOM", "CanvasGroupIndividualDrawWhenOOM", "true"},
    {"FIntLuauGcGoalCore", "LuauGcGoalCore", "105"},
    {"FIntLuauGcGoalNormal", "LuauGcGoalNormal", "105"},
    {"DFIntRenderTextureTargetPercentUsageOfRam", "RenderTextureTargetPercentUsageOfRam", "10"},
    {"DFIntRenderTextureMipBias", "RenderTextureMipBias", "4"},
    {"DFIntRenderMeshLodMinBudgetMB", "RenderMeshLodMinBudgetMB", "4"},
    {"DFIntRenderPostFxBasePixelCount", "RenderPostFxBasePixelCount", "65536"},
    {"DFFlagDebugContentProviderSkipPreloadFromTextureManager", "DebugContentProviderSkipPreloadFromTextureManager", "true"},
    {"FFlagRenderParticlesCapNonVisibleEmission", "RenderParticlesCapNonVisibleEmission", "true"},
    {"FFlagRenderParticlesNonVisibleSimBudget", "RenderParticlesNonVisibleSimBudget", "true"},
    {"DFIntRenderParticlesNonVisibleSimBudgetMicros", "RenderParticlesNonVisibleSimBudgetMicros", "50"},
    {"FIntFMODSoundChannels", "FMODSoundChannels", "32"},
    {"DFIntMinAudibleSoundChannels", "MinAudibleSoundChannels", "1"},
    {"DFIntMaxAudibleSoundChannels", "MaxAudibleSoundChannels", "4"},
    {"FIntSoundCacheMinBudgetMB", "SoundCacheMinBudgetMB", "1"},
    {"FIntSoundLowMemoryCacheFloorMB", "SoundLowMemoryCacheFloorMB", "1"},
    {"FIntAudioMetadataCacheSizeKB", "AudioMetadataCacheSizeKB", "32"},
    {"DFIntMinSoundStreamSizeBytes", "MinSoundStreamSizeBytes", "65536"},
    {"FIntAnimationClipCacheBytes", "AnimationClipCacheBytes", "4194304"},
    {"FIntAnimationClipPlaybackFrozenCacheBytes", "AnimationClipPlaybackFrozenCacheBytes", "1048576"},
    {"FIntAnimationClipFullCacheEntries", "AnimationClipFullCacheEntries", "16"},
    {"DFIntAnimationLodCleanupIntervalSeconds", "AnimationLodCleanupIntervalSeconds", "5"},
    {"DFIntTerrainGpuMeshMemoryTargetMib", "TerrainGpuMeshMemoryTargetMib", "4"},
    {"DFIntTerrain_UnpackOnDemand_MinCachedChunks", "Terrain_UnpackOnDemand_MinCachedChunks", "8"},
    {"FIntSmoothTerrainPhysicsCacheSize", "SmoothTerrainPhysicsCacheSize", "1048576"},
    {"DFFlagStreamingUnsubscribedTerrainGCEveryStep", "StreamingUnsubscribedTerrainGCEveryStep", "true"},
    {"FFlagStreamingIntermediateTerrainLODGC", "StreamingIntermediateTerrainLODGC", "true"},
    {"DFIntVoxelGridChunkCacheSoftCap", "VoxelGridChunkCacheSoftCap", "64"},
    {"DFIntVoxelGridChunkCacherHardCap", "VoxelGridChunkCacherHardCap", "128"},
    {"DFIntComposeDecalCacheMaxSize", "ComposeDecalCacheMaxSize", "16"},
    {"DFIntMemCacheMaxCapacityMB", "MemCacheMaxCapacityMB", "2"},
    {"FFlagHttpCacheForcedAssetEviction", "HttpCacheForcedAssetEviction", "true"},
    {"FIntPhysicsSolverCollisionPoolBucketSize", "PhysicsSolverCollisionPoolBucketSize", "512"},
    -- opt131: Live-verified GPU compositor fix, compressed stream cap, PartsModels GC, physics duty & RakNet safety guards
    -- Note: FString* flags are kept strictly in ClientAppSettings.json (HEADLESS_CLIENT_FFLAGS) — NEVER passed to Delta setfflag (opt107 SIGSEGV ban)
    {"FFlagFixTextureCompositorFramebufferManagement2", "FixTextureCompositorFramebufferManagement2", "true"},
    {"DFIntMaxCompressedStreamsMemory", "MaxCompressedStreamsMemory", "33554432"},
    {"DFIntNetworkStreamingGCMaxMicroSecondLimitPartsModels", "NetworkStreamingGCMaxMicroSecondLimitPartsModels", "12000"},
    {"DFIntNetworkStreamingGCUrgentMaxMicroSecondLimitPartsModels", "NetworkStreamingGCUrgentMaxMicroSecondLimitPartsModels", "20000"},
    {"DFIntPhysicsStepLimitMaxFPS", "PhysicsStepLimitMaxFPS", "30"},
    {"DFIntPhysicsStepLimitDutyPercent", "PhysicsStepLimitDutyPercent", "60"},
    {"DFIntVoxelJobManagerRenderThreadJobTimeMicroSeconds", "VoxelJobManagerRenderThreadJobTimeMicroSeconds", "500"},
    {"DFFlagRakNetCapSplitPacketAllocation", "RakNetCapSplitPacketAllocation", "true"},
    {"DFFlagRakNetLimitReceiveQueue", "RakNetLimitReceiveQueue", "true"},
    {"DFFlagRakNetEnsureAckSendLoopIsFinite", "RakNetEnsureAckSendLoopIsFinite", "true"},
    {"DFFlagRakNetDetectRecvThreadOverload", "RakNetDetectRecvThreadOverload", "true"},
    -- opt135b: Live-verified Gui glyph atlas, low-FPS font eviction fix, HTTP cache/mmap cap, TaskScheduler temp arena, Anim LOD & FMOD decode trim (multi-game safe)
    {"FIntCoreGlyphAtlasSize", "CoreGlyphAtlasSize", "512"},
    {"DFIntFontSubsystemEvictionMaxFrameDeltaMs", "FontSubsystemEvictionMaxFrameDeltaMs", "1000"},
    {"DFIntHttpCacheCleanCheckAfterKB", "HttpCacheCleanCheckAfterKB", "16384"},
    {"DFIntHttpCacheEntryUseMmapSizeThresholdBytes", "HttpCacheEntryUseMmapSizeThresholdBytes", "262144"},
    {"FIntTaskSchedulerMaxTempArenaSizeBytes", "TaskSchedulerMaxTempArenaSizeBytes", "131072"},
    {"DFIntUITextureHighMaxFrameJobCount", "UITextureHighMaxFrameJobCount", "2"},
    {"DFIntUITextureLowMaxFrameJobCount", "UITextureLowMaxFrameJobCount", "1"},
    {"DFIntUITextureMediumMaxSingleTextureMemoryMB", "UITextureMediumMaxSingleTextureMemoryMB", "2"},
    {"DFIntDynamicTextureManagerPrepareBudgetMicroSeconds", "DynamicTextureManagerPrepareBudgetMicroSeconds", "250"},
    {"DFIntSseClientMaxFrameBufferKB", "SseClientMaxFrameBufferKB", "64"},
    {"DFFlagPerformanceControlLowPowerTextureQualityEnabled", "PerformanceControlLowPowerTextureQualityEnabled", "true"},
    {"DFIntPerformanceControlLowPowerTextureQualityPercent", "PerformanceControlLowPowerTextureQualityPercent", "25"},
    {"DFIntAnimationLodThrottleMaxFramesToSkip", "AnimationLodThrottleMaxFramesToSkip", "60"},
    {"DFIntAnimationParallelTimeBudgetUs", "AnimationParallelTimeBudgetUs", "250"},
    {"DFIntMaxLoadableAudioChannelCount", "MaxLoadableAudioChannelCount", "2"},
    {"FIntDefaultAudioDecodeBufferSizeMs", "DefaultAudioDecodeBufferSizeMs", "100"},
    {"DFFlagDebugMuteVoiceOutputThroughFmod", "DebugMuteVoiceOutputThroughFmod", "true"},
}
local function applyFastFlags()
    if not setfflag then return end
    -- Note: Delta Android setfflag requires unprefixed FFlag names + lowercase booleans ("true"/"false");
    -- we apply BOTH unprefixed and prefixed names so all mobile executors apply them cleanly.
    for _, item in ipairs(FAST_FLAGS) do
        pcall(setfflag, item[2], item[3])
        pcall(setfflag, item[1], item[3])
    end
end
local function reapplyDynamicFastFlags()
    if not setfflag then return end
    -- Only re-lock D* (DFInt/DFFlag) dynamic flags that Roblox's remote config sync periodically resets back to defaults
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
    local rawCap = (g and g.__ONECLICK_ORIG_SETFPSCAP) or setfpscap
    if g and type(rawCap) == "function" then
        g.__ONECLICK_ORIG_SETFPSCAP = rawCap
        g.__ONECLICK_FPS_CAP = capNow
        -- Install the clamp wrapper once; re-install only if another script replaced setfpscap.
        if not g.__ONECLICK_FPS_WRAPPED or g.setfpscap ~= g.__ONECLICK_FPS_WRAPPER then
            local wrapper = function(n)
                local cap = tonumber(g.__ONECLICK_FPS_CAP) or 0
                local v = tonumber(n) or cap
                -- setfpscap(0) means "unlimited" on executors: clamp it (and anything above the cap) back to the cap
                if g.__ONECLICK_HEADLESS_ACTIVE and cap > 0 and (v <= 0 or v > cap) then
                    v = cap
                end
                return rawCap(v)
            end
            local fnWrap = wrapper
            if newcclosure then
                local okW, cw = pcall(newcclosure, wrapper)
                if okW and type(cw) == "function" then
                    fnWrap = cw
                end
            end
            g.__ONECLICK_FPS_WRAPPER = fnWrap
            g.__ONECLICK_FPS_WRAPPED = true
            pcall(function() g.setfpscap = fnWrap end)
        end
    end
    if type(rawCap) == "function" then
        pcall(rawCap, capNow)
    end
end

local function applyEngineCaps()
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
    pcall(function()
        local rs = game:GetService("RunService")
        if DISABLE_3D_RENDER then
            pcall(function() rs:Set3dRenderingEnabled(false) end)
        else
            pcall(function() rs:Set3dRenderingEnabled(true) end)
        end
    end)
    pcall(function()
        local ws = game:GetService("Workspace")
        local lt = game:GetService("Lighting")
        if sethiddenproperty then
            -- Frees ~38MB C++ CoreMemory (render/shadowmap + render/lightgrid) & throttles remote interpolation/animation/physics
            pcall(sethiddenproperty, lt, "Technology", Enum.Technology.Compatibility)
            pcall(sethiddenproperty, lt, "PrioritizeLightingQuality", false)
            pcall(sethiddenproperty, ws, "PhysicsSteppingMethod", Enum.PhysicsSteppingMethod.Adaptive)
            pcall(sethiddenproperty, ws, "InterpolationThrottling", Enum.InterpolationThrottlingMode.Enabled)
            pcall(sethiddenproperty, ws, "MeshPartHeadsAndAccessories", Enum.MeshPartHeadsAndAccessories.Disabled)
            pcall(sethiddenproperty, ws, "ClientAnimatorThrottling", Enum.ClientAnimatorThrottlingMode.Enabled)
            pcall(sethiddenproperty, ws, "Retargeting", Enum.AnimatorRetargetingMode.Disabled)
            pcall(sethiddenproperty, ws, "FluidForces", Enum.FluidForces.Default)
            pcall(sethiddenproperty, ws, "RenderingCacheOptimizations", Enum.RenderingCacheOptimizationMode.Enabled)
            pcall(sethiddenproperty, ws, "PlayerCharacterDestroyBehavior", Enum.PlayerCharacterDestroyBehavior.Enabled)
        end
        pcall(function() lt.PrioritizeLightingQuality = false end)
        pcall(function()
            lt.EnvironmentDiffuseScale = 0
            lt.EnvironmentSpecularScale = 0
            lt.ShadowSoftness = 0
        end)
        pcall(function() ws.GlobalWind = Vector3.zero end)
        pcall(function() ws.AirDensity = 0 end)
        if ws.StreamingEnabled then
            local tgtR, minR = 192, 96
            pcall(function() tgtR = math.min(tgtR, ws.StreamingTargetRadius) end)
            pcall(function() minR = math.min(minR, ws.StreamingMinRadius, tgtR) end)
            pcall(function() ws.StreamingMinRadius = minR end)
            pcall(function() ws.StreamingTargetRadius = tgtR end)
            if sethiddenproperty then
                pcall(sethiddenproperty, ws, "StreamingMinRadius", minR)
                pcall(sethiddenproperty, ws, "StreamingTargetRadius", tgtR)
            end
        end
    end)
    pcall(function()
        local stg = game:GetService("StarterGui")
        stg:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
        pcall(function() stg:SetCore("BadgesNotificationsActive", false) end)
        pcall(function() stg:SetCore("PointsNotificationsActive", false) end)
        pcall(function() stg:SetCore("ChatActive", false) end)
    end)
    pcall(function()
        local tcs = game:GetService("TextChatService")
        if tcs then
            local cwc = tcs:FindFirstChildOfClass("ChatWindowConfiguration")
            if cwc then cwc.Enabled = false end
            local cic = tcs:FindFirstChildOfClass("ChatInputBarConfiguration")
            if cic then cic.Enabled = false end
            local bcc = tcs:FindFirstChildOfClass("BubbleChatConfiguration")
            if bcc then bcc.Enabled = false end
        end
    end)
    pcall(function()
        local gs = game:GetService("GuiService")
        if gs then
            gs.AutoSelectGuiEnabled = false
            pcall(function() gs.GuiNavigationEnabled = false end)
            gs.TouchControlsEnabled = not DISABLE_3D_RENDER
        end
    end)
    pcall(function()
        local chatSvc = game:GetService("Chat")
        if chatSvc then
            chatSvc.BubbleChatEnabled = false
        end
    end)
    pcall(function()
        local ss = game:GetService("SoundService")
        if ss then
            pcall(function() ss.AmbientReverb = Enum.ReverbType.NoReverb end)
            pcall(function() ss.DopplerScale = 0 end)
            pcall(function() ss.RolloffScale = 0 end)
        end
    end)
end

-- Tier 1: Apply FFlags, HiddenProperties, CoreGui Off & Engine Caps immediately at 0s
applyFastFlags()
applyEngineCaps()

local PS99_RUNTIME_MUTE_GUIS = {
    ["GUIFX Holder"] = true,
    ["WelcomeBackFlyLayer"] = true,
    ["EggOpenAnimation"] = true,
    ["ArrowHolder"] = true,
    ["RandomDrops"] = true,
    ["GoalsSide"] = true,
    ["MainLeft"] = true,
    ["ProgressBars"] = true,
    ["Notifications"] = true,
    ["Tutorial"] = true,
    ["DummyGui"] = true,
    ["IslandChanged"] = true,
    ["RankUp"] = true,
    ["MasteryPerk"] = true,
    ["Rebirth"] = true,
    ["_PETMODELS"] = true,
    ["ExclusiveShop"] = true,
    ["Inventory"] = true,
    ["_MACHINES"] = true,
    ["Guilds"] = true,
    ["Rank"] = true,
    ["Leagues"] = true,
    ["_INSTANCES"] = true,
    ["_MISC"] = true,
    ["EventPass"] = true,
    ["InventorySelect"] = true,
    ["PaidPowerup"] = true,
    ["TradeWindow"] = true,
    ["ExclusiveRaffle"] = true,
    ["FeastPass"] = true,
    ["WagerWindow"] = true,
    ["Enchants"] = true,
    ["Mastery"] = true,
    ["Ultimates"] = true,
    ["TeleportMap"] = true,
    ["BoothHistory"] = true,
    ["SecurityPin"] = true,
    ["Message"] = true,
    ["BoothPrompt"] = true,
    ["FarmInventory"] = true,
    ["Box"] = true,
    ["FreePet"] = true,
    ["PlayerProfile"] = true,
    ["LoginStreak"] = true,
    ["InviteFriends"] = true,
    ["TradeHistory"] = true,
    ["Settings"] = true,
    ["LuckyBlockDeal"] = true,
    ["FantasypackDeal"] = true,
    ["StarterpackDeal"] = true,
    ["Changelog"] = true,
    ["RaidSummary"] = true,
    ["GrinchRaidSummary"] = true,
    ["Keybinds"] = true,
    ["FarmingGoalsSide"] = true,
    ["Goal"] = true,
    ["FarmMessage"] = true,
    ["WelcomeBack"] = true,
    ["WelcomeBackIntro"] = true,
    ["HatchSettings"] = true,
    ["RebirthDetails"] = true,
    ["MainMobile"] = true,
    ["WelcomeBackReveal"] = true,
}

task.spawn(function()
    local Stats = game:GetService("Stats")
    local memBeforeMb = 0
    pcall(function() memBeforeMb = math.floor(Stats:GetTotalMemoryUsageMb()) end)

    if not game:IsLoaded() then
        game.Loaded:Wait()
    end
    applyEngineCaps()

    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Lighting = game:GetService("Lighting")
    local Workspace = game:GetService("Workspace")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local SoundService = game:GetService("SoundService")
    local TweenService = game:GetService("TweenService")
    local Debris = game:GetService("Debris")

    local lp = Players.LocalPlayer
    while not lp do
        Players.PlayerAdded:Wait()
        lp = Players.LocalPlayer
    end
    local tChar = os.time()
    while not lp.Character and (os.time() - tChar) < 5 do
        task.wait(0.25)
    end
    task.wait(2.5)
    pcall(function()
        local curM = math.floor(Stats:GetTotalMemoryUsageMb())
        if curM > memBeforeMb then memBeforeMb = curM end
    end)

    -- Tier 4A: Install Zero-Cost TweenService & Debris hooks once (never touches LocalPlayer.Character / HRP tweens!)
    local CoreGuiSvc = game:GetService("CoreGui")
    local hiddenUiRoot = nil
    if gethui then
        local okH, hui = pcall(gethui)
        if okH and typeof(hui) == "Instance" then hiddenUiRoot = hui end
    end
    local function isTweenCollapsible(obj, props)
        -- Multi-game safe: collapse non-gameplay FX/UI tweens while strictly preserving Character/HRP,
        -- ValueBase/Camera/Humanoid, VehicleSeat/Seat/BodyMover/Constraint, CoreGui/gethui, AND any
        -- BasePart/Model CFrame/Position/WorldPivot movement tween (Blox Fruits/Fisch boat & fly scripts!).
        if obj:IsA("ValueBase") or obj:IsA("Camera") or obj:IsA("Humanoid") then return false end
        if obj:IsA("Seat") or obj:IsA("VehicleSeat") or obj:IsA("BodyMover") or obj:IsA("Constraint") then return false end
        if obj.Name == "HumanoidRootPart" then return false end
        local ch = Players.LocalPlayer and Players.LocalPlayer.Character
        if ch and (obj == ch or obj:IsDescendantOf(ch)) then return false end
        if obj:IsDescendantOf(CoreGuiSvc) then return false end
        if hiddenUiRoot and obj:IsDescendantOf(hiddenUiRoot) then return false end
        if type(props) == "table" and (props.CFrame ~= nil or props.Position ~= nil or props.WorldPivot ~= nil) then
            if obj:IsA("BasePart") or obj:IsA("Model") then
                local debF = Workspace:FindFirstChild("__DEBRIS")
                local thF = Workspace:FindFirstChild("__THINGS")
                if not ((debF and obj:IsDescendantOf(debF)) or (thF and obj:IsDescendantOf(thF))) then
                    return false
                end
            end
        end
        return true
    end
    if getgenv then
        getgenv().__ONECLICK_TWEEN_COLLAPSIBLE = isTweenCollapsible
    end
    if hookfunction and newcclosure and getgenv and not getgenv().__ONECLICK_TWEEN_HOOKED then
        getgenv().__ONECLICK_TWEEN_HOOKED = true
        pcall(function()
            local COLLAPSED_TWEEN_INFO = TweenInfo.new(0.001, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0)
            local origCreate
            origCreate = hookfunction(TweenService.Create, newcclosure(function(self, obj, info, props, ...)
                if getgenv and getgenv().__ONECLICK_HEADLESS_ACTIVE and typeof(info) == "TweenInfo" and typeof(obj) == "Instance" then
                    local chk = getgenv().__ONECLICK_TWEEN_COLLAPSIBLE or isTweenCollapsible
                    local okC, collapse = pcall(chk, obj, props)
                    if okC and collapse and (info.Time > 0.01 or info.RepeatCount ~= 0) then
                        info = COLLAPSED_TWEEN_INFO
                    end
                end
                return origCreate(self, obj, info, props, ...)
            end))
        end)
        pcall(function()
            local origAddItem
            local debrisFolderRef = nil
            origAddItem = hookfunction(Debris.AddItem, newcclosure(function(self, item, lifetime, ...)
                if getgenv and getgenv().__ONECLICK_HEADLESS_ACTIVE and typeof(item) == "Instance" then
                    local ch = Players.LocalPlayer and Players.LocalPlayer.Character
                    local isLocalChar = ch and (item == ch or item:IsDescendantOf(ch))
                    if not isLocalChar then
                        local iName = item.Name
                        if not iName:find("SafeFloor", 1, true) and iName ~= "Medium" and iName ~= "Small" and iName ~= "Large" and not iName:find("Arrow", 1, true) then
                            local isPureFx = item:IsA("ParticleEmitter") or item:IsA("Sound")
                                or item:IsA("Explosion") or item:IsA("BillboardGui") or item:IsA("SurfaceGui")
                                or item:IsA("Beam") or item:IsA("Trail") or item:IsA("Light")
                            local debF = debrisFolderRef
                            if not debF or not debF.Parent then
                                debF = Workspace:FindFirstChild("__DEBRIS")
                                debrisFolderRef = debF
                            end
                            local inDebris = debF and item:IsDescendantOf(debF)
                            if isPureFx or inDebris then
                                local lt = tonumber(lifetime) or 0
                                if lt > 0.05 then lifetime = 0.05 end
                            end
                        end
                    end
                end
                return origAddItem(self, item, lifetime, ...)
            end))
        end)
    end

    local VISUAL_PATTERNS = {
        "eggopeningfrontend", "egg opening", "guifx", "worldfx", "machine animations",
        "vfx", "turkeyfx", "particle", "sound", "music", "ambient", "footstep",
        "minimap", "balloon", "rainbow trail", "guifx.rainbow", "arrow3d", "arrowpointer", "camerashake", "screenshake", "screen shake",
        "firework", "confetti", "wings hud", "ultimates hud", "leveling xp bar",
        "bottom buttons", "hide important ui", "achievements", "weather",
        "popup", "toast", "banner", "lighting manager", "card flashing",
        "player statues", "mini leaderboards", "spawn leaderboards", "league leaderboards",
        "trials monday", "join event sidebar", "adminshows", "misc.water",
        "tilevisibility", "pumpkintycooncmds.shore", "clientboat",
        "cameramodule", "dynamicthumbstick", "touchjump", "blunder",
        "statue", "emotes", "emotewheel", "emote wheel", "splash", "ripple", "bobbing",
        "notificationinstance", "coinsounds", "breakprofiler",
    }
    -- Future-Proof PS99 & Event Core Whitelist: protects all current & upcoming PS99 event, farm, boss, hatch, craft, trade, and Kaitun dependencies
    local CORE_WHITELIST = {
        "breakablefrontend", "leaderboardcmds", "tabcontroller", "instancingcmds",
        "clientplot", "plotcmds", "playerpet", "custompet", "petcmds", "petnetworking",
        "eggcmds", "customeggscmds", "eventupgradecmds", "machinecmds", "machines.",
        "boostcmds", "fruitcmds", "potioncmds", "enchantcmds", "lootboxcmds", "sprinklercmds",
        "presentcmds", "settingscmds", "currencycmds", "daycarecmds", "inventorycmds",
        "rapcmds", "globalexistcmds", "autofarmcmds", "orbcmds", "variables",
        "signal", "fflags", "auto tapper", "auto farm", "auto hatch", "autobreak",
        "network", "save", "smartcache", "clientlootable", "breakables", "orbs",
        "lootbags", "zone", "rebirth", "mastery", "quest", "merchant", "vending",
        "ultimate", "upgrade", "pad", "teleport", "pickup", "collect", "clan",
        "rank", "mining", "digsite", "fishing", "trade notification", "tycoon",
        "event", "boss", "hunt", "sighting", "mail", "cannon", "arena",
        "island", "turkey", "pedestal", "pass", "craft", "fusion",
        "contest", "gift", "wild", "cocoa",
        "mysterystorecmds", "buffcmds", "flexibleflagcmds", "foreverpacks", "hoverboard",
    }

    local function matchesAny(str, list)
        local low = string.lower(tostring(str or ""))
        for _, pat in ipairs(list) do
            if low:find(pat, 1, true) then return true end
        end
        return false
    end

    -- Strip container/username prefixes so:
    -- 1) usernames containing "sound"/"toast"/... never flag client scripts as visual;
    -- 2) "ReplicatedStorage."/"ReplicatedFirst." never false-match "replicat" in HARD_PROTECT (which previously bypassed all RS visual loop/remote muting).
    local LP_PATH_PREFIXES = { "Players." .. lp.Name .. ".", "Workspace." .. lp.Name .. "." }
    local SVC_PATH_PREFIXES = { "ReplicatedStorage.", "ReplicatedFirst.", "StarterPlayer." }
    local function relPath(str)
        local sp = tostring(str or "")
        for _, pre in ipairs(LP_PATH_PREFIXES) do
            if sp:sub(1, #pre) == pre then
                return sp:sub(#pre + 1)
            end
        end
        for _, pre in ipairs(SVC_PATH_PREFIXES) do
            if sp:sub(1, #pre) == pre then
                return sp:sub(#pre + 1)
            end
        end
        return sp
    end

    -- Never touch connection/anti-cheat/anti-AFK/loader plumbing OR coroutine-gated/heap-drainer loops
    -- (disabling AddDebris Stepped pins 69k+ dead hosts in its LeftistHeap; disabling MysteryStoreCmds Swap/Pad
    -- RenderStepped traps coroutines in `while not done do task.wait() end` -> 40k+ zombie threads & +360MB/h leak)
    local HARD_PROTECT = {
        "handshake", "anticheat", "anti-cheat", "antiafk", "anti afk", "antiidle", "idled", "kick", "ping",
        "replicat", "loader", "remote", "network", "teleport", "heartbeatcheck",
        "library.functions.adddebris", "adddebris",
        "mysterystorecmds.swap", "mysterystorecmds.pad", "mysterystorecmds.boxdropfx",
    }

    local function isProtectedCore(str)
        local low = string.lower(relPath(str))
        for _, hp in ipairs(HARD_PROTECT) do
            if low:find(hp, 1, true) then return true end
        end
        if low:find("eggopening", 1, true) or low:find("egg opening", 1, true) then
            return false
        end
        if low:find("worldfx", 1, true) or low:find("guifx", 1, true) or low:find("ultimates hud", 1, true) then
            return false
        end
        if low:find("notificationcmds.notificationinstance", 1, true)
            or low:find("coinsounds", 1, true) or low:find("breakprofiler", 1, true) then
            return false
        end
        if low:find("turkeyfx", 1, true) or low:find("pumpkintycooncmds.shore", 1, true) or low:find("join event sidebar", 1, true) then
            return false
        end
        if low:find("dynamicthumbstick", 1, true) or low:find("touchjump", 1, true) or low:find("cameramodule", 1, true) or low:find("player statues", 1, true) then
            return false
        end
        if low:find("controlmodule", 1, true) then return true end
        return matchesAny(low, CORE_WHITELIST)
    end

    local function isPs99Game()
        local lib = ReplicatedStorage:FindFirstChild("Library")
        return lib ~= nil and (lib:FindFirstChild("Variables") ~= nil or (lib:FindFirstChild("Client") and lib.Client:FindFirstChild("Variables") ~= nil))
    end

    local PROTECTED_GUI_KEYWORDS = {
        "kaitun", "oneclick", "dashboard", "hub", "delta",
        "fluent", "rayfield", "orion", "windui", "linoria", "maclib",
        "eblans", "luarmor", "redz", "hoho", "banana", "speedhub",
    }

    local function isProtectedGui(sg)
        if not sg then return true end
        local n = sg.Name
        if n == "OneClickTabLabel" or n == "OneClickNo3dBackdrop" or n == "Main" or n == "Kaitun_Dashboard_UI" then
            return true
        end
        local low = string.lower(n)
        for _, kw in ipairs(PROTECTED_GUI_KEYWORDS) do
            if low:find(kw, 1, true) ~= nil then
                return true
            end
        end
        local okDyn, isDyn = pcall(function()
            if n == "_FullscreenTestGui" or n == "_DeviceTestGui" then
                return false
            end
            local isPs99 = isPs99Game()
            if isPs99 and PS99_RUNTIME_MUTE_GUIS[n] then
                return false
            end
            local stg = game:GetService("StarterGui")
            if stg and stg:FindFirstChild(n) ~= nil then
                if n ~= "ScreenGui" or sg:FindFirstChildWhichIsA("LocalScript", true) ~= nil then
                    return false
                end
            end
            local rsA = ReplicatedStorage:FindFirstChild("Assets")
            local rsUi = rsA and rsA:FindFirstChild("UI")
            if rsUi and rsUi:FindFirstChild(n) ~= nil then
                return false
            end
            if not isPs99 then
                return true
            end
            return sg:FindFirstChildWhichIsA("LocalScript", true) == nil
        end)
        return okDyn and isDyn == true
    end

    -- wsrb.org Ultra-Boost #1: Selectively disable pure visual/frontend LocalScripts in PlayerScripts
    -- Strong-key table + deterministic Parent prune (Roblox Instance userdata wrappers can be GC'd prematurely in weak tables)
    local scriptVerdictCache = {}
    local function pruneDeadInstanceKeys(tbl)
        for inst in pairs(tbl) do
            if not inst or not inst.Parent then
                tbl[inst] = nil
            end
        end
    end
    local function disableVisualLocalScripts()
        pruneDeadInstanceKeys(scriptVerdictCache)
        local disabledScripts = (getgenv and getgenv().__ONECLICK_DISABLED_SCRIPTS) or {}
        if getgenv then getgenv().__ONECLICK_DISABLED_SCRIPTS = disabledScripts end
        -- First selectively restore any previously disabled script that is now whitelisted
        local kept = {}
        local seen = {}
        for _, s in ipairs(disabledScripts) do
            pcall(function()
                if s and s.Parent then
                    local full = relPath(s:GetFullName())
                    if isProtectedCore(full) or not matchesAny(full, VISUAL_PATTERNS) then
                        scriptVerdictCache[s] = "keep"
                        s.Disabled = false
                    else
                        scriptVerdictCache[s] = "disable"
                        seen[s] = true
                        table.insert(kept, s)
                    end
                end
            end)
        end
        if getgenv then getgenv().__ONECLICK_DISABLED_SCRIPTS = kept end
        disabledScripts = kept
        if not isPs99Game() then return end
        pcall(function()
            local ps = lp:FindFirstChildOfClass("PlayerScripts")
            if not ps then return end
            for _, inst in ipairs(ps:GetDescendants()) do
                if inst:IsA("LocalScript") and not inst.Disabled then
                    local verdict = scriptVerdictCache[inst]
                    if verdict == nil then
                        local full = relPath(inst:GetFullName())
                        verdict = (not isProtectedCore(full) and matchesAny(full, VISUAL_PATTERNS)) and "disable" or "keep"
                        scriptVerdictCache[inst] = verdict
                    end
                    if verdict == "disable" then
                        pcall(function()
                            inst.Disabled = true
                            if not seen[inst] then
                                seen[inst] = true
                                table.insert(disabledScripts, inst)
                            end
                        end)
                    end
                end
            end
        end)
    end

    -- Tier 4B + wsrb.org Ultra-Boost #2: Prune RenderStepped/PreRender/PreAnimation + visual Heartbeat/Stepped/PreSimulation/PostSimulation game loops
    -- When 3D rendering is OFF, RenderStepped/PreRender/PreAnimation use a focused RENDER_STEP_KEEP whitelist instead of broad
    -- gameplay CORE_WHITELIST so pure UI/VFX render callbacks (Ranks/Upgrades/Hotbar/LootUI/Ultimates/Portals/Wings/Scaling)
    -- aren't shielded by gameplay keywords while Heartbeat/LocalScript logic stays 100% protected.
    local RENDER_STEP_KEEP = {
        "controlmodule", "playerpet", "custompet", "breakablefrontend",
        "hoverboard", "autofarm", "auto farm", "auto tapper", "auto hatch", "autobreak",
        "orbcmds", "lootbag", "tradingcmds", "trade", "combat", "weapon", "tool", "aim",
        "movement", "character", "controller", "mysterystorecmds",
    }
    local RENDER_ONLY_PATTERNS = {
        "frontend", "gui", "ui.", ".ui", "hud", "hotbar", "scaling",
        "cameramodule", "camerashake", "tween", "vfx", "guifx", "worldfx", "tilefx",
        "animate", "animation", "wings", "flying", "xpball", "portal", "customcard",
        "forever pack", "foreverpacks", "ultimates.", "devicetier", "performance",
        "consolecmds", "balloon", "gifting", "lootui", "ranks",
        "dynamicthumbstick", "touchthumbstick",
    }
    local RENDER_3D_ON_PATTERNS = { "cameramodule", "camerashake", "vfx", "guifx", "worldfx" }
    local function isProtectedRenderLoop(str)
        local low = string.lower(relPath(str))
        if low:find("scripts.guis.teleport map", 1, true)
            or low:find("scripts.guis.trade notification", 1, true) then
            return false
        end
        for _, hp in ipairs(HARD_PROTECT) do
            if low:find(hp, 1, true) then return true end
        end
        if low:find("eggopening", 1, true) or low:find("egg opening", 1, true) then
            return false
        end
        if low:find("dynamicthumbstick", 1, true) or low:find("touchthumbstick", 1, true) then
            return false
        end
        if low:find("worldfx", 1, true) or low:find("guifx", 1, true) or low:find("ultimates hud", 1, true) then
            return false
        end
        if low:find("notificationcmds.notificationinstance", 1, true)
            or low:find("coinsounds", 1, true) or low:find("breakprofiler", 1, true) then
            return false
        end
        return matchesAny(low, RENDER_STEP_KEEP)
    end
    local visualLoopsDisabled = 0
    local function pruneVisualRenderLoops()
        if not getconnections then return end
        local isPs99 = isPs99Game()

        local function scanSignal(sig, requireVisualName)
            if not sig then return end
            local okC, conns = pcall(getconnections, sig)
            if not okC or not conns then return end
            for _, c in ipairs(conns) do
                pcall(function()
                    if not c then return end
                    local fn = c.Function
                    if not fn then return end
                    if iscclosure and iscclosure(fn) then return end
                    local okS, src = pcall(function() return debug and debug.info and debug.info(fn, "s") end)
                    if not okS or type(src) ~= "string" or src == "" or src == "[C]" then return end
                    local isGameClient = (
                        src:find("^ReplicatedStorage%.")
                        or src:find("^ReplicatedFirst%.")
                        or src:find("^Players%.")
                        or src:find("^StarterPlayer%.")
                        or src:find("^Workspace%.")
                    )
                    if not isGameClient then return end
                    local rel = relPath(src)
                    local isRenderSig = (requireVisualName == "render")
                    local keepLoop
                    if isRenderSig and DISABLE_3D_RENDER then
                        keepLoop = isProtectedRenderLoop(rel)
                    else
                        keepLoop = isProtectedCore(rel)
                    end
                    if keepLoop then
                        if not c.Enabled then pcall(function() c:Enable() end) end
                        return
                    end
                    if not c.Enabled then return end
                    if isRenderSig then
                        if not isPs99 then
                            if not DISABLE_3D_RENDER or not matchesAny(rel, RENDER_3D_ON_PATTERNS) then return end
                        else
                            local rPats = RENDER_3D_ON_PATTERNS
                            if DISABLE_3D_RENDER then rPats = RENDER_ONLY_PATTERNS end
                            if not (matchesAny(rel, VISUAL_PATTERNS) or matchesAny(rel, rPats)) then return end
                        end
                    elseif requireVisualName then
                        if not isPs99 or not matchesAny(rel, VISUAL_PATTERNS) then
                            return
                        end
                    end
                    c:Disable()
                    visualLoopsDisabled += 1
                end)
            end
        end

        scanSignal(RunService.RenderStepped, "render")
        pcall(function() if RunService.PreRender then scanSignal(RunService.PreRender, "render") end end)
        pcall(function() if RunService.PreAnimation then scanSignal(RunService.PreAnimation, "render") end end)
        scanSignal(RunService.Heartbeat, true)
        scanSignal(RunService.Stepped, true)
        pcall(function() if RunService.PreSimulation then scanSignal(RunService.PreSimulation, true) end end)
        pcall(function() if RunService.PostSimulation then scanSignal(RunService.PostSimulation, true) end end)
    end

    -- wsrb.org Ultra-Boost #3: Mute pure visual/FX RemoteEvent.OnClientEvent game listeners (preserves Damage/Breakable/Orb/Lootbag remotes!)
    local REMOTE_FX_PATTERNS = {
        "vfx", "fx", "effect", "sound", "audio", "music", "particle", "notification",
        "popup", "camerashake", "screenshake", "firework", "confetti", "toast", "banner", "explosion",
    }
    -- Remotes whose names also hit FX words but carry gameplay state (damage/loot/pets/trade/zones) are never muted
    local REMOTE_KEEP_PATTERNS = {
        "breakable", "orb", "lootbag", "egg", "pet", "trade", "mail", "currency", "item", "inventory", "teleport",
        "zone", "instance", "damage", "reward", "hatch", "quest", "rank", "booth", "claim",
    }
    -- Verified pure-VFX PS99 remotes (active ONLY when PS99 Library.Variables is present; disables native game listeners only)
    local PS99_EXACT_FX_REMOTES = {
        ["TNT_Animate"] = true,
        ["Pets_ReplicateChanges"] = true,
        ["Breakables_UpdatePets"] = true,
        ["Breakables_Bonus"] = true,
        ["Breakables_DestroyEffect"] = true,
        ["Enchant_Equip_Animation"] = true,
        ["Random Events: Coin Jar Data"] = true,
        ["Fruits: Activated"] = true,
        ["Potions: Activated"] = true,
        ["Potions: Particles"] = true,
        ["XPPotions: Particles"] = true,
        ["New Machine VFX"] = true,
        ["Magic Orbs: Fire"] = true,
        ["Lootbags_Effect"] = true,
        ["Gold Machine: Activate"] = true,
        ["Rainbow Machine: Activate"] = true,
        ["Eggs_PlayOpenAnimation"] = true,
    }
    local function SHARED_FX_NOOP() end
    local fxRemoteCache, fxNetWatched, fxNetDirty = nil, nil, true
    local fxNetWatchConn = nil
    local function muteVisualRemoteListeners(_networkOnly)
        if not getconnections then return end
        pcall(function()
            local isPs99 = isPs99Game()
            if not isPs99 then return end
            local netFolder = ReplicatedStorage:FindFirstChild("Network")
            if netFolder and fxNetWatched ~= netFolder then
                fxNetWatched = netFolder
                fxNetDirty = true
                if fxNetWatchConn then
                    pcall(function() fxNetWatchConn:Disconnect() end)
                    fxNetWatchConn = nil
                end
                fxNetWatchConn = netFolder.ChildAdded:Connect(function(ch)
                    if not isCurrentRun() then return end
                    if ch and (ch:IsA("Folder") or ((ch:IsA("RemoteEvent") or ch:IsA("UnreliableRemoteEvent")) and (matchesAny(ch.Name, REMOTE_FX_PATTERNS) or (isPs99 and PS99_EXACT_FX_REMOTES[ch.Name])))) then
                        fxNetDirty = true
                    end
                end)
                if getgenv then
                    if getgenv().__ONECLICK_HEADLESS_FX_NET_CONN then
                        pcall(function() getgenv().__ONECLICK_HEADLESS_FX_NET_CONN:Disconnect() end)
                    end
                    getgenv().__ONECLICK_HEADLESS_FX_NET_CONN = fxNetWatchConn
                end
            elseif not netFolder and fxNetWatched ~= false then
                fxNetWatched = false
                fxNetDirty = true
            end
            if fxRemoteCache == nil or fxNetDirty then
                local target = netFolder or ReplicatedStorage
                local okD, desc = pcall(function() return target:GetDescendants() end)
                if not okD or not desc then return end
                local found = {}
                for i, inst in ipairs(desc) do
                    if not netFolder and i % 1500 == 0 then
                        task.wait()
                    end
                    if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
                        local exactPs99 = isPs99 and PS99_EXACT_FX_REMOTES[inst.Name] == true
                        if exactPs99 or (matchesAny(inst.Name, REMOTE_FX_PATTERNS) and not matchesAny(inst.Name, REMOTE_KEEP_PATTERNS)) then
                            found[#found + 1] = { inst, exactPs99 }
                        end
                    end
                end
                fxRemoteCache = found
                fxNetDirty = false
            end
            local fxStubs = (getgenv and getgenv().__ONECLICK_HEADLESS_FX_STUBS) or {}
            if getgenv then getgenv().__ONECLICK_HEADLESS_FX_STUBS = fxStubs end
            for oldInst, oldStub in pairs(fxStubs) do
                if not oldInst or not oldInst.Parent then
                    pcall(function() oldStub:Disconnect() end)
                    fxStubs[oldInst] = nil
                end
            end
            for _, entry in ipairs(fxRemoteCache) do
                local inst = entry[1]
                local exactPs99 = entry[2]
                if inst and inst.Parent then
                    local okC, conns = pcall(getconnections, inst.OnClientEvent)
                    if okC and conns then
                        local ownStub = fxStubs[inst]
                        local disabledAny = false
                        local hasActiveOther = false
                        for _, c in ipairs(conns) do
                            if c ~= ownStub then
                                pcall(function()
                                    if not c or not c.Enabled then return end
                                    local fn = c.Function
                                    if not fn or (iscclosure and iscclosure(fn)) then
                                        hasActiveOther = true
                                        return
                                    end
                                    if fn == SHARED_FX_NOOP then
                                        hasActiveOther = true
                                        return
                                    end
                                    local okS, src = pcall(function() return debug and debug.info and debug.info(fn, "s") end)
                                    if okS and type(src) == "string" and (src:find("^ReplicatedStorage%.") or src:find("^Players%.") or src:find("^StarterPlayer%.")) then
                                        if exactPs99 or not isProtectedCore(relPath(src)) then
                                            c:Disable()
                                            disabledAny = true
                                            return
                                        end
                                    end
                                    hasActiveOther = true
                                end)
                            end
                        end
                        if disabledAny and not ownStub and not hasActiveOther then
                            local okStub, stub = pcall(function() return inst.OnClientEvent:Connect(SHARED_FX_NOOP) end)
                            if okStub and stub then
                                fxStubs[inst] = stub
                            end
                        end
                    end
                end
            end
        end)
    end

    -- require() runs in a side thread with a deadline: a game module stuck in WaitForChild must not freeze the
    -- optimizer before it writes headless_ready.json / starts the FPS keepalive (that caused rejoin loops).
    local function safeRequire(mod, timeoutSec)
        local box = nil
        task.spawn(function() box = { pcall(require, mod) } end)
        local t0 = os.clock()
        while box == nil and (os.clock() - t0) < (timeoutSec or 3) do
            task.wait(0.1)
        end
        if box == nil then return false, "require timeout" end
        return box[1], box[2]
    end

    local function muteVisualWorldFxModules()
        local mutedWfx = (getgenv and getgenv().__ONECLICK_MUTED_WORLDFX) or {}
        if getgenv then getgenv().__ONECLICK_MUTED_WORLDFX = mutedWfx end
        local libF = ReplicatedStorage:FindFirstChild("Library")
        local cliF = libF and libF:FindFirstChild("Client")
        local wfxF = cliF and cliF:FindFirstChild("WorldFX")
        local apMod = wfxF and wfxF:FindFirstChild("ArrowPointer3D")
        if not apMod or not apMod:IsA("ModuleScript") or mutedWfx[apMod] then
            return
        end
        mutedWfx[apMod] = true
        pcall(function()
            local okM, mod = safeRequire(apMod, 3)
            if not okM or type(mod) ~= "table" then return end
            local NOOP_OBJ = {}
            local NOOP_FN = function(...) return NOOP_OBJ end
            setmetatable(NOOP_OBJ, {
                __index = function() return NOOP_FN end,
                __newindex = function() end,
                __call = function() return NOOP_OBJ end,
            })
            for k, v in pairs(mod) do
                if type(v) == "function" then
                    local kl = string.lower(tostring(k))
                    local isPred = (kl:sub(1, 2) == "is" or kl:sub(1, 3) == "has" or kl:sub(1, 3) == "get")
                    if not isPred then
                        -- table swap only: hookfunction on game Lua closures can crash Delta Android (upvalue mismatch)
                        pcall(function() mod[k] = function(...) return NOOP_OBJ end end)
                    end
                end
            end
        end)
    end

    local function stripLightingChild(c)
        -- Always disable in-place (never :Destroy Lighting children so event transitions & Kaitun RestoreMapOptimizer never error)
        if not c then return end
        if c:IsA("PostEffect") then
            pcall(function() c.Enabled = false end)
        elseif c:IsA("Atmosphere") then
            pcall(function() c.Density = 0; c.Offset = 0; c.Glare = 0; c.Haze = 0 end)
        elseif c:IsA("Clouds") then
            pcall(function() c.Enabled = false; c.Cover = 0 end)
        elseif c:IsA("Sky") then
            pcall(function()
                c.SkyboxBk = ""
                c.SkyboxDn = ""
                c.SkyboxFt = ""
                c.SkyboxLf = ""
                c.SkyboxRt = ""
                c.SkyboxUp = ""
                c.SunTextureId = ""
                c.MoonTextureId = ""
                c.StarCount = 0
                c.CelestialBodiesShown = false
            end)
        end
    end

    local function stripMaterialVariant(mv)
        if not mv or not mv:IsA("MaterialVariant") then return end
        for _, prop in ipairs({"ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap"}) do
            if not pcall(function() mv[prop] = "" end) and sethiddenproperty then
                pcall(sethiddenproperty, mv, prop, "")
            end
        end
    end

    local function stripLightingAndTerrain()
        -- PS99-native PotatoMode (cuts breakable/orb/egg VFX allocation at source across all current & future events)
        pcall(function()
            local lib = ReplicatedStorage:FindFirstChild("Library")
            local varsInst = lib and (lib:FindFirstChild("Variables") or (lib:FindFirstChild("Client") and lib.Client:FindFirstChild("Variables")))
            if varsInst and varsInst:IsA("ModuleScript") then
                local okV, vars = safeRequire(varsInst, 3)
                if okV and type(vars) == "table" then
                    vars.PotatoMode = true
                end
            end
        end)
        pcall(function()
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 9e9
            Lighting.Brightness = 0
            pcall(function() Lighting.ShadowSoftness = 0 end)
            pcall(function() Lighting.EnvironmentDiffuseScale = 0; Lighting.EnvironmentSpecularScale = 0 end)
            for _, c in ipairs(Lighting:GetChildren()) do
                stripLightingChild(c)
            end
        end)
        pcall(function()
            local ms = game:GetService("MaterialService")
            if ms then
                if not pcall(function() ms.Use2022Materials = false end) and sethiddenproperty then
                    pcall(sethiddenproperty, ms, "Use2022Materials", false)
                end
                for mi, mv in ipairs(ms:GetDescendants()) do
                    if mi % 200 == 0 then task.wait() end
                    if mv:IsA("MaterialVariant") then
                        stripMaterialVariant(mv)
                    end
                end
            end
        end)
        pcall(function()
            local ter = Workspace:FindFirstChildOfClass("Terrain")
            if ter then
                ter.WaterWaveSize = 0
                ter.WaterWaveSpeed = 0
                ter.WaterReflectance = 0
                ter.WaterTransparency = 1
                if sethiddenproperty then
                    pcall(sethiddenproperty, ter, "Decoration", false)
                end
                pcall(function() ter.Decoration = false end)
                for _, tc in ipairs(ter:GetChildren()) do
                    if tc:IsA("Clouds") then
                        stripLightingChild(tc)
                    end
                end
            end
        end)
        pcall(function() SoundService.AmbientReverb = Enum.ReverbType.NoReverb end)
        pcall(function() SoundService.RespectFilteringEnabled = true end)
        pcall(function() SoundService.DopplerScale = 0; SoundService.RolloffScale = 0 end)
        pcall(function()
            if sethiddenproperty then
                pcall(sethiddenproperty, SoundService, "VolumetricAudio", Enum.VolumetricAudio.Disabled)
                pcall(sethiddenproperty, SoundService, "AcousticSimulationEnabled", false)
                pcall(sethiddenproperty, SoundService, "DefaultListenerLocation", Enum.ListenerLocation.None)
            end
            pcall(function() SoundService.VolumetricAudio = Enum.VolumetricAudio.Disabled end)
            pcall(function() SoundService.AcousticSimulationEnabled = false end)
            pcall(function() SoundService.DefaultListenerLocation = Enum.ListenerLocation.None end)
        end)
        pcall(function()
            for _, s in ipairs(SoundService:GetDescendants()) do
                if s:IsA("Sound") then
                    pcall(function()
                        s.Volume = 0
                        if s.Looped then
                            s.Looped = false
                            s:Stop()
                            s.SoundId = ""
                        end
                    end)
                elseif s:IsA("SoundGroup") then
                    pcall(function() s.Volume = 0 end)
                elseif s.ClassName == "AudioPlayer" then
                    pcall(function()
                        s.Volume = 0
                        if s.Looping then
                            s.Looping = false
                            s:Stop()
                            s.Asset = ""
                        end
                    end)
                elseif s.ClassName == "AudioFader" then
                    pcall(function() s.Volume = 0 end)
                elseif s.ClassName == "AudioDeviceInput" then
                    pcall(function() s.Muted = true end)
                elseif s:IsA("SoundEffect") then
                    pcall(function() s.Enabled = false end)
                elseif s.ClassName:sub(1, 5) == "Audio" then
                    pcall(function() s.Bypass = true end)
                end
            end
        end)
    end

    if getgenv and type(getgenv().__ONECLICK_HEADLESS_ANIM_CONNS) == "table" then
        for _, c in pairs(getgenv().__ONECLICK_HEADLESS_ANIM_CONNS) do
            pcall(function() c:Disconnect() end)
        end
    end
    local animConns = {}
    if getgenv then
        getgenv().__ONECLICK_HEADLESS_ANIM_CONNS = animConns
    end

    local function isLocalAnimator(anim)
        local ch = lp and lp.Character
        if ch and anim:IsDescendantOf(ch) then return true end
        local okM, m = pcall(function() return anim:FindFirstAncestorOfClass("Model") end)
        return okM and m ~= nil and lp ~= nil and m.Name == lp.Name
    end

    local function silenceAnimator(anim)
        if not anim or not anim:IsA("Animator") then return end
        -- Checked BEFORE stopping tracks (also covers respawn when lp.Character is not assigned yet)
        if isLocalAnimator(anim) then return end
        pcall(function() anim.PreferLodEnabled = true end)
        pcall(function()
            for _, trk in ipairs(anim:GetPlayingAnimationTracks()) do
                pcall(function() trk:Stop(0) end)
            end
        end)
        if not animConns[anim] then
            local okC, connA = pcall(function()
                return anim.AnimationPlayed:Connect(function(trk)
                    if not isCurrentRun() then return end
                    pcall(function() trk:Stop(0) end)
                end)
            end)
            if okC and connA then
                animConns[anim] = connA
            end
        end
    end

    -- O(1) fast-path class table for DescendantAdded: omits child UI nodes (ImageLabel/UIStroke/UIGradient) because their parent
    -- BillboardGui/SurfaceGui is disabled at the same event; prevents 5k-11k queue overflows during zone/plot bursts.
    local STRIP_FAST_CLASSES = {
        ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true, Sparkles = true,
        Decal = true, Texture = true, Sound = true, AudioPlayer = true, AudioFader = true, AudioDeviceInput = true,
        BillboardGui = true, SurfaceGui = true,
        PointLight = true, SpotLight = true, SurfaceLight = true, Explosion = true, Highlight = true,
        ForceField = true, SelectionBox = true, SelectionSphere = true,
        BoxHandleAdornment = true, SphereHandleAdornment = true, CylinderHandleAdornment = true,
        ConeHandleAdornment = true, LineHandleAdornment = true, ImageHandleAdornment = true,
        WireframeHandleAdornment = true, Path2D = true,
        SpecialMesh = true, MeshPart = true, Part = true, WedgePart = true, CornerWedgePart = true,
        TrussPart = true, UnionOperation = true, Shirt = true, Pants = true, ShirtGraphic = true,
        CharacterMesh = true, ViewportFrame = true, VideoFrame = true, Animator = true,
        Humanoid = true, IKControl = true, ProximityPrompt = true,
        SurfaceAppearance = true, WrapLayer = true, WrapTarget = true,
        AudioReverb = true, AudioEcho = true, AudioChorus = true, AudioEqualizer = true,
        AudioDistortion = true, AudioFlanger = true, AudioPitchShifter = true,
        AudioCompressor = true, AudioLimiter = true, AudioFilter = true,
        AudioEmitter = true, AudioListener = true,
    }
    local STRIP_INITIAL_CLASSES = {
        Part = true, WedgePart = true, CornerWedgePart = true, TrussPart = true,
        UnionOperation = true, SpawnLocation = true, Seat = true, VehicleSeat = true,
        Model = true, ImageLabel = true, ImageButton = true, UIGradient = true, UIStroke = true,
    }
    local STRIP_REP_CLASSES = {
        Sound = true, AudioPlayer = true, AudioFader = true, AudioDeviceInput = true,
        ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true, Sparkles = true,
        PointLight = true, SpotLight = true, SurfaceLight = true, Highlight = true, Explosion = true,
        ForceField = true, SelectionBox = true, SelectionSphere = true,
        BoxHandleAdornment = true, SphereHandleAdornment = true, CylinderHandleAdornment = true,
        ConeHandleAdornment = true, LineHandleAdornment = true, ImageHandleAdornment = true,
        WireframeHandleAdornment = true, Path2D = true,
        Decal = true, Texture = true, SurfaceAppearance = true, VideoFrame = true,
        -- Pre-strip heavy visual templates in ReplicatedStorage once so :Clone() skips GPU/mesh/stroke work (ImageLabel/ImageButton intentionally untouched for item/icon readers)
        MeshPart = true, SpecialMesh = true, Model = true,
        BillboardGui = true, SurfaceGui = true, ViewportFrame = true,
        UIGradient = true, UIStroke = true,
        Shirt = true, Pants = true, ShirtGraphic = true, CharacterMesh = true,
    }
    local UI_SKIP_ANCESTOR = {
        ImageLabel = true, ImageButton = true, UIGradient = true, UIStroke = true,
    }
    for k, v in pairs(STRIP_FAST_CLASSES) do
        STRIP_INITIAL_CLASSES[k] = v
    end

    local strippedGuiRoots = {}
    local starterGuiStripped = false
    local repFirstStripped = false
    local expStrip
    do
    local function _setTextureIdProp(inst) inst.TextureID = "" end
    local function _setTextureIdLower(inst) inst.TextureId = "" end
    local function _setImageProp(inst) inst.Image = "" end
    local function _setTextureProp(inst) inst.Texture = "" end
    local function _setSoundIdProp(inst) inst.SoundId = "" end
    local function _stopSound(inst) inst:Stop() end
    local function _disableEnabled(inst) inst.Enabled = false end
    local function _disableBillboard(inst) inst.Enabled = false; inst.MaxDistance = 1 end
    local ZERO_LIFETIME = NumberRange.new(0)
    local ZERO_SIZE = NumberSequence.new(0)
    local ONE_TRANSP = NumberSequence.new(1)
    local function _clearParticle(inst)
        inst.Enabled = false
        inst.Rate = 0
        inst.Lifetime = ZERO_LIFETIME
        inst.Size = ZERO_SIZE
        inst.Transparency = ONE_TRANSP
        inst.Texture = ""
        inst:Clear()
    end
    local function _clearBeam(inst)
        inst.Enabled = false
        inst.Texture = ""
        inst.Segments = 1
        inst.Transparency = ONE_TRANSP
        inst.Width0 = 0
        inst.Width1 = 0
    end
    local function _clearTrail(inst)
        inst.Enabled = false
        inst.Texture = ""
        inst.Lifetime = 0
        inst.MinLength = 9999
        inst.Transparency = ONE_TRANSP
    end
    local function _clearFire(inst)
        inst.Enabled = false
        inst.Size = 0
        inst.Heat = 0
    end
    local function _clearSmoke(inst)
        inst.Enabled = false
        inst.Opacity = 0
        inst.Size = 0
        inst.RiseVelocity = 0
    end
    local function _disableLight(inst) inst.Enabled = false; inst.Brightness = 0 end
    local function _disableHighlight(inst) inst.Enabled = false; inst.FillTransparency = 1; inst.OutlineTransparency = 1 end
    local function _clearShirt(inst) inst.ShirtTemplate = "" end
    local function _clearPants(inst) inst.PantsTemplate = "" end
    local function _clearGraphic(inst) inst.Graphic = "" end
    local function _clearCharMesh(inst) inst.BaseTextureId = 0; inst.OverlayTextureId = 0 end
    local function _setMeshPerf(inst) inst.RenderFidelity = Enum.RenderFidelity.Performance end
    local function _setMeshSingleSided(inst) inst.DoubleSided = false end
    local function _setModelLodDis(inst) inst.LevelOfDetail = Enum.ModelLevelOfDetail.Disabled end
    local function _setAudioCollideOff(inst) inst.AudioCanCollide = false end
    local function _setFluidForcesOff(inst) inst.EnableFluidForces = false end
    local function _setMeshFluidGeo(inst) inst.FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry end

    local meshTexMode = nil
    local meshPerfMode = nil
    local meshDblMode = nil
    local meshFluidMode = nil
    local modelLodMode = nil
    local audioCollideMode = nil
    local fluidForcesMode = nil
    local function probeMeshFluid(sample)
        if meshFluidMode ~= nil then return end
        if pcall(_setMeshFluidGeo, sample) then
            meshFluidMode = "direct"
        elseif sethiddenproperty and pcall(sethiddenproperty, sample, "FluidFidelity", Enum.FluidFidelity.UseCollisionGeometry) then
            meshFluidMode = "hidden"
        else
            meshFluidMode = "none"
        end
    end
    local function probeAudioCollide(sample)
        if audioCollideMode ~= nil then return end
        if pcall(_setAudioCollideOff, sample) then
            audioCollideMode = "direct"
        elseif sethiddenproperty and pcall(sethiddenproperty, sample, "AudioCanCollide", false) then
            audioCollideMode = "hidden"
        else
            audioCollideMode = "none"
        end
    end
    local function probeFluidForces(sample)
        if fluidForcesMode ~= nil then return end
        if pcall(_setFluidForcesOff, sample) then
            fluidForcesMode = "direct"
        elseif sethiddenproperty and pcall(sethiddenproperty, sample, "EnableFluidForces", false) then
            fluidForcesMode = "hidden"
        else
            fluidForcesMode = "none"
        end
    end
    local function probeMeshTex(sample)
        if meshTexMode ~= nil then return end
        if pcall(_setTextureIdProp, sample) then
            meshTexMode = "direct"
        elseif sethiddenproperty and pcall(sethiddenproperty, sample, "TextureID", "") then
            meshTexMode = "hidden"
        else
            meshTexMode = "none"
        end
    end
    local function probeMeshPerf(sample)
        if meshPerfMode ~= nil then return end
        if pcall(_setMeshPerf, sample) and sample.RenderFidelity == Enum.RenderFidelity.Performance then
            meshPerfMode = "direct"
        elseif sethiddenproperty and pcall(sethiddenproperty, sample, "RenderFidelity", Enum.RenderFidelity.Performance) and sample.RenderFidelity == Enum.RenderFidelity.Performance then
            meshPerfMode = "hidden"
        else
            meshPerfMode = "none"
        end
    end
    local function probeMeshDbl(sample)
        if meshDblMode ~= nil then return end
        if pcall(_setMeshSingleSided, sample) then
            meshDblMode = "direct"
        elseif sethiddenproperty and pcall(sethiddenproperty, sample, "DoubleSided", false) then
            meshDblMode = "hidden"
        else
            meshDblMode = "none"
        end
    end

    local function stripBasePart(inst)
        inst.Material = Enum.Material.SmoothPlastic
        inst.Reflectance = 0
        inst.CastShadow = false
        if audioCollideMode == nil then
            probeAudioCollide(inst)
        elseif audioCollideMode == "direct" then
            pcall(_setAudioCollideOff, inst)
        elseif audioCollideMode == "hidden" and sethiddenproperty then
            pcall(sethiddenproperty, inst, "AudioCanCollide", false)
        end
        if fluidForcesMode == nil then
            probeFluidForces(inst)
        elseif fluidForcesMode == "direct" then
            pcall(_setFluidForcesOff, inst)
        elseif fluidForcesMode == "hidden" and sethiddenproperty then
            pcall(sethiddenproperty, inst, "EnableFluidForces", false)
        end
        -- opt112a (multi-game safe): remove strictly non-collidable, non-interactive visual Workspace BaseParts
        -- from C++ Touch/Raycast spatial BVH (never touches Characters, Seats, TouchTransmitters, ClickDetectors, INTERACT/Breakables, or ReplicatedStorage prefabs).
        if not inst.CanCollide and not inst:IsA("Seat") and not inst:IsA("VehicleSeat") and inst:IsDescendantOf(Workspace) then
            local okQ, quiet = pcall(function()
                local cur = inst.Parent
                while cur and cur ~= Workspace do
                    local cn = cur.Name
                    if cn == "INTERACT" or cn == "Breakables" or cn == "Lootbags" or cn == "Orbs" or cur:FindFirstChildOfClass("Humanoid") ~= nil then
                        return false
                    end
                    cur = cur.Parent
                end
                for _, ch in ipairs(inst:GetChildren()) do
                    if ch:IsA("TouchTransmitter") or ch:IsA("ClickDetector") or ch:IsA("ProximityPrompt") then
                        return false
                    end
                end
                return true
            end)
            if okQ and quiet then
                pcall(function()
                    inst.CanTouch = false
                    inst.CanQuery = false
                end)
            end
        end
    end
    local function stripMeshPart(inst)
        stripBasePart(inst)
        if meshTexMode == nil then
            probeMeshTex(inst)
        elseif meshTexMode == "direct" then
            pcall(_setTextureIdProp, inst)
        elseif meshTexMode == "hidden" and sethiddenproperty then
            pcall(sethiddenproperty, inst, "TextureID", "")
        end
        if not DISABLE_3D_RENDER and inst.RenderFidelity ~= Enum.RenderFidelity.Performance then
            if meshPerfMode == nil then
                probeMeshPerf(inst)
            elseif meshPerfMode == "direct" then
                pcall(_setMeshPerf, inst)
            elseif meshPerfMode == "hidden" and sethiddenproperty then
                pcall(sethiddenproperty, inst, "RenderFidelity", Enum.RenderFidelity.Performance)
            end
        end
        if inst.DoubleSided then
            if meshDblMode == nil then
                probeMeshDbl(inst)
            elseif meshDblMode == "direct" then
                pcall(_setMeshSingleSided, inst)
            elseif meshDblMode == "hidden" and sethiddenproperty then
                pcall(sethiddenproperty, inst, "DoubleSided", false)
            end
        end
        if meshFluidMode == nil then
            probeMeshFluid(inst)
        elseif meshFluidMode == "direct" then
            pcall(_setMeshFluidGeo, inst)
        elseif meshFluidMode == "hidden" and sethiddenproperty then
            pcall(sethiddenproperty, inst, "FluidFidelity", Enum.FluidFidelity.UseCollisionGeometry)
        end
    end
    local function stripSurfaceAppearance(inst)
        for _, prop in ipairs({"ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap"}) do
            if not pcall(function() inst[prop] = "" end) and sethiddenproperty then
                pcall(sethiddenproperty, inst, prop, "")
            end
        end
    end
    local function stripHumanoid(hum)
        if not hum or not hum:IsA("Humanoid") then return end
        if isLocalAnimator(hum) then return end
        pcall(function() hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end)
        pcall(function() hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff end)
    end
    local function probeModelLod(sample)
        if modelLodMode ~= nil then return end
        if pcall(_setModelLodDis, sample) then
            modelLodMode = "direct"
        elseif sethiddenproperty and pcall(sethiddenproperty, sample, "LevelOfDetail", Enum.ModelLevelOfDetail.Disabled) then
            modelLodMode = "hidden"
        else
            modelLodMode = "none"
        end
    end
    local function stripModelLod(inst)
        if not DISABLE_3D_RENDER then return end
        if inst.LevelOfDetail ~= Enum.ModelLevelOfDetail.Disabled then
            if modelLodMode == nil then
                probeModelLod(inst)
            elseif modelLodMode == "direct" then
                pcall(_setModelLodDis, inst)
            elseif modelLodMode == "hidden" and sethiddenproperty then
                pcall(sethiddenproperty, inst, "LevelOfDetail", Enum.ModelLevelOfDetail.Disabled)
            end
        end
    end
    local function stripBillboardGui(inst)
        pcall(_disableBillboard, inst)
    end
    local function stripSurfaceGui(inst)
        pcall(function()
            inst.Enabled = false
            inst.PixelsPerStud = 1
            inst.LightInfluence = 0
        end)
    end
    local function stripProximityPrompt(inst)
        -- Style=Custom removes Roblox's built-in C++ BillboardGui prompt visuals while keeping Enabled & fireproximityprompt() 100% functional
        if not DISABLE_3D_RENDER then return end
        pcall(function() inst.Style = Enum.ProximityPromptStyle.Custom end)
    end
    local function stripIkControl(inst)
        if not inst or isLocalAnimator(inst) then return end
        pcall(function() inst.Enabled = false end)
    end
    local function stripAudioDsp(inst)
        pcall(function() inst.Bypass = true end)
    end
    local function stripAudioSpatial(inst)
        pcall(function() inst.AcousticSimulationEnabled = false end)
    end
    local function stripEnabledFalse(inst)
        pcall(_disableEnabled, inst)
    end
    local function stripDecalOrTexture(inst)
        inst.Transparency = 1
        pcall(_setTextureProp, inst)
    end
    local function stripParticleEmitter(inst)
        pcall(_clearParticle, inst)
    end
    local function stripBeam(inst)
        pcall(_clearBeam, inst)
    end
    local function stripTrail(inst)
        pcall(_clearTrail, inst)
    end
    local function stripFire(inst)
        pcall(_clearFire, inst)
    end
    local function stripSmoke(inst)
        pcall(_clearSmoke, inst)
    end
    local function stripLight(inst)
        pcall(_disableLight, inst)
    end
    local function stripExplosion(inst)
        inst.BlastPressure = 1
        inst.BlastRadius = 1
        inst.Visible = false
    end
    local function stripHighlight(inst)
        pcall(_disableHighlight, inst)
    end
    local function stripSpecialMesh(inst)
        pcall(_setTextureIdLower, inst)
    end
    local function stripSound(inst)
        inst.Volume = 0
        -- Only stop/clear looped ambient/music sounds: calling :Stop() or clearing SoundId on a one-shot
        -- Sound prevents Sound.Ended from firing, leaking Sound+Part hosts (__DEBRIS, HumanoidRootPart)
        -- and hanging game coroutines awaiting Sound.Ended.
        if inst.Looped then
            inst.Looped = false
            pcall(_stopSound, inst)
            pcall(_setSoundIdProp, inst)
        end
    end
    local function stripAudioPlayer(inst)
        pcall(function()
            inst.Volume = 0
            if inst.Looping then
                inst.Looping = false
                inst:Stop()
                inst.Asset = ""
            end
        end)
    end
    local function stripAudioFader(inst)
        pcall(function() inst.Volume = 0 end)
    end
    local function stripAudioDeviceInput(inst)
        pcall(function() inst.Muted = true end)
    end
    local function stripVideoFrame(inst)
        inst.Visible = false
        pcall(function()
            inst.Playing = false
            inst.Volume = 0
        end)
    end
    local function stripVisibleFalse(inst)
        inst.Visible = false
    end
    local function stripImage(inst)
        pcall(_setImageProp, inst)
    end
    local function _clearBtnImages(inst)
        inst.Image = ""
        inst.HoverImage = ""
        inst.PressedImage = ""
    end
    local function stripImageButton(inst)
        pcall(_clearBtnImages, inst)
    end
    local function _clearScrollImages(inst)
        inst.TopImage = ""
        inst.MidImage = ""
        inst.BottomImage = ""
    end
    local function stripScrollingFrame(inst)
        pcall(_clearScrollImages, inst)
    end

    local STRIP_HANDLERS = {
        MeshPart = stripMeshPart,
        Part = stripBasePart,
        WedgePart = stripBasePart,
        CornerWedgePart = stripBasePart,
        TrussPart = stripBasePart,
        UnionOperation = stripBasePart,
        SpawnLocation = stripBasePart,
        Seat = stripBasePart,
        VehicleSeat = stripBasePart,
        SurfaceAppearance = stripSurfaceAppearance,
        WrapLayer = stripEnabledFalse,
        BillboardGui = stripBillboardGui,
        SurfaceGui = stripSurfaceGui,
        ProximityPrompt = stripProximityPrompt,
        IKControl = stripIkControl,
        AudioReverb = stripAudioDsp,
        AudioEcho = stripAudioDsp,
        AudioChorus = stripAudioDsp,
        AudioEqualizer = stripAudioDsp,
        AudioDistortion = stripAudioDsp,
        AudioFlanger = stripAudioDsp,
        AudioPitchShifter = stripAudioDsp,
        AudioCompressor = stripAudioDsp,
        AudioLimiter = stripAudioDsp,
        AudioFilter = stripAudioDsp,
        AudioEmitter = stripAudioSpatial,
        AudioListener = stripAudioSpatial,
        Decal = stripDecalOrTexture,
        Texture = stripDecalOrTexture,
        ParticleEmitter = stripParticleEmitter,
        Trail = stripTrail,
        Beam = stripBeam,
        Fire = stripFire,
        Smoke = stripSmoke,
        Sparkles = stripEnabledFalse,
        PointLight = stripLight,
        SpotLight = stripLight,
        SurfaceLight = stripLight,
        Explosion = stripExplosion,
        Highlight = stripHighlight,
        ForceField = stripVisibleFalse,
        SelectionBox = stripVisibleFalse,
        SelectionSphere = stripVisibleFalse,
        BoxHandleAdornment = stripVisibleFalse,
        SphereHandleAdornment = stripVisibleFalse,
        CylinderHandleAdornment = stripVisibleFalse,
        ConeHandleAdornment = stripVisibleFalse,
        LineHandleAdornment = stripVisibleFalse,
        ImageHandleAdornment = stripVisibleFalse,
        WireframeHandleAdornment = stripVisibleFalse,
        Path2D = stripVisibleFalse,
        SpecialMesh = stripSpecialMesh,
        Sound = stripSound,
        AudioPlayer = stripAudioPlayer,
        AudioFader = stripAudioFader,
        AudioDeviceInput = stripAudioDeviceInput,
        Shirt = function(inst) pcall(_clearShirt, inst) end,
        Pants = function(inst) pcall(_clearPants, inst) end,
        ShirtGraphic = function(inst) pcall(_clearGraphic, inst) end,
        CharacterMesh = function(inst) pcall(_clearCharMesh, inst) end,
        ViewportFrame = stripVisibleFalse,
        VideoFrame = stripVideoFrame,
        ImageLabel = stripImage,
        ImageButton = stripImageButton,
        ScrollingFrame = stripScrollingFrame,
        UIGradient = stripEnabledFalse,
        UIStroke = stripEnabledFalse,
        Animator = silenceAnimator,
        Humanoid = stripHumanoid,
        Model = stripModelLod,
    }

    -- Future-Proof Zero-Break stripInstance (O(1) ClassName dispatch):
    -- Always disables visuals & blanks textures/sounds IN-PLACE (never :Destroy() child nodes inside game/event models so
    -- no current or future PS99 event script can ever throw "X is not a valid member of Y" or Parent-NULL warnings!)
    local function stripInstance(inst, _unused)
        if not inst then return end
        local iName = inst.Name
        if iName:find("SafeFloor", 1, true) then return end
        if iName == "Highlight" and inst.Parent and inst.Parent.Name == "RenderedEggs" then return end
        local handler = STRIP_HANDLERS[inst.ClassName]
        if handler then
            handler(inst)
        elseif inst:IsA("SoundEffect") then
            pcall(_disableEnabled, inst)
        elseif inst:IsA("BasePart") then
            stripBasePart(inst)
        end
    end

    local GUI_STRIP_HANDLERS = {
        ViewportFrame = stripVisibleFalse,
        VideoFrame = stripVideoFrame,
        Path2D = stripVisibleFalse,
        BillboardGui = stripEnabledFalse,
        SurfaceGui = stripEnabledFalse,
        ImageLabel = stripImage,
        ImageButton = stripImageButton,
        ScrollingFrame = stripScrollingFrame,
        UIGradient = stripEnabledFalse,
        UIStroke = stripEnabledFalse,
        Sound = stripSound,
        AudioPlayer = stripAudioPlayer,
        AudioFader = stripAudioFader,
    }
    local GUI_3D_STRIP_CLASSES = {
        MeshPart = true, SpecialMesh = true, Part = true,
        Decal = true, Texture = true, SurfaceAppearance = true,
        ParticleEmitter = true, Trail = true, Beam = true,
        PointLight = true, SpotLight = true, SurfaceLight = true, Highlight = true,
    }
    local SWEEP_FRAME_BUDGET = 0.002
    local OFF_SHOP_TEXT_GUIS = {
        ExclusiveShop = true,
        EventPass = true,
        FeastPass = true,
        PaidPowerup = true,
        ExclusiveRaffle = true,
        WagerWindow = true,
    }
    local function stripGuiSubtreeVisuals(root, keepUi)
        local hideCanvas = DISABLE_3D_RENDER and not keepUi
        local clearOffShopText = hideCanvas and root:IsA("ScreenGui") and (not root.Enabled) and OFF_SHOP_TEXT_GUIS[root.Name] == true
        local t0 = os.clock()
        for gi, inst in ipairs(root:GetDescendants()) do
            if not isCurrentRun() then break end
            local cls = inst.ClassName
            local fn = GUI_STRIP_HANDLERS[cls]
            if fn then
                pcall(fn, inst)
            elseif (not keepUi) and GUI_3D_STRIP_CLASSES[cls] then
                local h3d = STRIP_HANDLERS[cls]
                if h3d then
                    pcall(h3d, inst)
                elseif inst:IsA("BasePart") then
                    pcall(stripBasePart, inst)
                end
            elseif hideCanvas and cls == "CanvasGroup" then
                pcall(stripVisibleFalse, inst)
            elseif clearOffShopText and cls == "TextLabel" then
                pcall(function()
                    if inst.Text ~= "" then inst.Text = "" end
                end)
            end
            if (gi % 64) == 0 and (os.clock() - t0) >= SWEEP_FRAME_BUDGET then
                task.wait()
                t0 = os.clock()
            end
        end
    end
    expStrip = { _disableEnabled, stripHumanoid, stripAudioDsp, stripSound, stripAudioPlayer, stripAudioFader, stripAudioDeviceInput, stripInstance, stripGuiSubtreeVisuals }
    end
    local _disableEnabled, stripHumanoid, stripAudioDsp, stripSound, stripAudioPlayer, stripAudioFader, stripAudioDeviceInput, stripInstance, stripGuiSubtreeVisuals =
        expStrip[1], expStrip[2], expStrip[3], expStrip[4], expStrip[5], expStrip[6], expStrip[7], expStrip[8], expStrip[9]
    local function mutePlayerGuiViewports(topOnly, forceResweep)
        local disabledGuis = (getgenv and getgenv().__ONECLICK_DISABLED_GUIS) or nil
        if type(disabledGuis) ~= "table" then
            disabledGuis = {}
        else
            -- Strong-key table: clear any legacy weak metatable and prune destroyed ScreenGuis deterministically
            pcall(setmetatable, disabledGuis, nil)
            pruneDeadInstanceKeys(disabledGuis)
        end
        pruneDeadInstanceKeys(strippedGuiRoots)
        if getgenv then getgenv().__ONECLICK_DISABLED_GUIS = disabledGuis end
        pcall(function()
            local pg = lp:FindFirstChildOfClass("PlayerGui")
            if pg then
                for _, sg in ipairs(pg:GetChildren()) do
                    if sg:IsA("ScreenGui") then
                        local keepUi = isProtectedGui(sg)
                        if DISABLE_3D_RENDER and sg.Enabled and not keepUi then
                            pcall(function()
                                sg.Enabled = false
                                disabledGuis[sg] = true
                            end)
                        end
                        -- Never strip textures/borders inside user Kaitun/Hub/TabLabel dashboards; resweep Main & non-protected GUIs on long soak
                        if not topOnly and (forceResweep or not strippedGuiRoots[sg]) and (sg.Name == "Main" or not keepUi) then
                            strippedGuiRoots[sg] = true
                            stripGuiSubtreeVisuals(sg, keepUi)
                        end
                    elseif sg:IsA("BillboardGui") or sg:IsA("SurfaceGui") then
                        pcall(function() sg.Enabled = false end)
                    elseif sg:IsA("Folder") and not isProtectedGui(sg) then
                        if not topOnly and (forceResweep or not strippedGuiRoots[sg]) then
                            strippedGuiRoots[sg] = true
                            stripGuiSubtreeVisuals(sg, false)
                        end
                    end
                end
            end
            if not topOnly and not starterGuiStripped then
                starterGuiStripped = true
                local stg = game:GetService("StarterGui")
                if stg then
                    stripGuiSubtreeVisuals(stg, true)
                end
            end
            if not topOnly and not repFirstStripped then
                repFirstStripped = true
                local rf = game:GetService("ReplicatedFirst")
                if rf then
                    stripGuiSubtreeVisuals(rf, true)
                end
            end
        end)
    end

    local DEBRIS_PRESERVE = {
        PERSISTENT = true,
        TravelingMerchant = true,
        Currency = true,
        GREYBOX_WIP = true,
        Ragdolls = true,
        ASSETS = true,
        TurkeyTag = true,
        MysteryStoreSwap = true,
        Medium = true,
        Small = true,
        Large = true,
        Arrow = true,
        ArrowPointer = true,
        ArrowPointer3D = true,
    }
    local WORLD_CLUTTER = {
        ["PSX Portal"] = true,
        ["Border"] = true,
        ["PSX Hall"] = true,
        ["FlyBorder"] = true,
        ["GREYBOX_WIP"] = true,
        ["Tiles"] = true,
        ["__INSTANCE_SCENERY"] = true,
    }

    local function hidePooledDebris(inst)
        pcall(stripInstance, inst, true)
        if inst:IsA("BasePart") then
            inst.Transparency = 1
            inst.CastShadow = false
            pcall(function()
                inst.CanCollide = false
                inst.CanTouch = false
                inst.CanQuery = false
            end)
        end
        for _, d in ipairs(inst:GetDescendants()) do
            pcall(stripInstance, d, true)
            if d:IsA("BasePart") then
                d.Transparency = 1
                d.CastShadow = false
                pcall(function()
                    d.CanCollide = false
                    d.CanTouch = false
                    d.CanQuery = false
                end)
            end
        end
    end

    local WORLD_CLUTTER_DECOR = {
        ["PSX Portal"] = true,
        ["PSX Hall"] = true,
        ["GREYBOX_WIP"] = true,
        ["__INSTANCE_SCENERY"] = true,
    }
    local CLUTTER_DESTROY_CLASSES = {
        Decal = true, Texture = true, ParticleEmitter = true, Trail = true, Beam = true,
        Fire = true, Smoke = true, Sparkles = true, PointLight = true, SpotLight = true,
        SurfaceLight = true, SurfaceAppearance = true, Sound = true, Highlight = true,
        BillboardGui = true, SurfaceGui = true,
    }
    local clutterHidden = {}
    local function hideWorldClutter(wc)
        -- Never :Destroy() map containers (Tiles/Border/Scenery are indexed by game/Kaitun code).
        -- Decor containers strip child FX & disable collision; walkable containers keep CanCollide while disabling CanTouch/CanQuery.
        if clutterHidden[wc] then return end
        clutterHidden[wc] = true
        local isDecor = WORLD_CLUTTER_DECOR[wc.Name] == true
        local n = 0
        local t0 = os.clock()
        local function processNode(d, allowDestroy)
            if allowDestroy and CLUTTER_DESTROY_CLASSES[d.ClassName] then
                pcall(function() d:Destroy() end)
            else
                pcall(stripInstance, d, true)
                if d:IsA("BasePart") then
                    pcall(function()
                        d.Transparency = 1
                        d.CastShadow = false
                        if isDecor then
                            d.CanTouch = false
                            d.CanQuery = false
                            d.CanCollide = false
                        end
                    end)
                end
            end
            n += 1
            if (n % 48) == 0 and (os.clock() - t0) >= 0.002 then
                task.wait()
                t0 = os.clock()
            end
        end
        processNode(wc, false)
        local okD, desc = pcall(function() return wc:GetDescendants() end)
        if okD and desc then
            for _, d in ipairs(desc) do
                if d and d.Parent then
                    processNode(d, isDecor)
                end
            end
        end
    end

    local function _destroyInst(inst)
        inst:Destroy()
    end

    local PURE_FX_DEBRIS_CLASSES = {
        ParticleEmitter = true, Explosion = true, Beam = true, Trail = true,
        Sound = true, BillboardGui = true, Decal = true, Texture = true,
        PointLight = true, SpotLight = true, SurfaceLight = true, Fire = true,
        Smoke = true, Sparkles = true,
    }

    local function hasInteractiveDesc(node)
        if not node then return true end
        if node:IsA("ClickDetector") or node:IsA("ProximityPrompt") or node:IsA("TouchTransmitter")
            or node:IsA("RemoteEvent") or node:IsA("RemoteFunction") or node:IsA("BaseScript")
            or node:IsA("Humanoid") or node:IsA("Seat") or node:IsA("VehicleSeat") then
            return true
        end
        local okD, desc = pcall(function() return node:GetDescendants() end)
        if not okD or not desc then return true end
        for _, d in ipairs(desc) do
            if d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("TouchTransmitter")
                or d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BaseScript")
                or d:IsA("Humanoid") or d:IsA("Seat") or d:IsA("VehicleSeat") then
                return true
            end
        end
        return false
    end

    local function cleanTopDebrisFolder(folder)
        if not folder then return end
        local genericDebris = (folder.Name == "Debris" and not isPs99Game())
        for _, c in ipairs(folder:GetChildren()) do
            local cn = c.Name
            local isArrowPool = (cn == "Medium" or cn == "Small" or cn == "Large" or cn:find("Arrow", 1, true) ~= nil)
            if isArrowPool then
                pcall(hidePooledDebris, c)
            elseif genericDebris then
                -- Multi-game safe: on non-PS99 games, Workspace.Debris may hold active gameplay projectiles/bobbers/drops;
                -- only destroy strictly pure-FX objects with zero interactive descendants.
                if PURE_FX_DEBRIS_CLASSES[c.ClassName] and not hasInteractiveDesc(c) then
                    pcall(_destroyInst, c)
                end
            else
                local keepDebris = c:IsA("Folder")
                    or DEBRIS_PRESERVE[cn]
                    or cn:sub(-3) == "Tag"
                    or cn:sub(1, 1) == "_"
                    or cn:find("SafeFloor", 1, true) ~= nil
                if not keepDebris then
                    pcall(_destroyInst, c)
                end
            end
        end
    end

    local sceneryCleaned = {}
    local function purgePureScenery()
        -- opt99 (multi-game safe): Strict structural-signature scenery cull ONLY when DISABLE_3D_RENDER is true
        -- and Workspace.__THINGS + Map* with INTERACT siblings exist (zero effect on Blox Fruits/Anime/Fisch/etc.).
        -- Never destroys folders, CanCollide=true floors, or interactive objects; micro-budgeted at 2ms/slice.
        if not DISABLE_3D_RENDER then return end
        local things = Workspace:FindFirstChild("__THINGS")
        if not things then return end
        pruneDeadInstanceKeys(sceneryCleaned)
        local t0 = os.clock()
        local steps = 0
        local function maybeYield()
            steps += 1
            if (steps % 48) == 0 and (os.clock() - t0) >= SWEEP_FRAME_BUDGET then
                task.wait()
                t0 = os.clock()
            end
        end
        local function hasCollideOrInteractive(node)
            if not node then return true end
            if node:IsA("BasePart") and node.CanCollide then return true end
            if node:IsA("ClickDetector") or node:IsA("ProximityPrompt") or node:IsA("TouchTransmitter")
                or node:IsA("RemoteEvent") or node:IsA("RemoteFunction") or node:IsA("BaseScript")
                or node:IsA("Humanoid") or node:IsA("Seat") or node:IsA("VehicleSeat") then
                return true
            end
            local okD, desc = pcall(function() return node:GetDescendants() end)
            if not okD or not desc then return true end
            for _, d in ipairs(desc) do
                if (d:IsA("BasePart") and d.CanCollide)
                    or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("TouchTransmitter")
                    or d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BaseScript")
                    or d:IsA("Humanoid") or d:IsA("Seat") or d:IsA("VehicleSeat") then
                    return true
                end
            end
            return false
        end
        local function stripNonDestructive(node)
            pcall(stripInstance, node, true)
            if node:IsA("BasePart") then
                pcall(function() node.Transparency = 1; node.CastShadow = false end)
            end
            local okD, desc = pcall(function() return node:GetDescendants() end)
            if okD and desc then
                for _, d in ipairs(desc) do
                    if not isCurrentRun() then break end
                    pcall(stripInstance, d, true)
                    if d:IsA("BasePart") then
                        pcall(function() d.Transparency = 1; d.CastShadow = false end)
                    end
                    maybeYield()
                end
            end
        end
        local function cullPartsLodContainer(lod)
            -- opt118b: Granular 1-level child cull inside mixed PARTS_LOD models (harvests pure non-collidable decor
            -- clusters while strictly preserving every CanCollide=true floor and every interactive descendant).
            for _, lc in ipairs(lod:GetChildren()) do
                if not isCurrentRun() then break end
                if not hasCollideOrInteractive(lc) then
                    pcall(_destroyInst, lc)
                elseif lc:IsA("Model") or lc:IsA("Folder") then
                    for _, sub in ipairs(lc:GetChildren()) do
                        if not isCurrentRun() then break end
                        if not hasCollideOrInteractive(sub) then
                            pcall(_destroyInst, sub)
                        else
                            stripNonDestructive(sub)
                        end
                        maybeYield()
                    end
                else
                    stripNonDestructive(lc)
                end
                maybeYield()
            end
        end
        local hasBigGamesMap = false
        for _, ch in ipairs(Workspace:GetChildren()) do
            if not isCurrentRun() then break end
            local cname = ch.Name
            if cname == "Map" or cname:match("^Map%d+$") then
                for _, zone in ipairs(ch:GetChildren()) do
                    if not isCurrentRun() then break end
                    if zone:FindFirstChild("INTERACT") ~= nil then
                        hasBigGamesMap = true
                        local lod = zone:FindFirstChild("PARTS_LOD")
                        if lod and not sceneryCleaned[lod] then
                            sceneryCleaned[lod] = true
                            cullPartsLodContainer(lod)
                        end
                    end
                end
            end
        end
        if hasBigGamesMap then
            -- opt112b: Also clean PARTS_LOD in sibling Map* zones without INTERACT (e.g. Map4 distant zones I=0,L=1), strictly keeping collide/interactive guards.
            for _, ch in ipairs(Workspace:GetChildren()) do
                if not isCurrentRun() then break end
                local cname = ch.Name
                if cname == "Map" or cname:match("^Map%d+$") then
                    for _, zone in ipairs(ch:GetChildren()) do
                        if not isCurrentRun() then break end
                        local lod = zone:FindFirstChild("PARTS_LOD")
                        if lod and not sceneryCleaned[lod] then
                            sceneryCleaned[lod] = true
                            cullPartsLodContainer(lod)
                        end
                    end
                end
            end
            local ph = things:FindFirstChild("PetsHidden")
            if ph and not sceneryCleaned[ph] then
                sceneryCleaned[ph] = true
                stripNonDestructive(ph)
            end
            for _, ch in ipairs(Workspace:GetChildren()) do
                if not isCurrentRun() then break end
                if ch.Name:sub(1, 16) == "ALWAYS_RENDERING" and not sceneryCleaned[ch] then
                    sceneryCleaned[ch] = true
                    for _, ac in ipairs(ch:GetChildren()) do
                        if not isCurrentRun() then break end
                        local an = ac.Name
                        local keepAr = (an == "Ground" or an == "SAFETY" or an == "CENTER"
                            or an:find("Spawn", 1, true) ~= nil or an:find("Floor", 1, true) ~= nil or an:find("Border", 1, true) ~= nil)
                        if not keepAr then
                            if not hasCollideOrInteractive(ac) then
                                pcall(_destroyInst, ac)
                            else
                                stripNonDestructive(ac)
                            end
                        end
                        maybeYield()
                    end
                end
            end
        end
        local plots = things:FindFirstChild("Plots")
        if plots then
            local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            local myPos = hrp and hrp.Position or nil
            for _, pl in ipairs(plots:GetChildren()) do
                if not isCurrentRun() then break end
                local okD, desc = pcall(function() return pl:GetDescendants() end)
                local dCnt = (okD and desc) and #desc or 0
                -- opt118c: Count-stamped far-plot strip so late-streamed World 2 Sections get stripped non-destructively too
                if dCnt > 0 and sceneryCleaned[pl] ~= dCnt then
                    local isFar = true
                    if myPos then
                        local bp = pl:FindFirstChildWhichIsA("BasePart", true)
                        if bp and (bp.Position - myPos).Magnitude <= 250 then
                            isFar = false
                        end
                    end
                    if isFar then
                        sceneryCleaned[pl] = dCnt
                        for _, d in ipairs(desc) do
                            if not isCurrentRun() then break end
                            pcall(stripInstance, d, true)
                            if d:IsA("BasePart") then
                                pcall(function()
                                    d.CastShadow = false
                                    d.CanTouch = false
                                    d.CanQuery = false
                                end)
                            end
                            maybeYield()
                        end
                    end
                end
            end
        end
    end

    local function purgeGameDebris()
        pcall(function()
            pruneDeadInstanceKeys(clutterHidden)
            pcall(purgePureScenery)
            -- Reap already-orphaned generic one-shot Sounds (SoundId=="" & Volume==0 & not playing) stuck on HumanoidRootParts from older runs
            for _, plr in ipairs(Players:GetPlayers()) do
                local ch = plr and plr.Character
                local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
                if hrp then
                    for _, s in ipairs(hrp:GetChildren()) do
                        if s:IsA("Sound") and s.Name == "Sound" and s.SoundId == "" and s.Volume == 0 and not s.IsPlaying then
                            pcall(_destroyInst, s)
                        end
                    end
                end
            end
            local things = Workspace:FindFirstChild("__THINGS")
            local ic = things and things:FindFirstChild("__INSTANCE_CONTAINER")
            local activeEvt = ic and ic:FindFirstChild("Active")
            local inActiveEvt = (activeEvt and #activeEvt:GetChildren() > 0) == true
            for _, wc in ipairs(Workspace:GetChildren()) do
                if WORLD_CLUTTER_DECOR[wc.Name] or (inActiveEvt and WORLD_CLUTTER[wc.Name]) then
                    hideWorldClutter(wc)
                end
            end
            for _, dName in ipairs({"__DEBRIS", "Debris", "__THINGS"}) do
                local folder = Workspace:FindFirstChild(dName)
                if folder then
                    if dName == "__THINGS" then
                        for _, subName in ipairs({"Pets", "Orbs", "Lootbags", "Ornaments", "Ski Chairs"}) do
                            local sub = folder:FindFirstChild(subName)
                            if sub then
                                local isPickup = (subName == "Orbs" or subName == "Lootbags")
                                local tSub = os.clock()
                                for pi, item in ipairs(sub:GetDescendants()) do
                                    if not isCurrentRun() then break end
                                    pcall(stripInstance, item, true)
                                    if item:IsA("BasePart") then
                                        item.Transparency = 1
                                        item.CastShadow = false
                                        pcall(function()
                                            item.CanCollide = false
                                            if not isPickup then
                                                item.CanTouch = false
                                                item.CanQuery = false
                                            end
                                        end)
                                    end
                                    if (pi % 64) == 0 and (os.clock() - tSub) >= 0.002 then
                                        task.wait()
                                        tSub = os.clock()
                                    end
                                end
                            end
                        end
                    else
                        cleanTopDebrisFolder(folder)
                    end
                end
            end
        end)
    end

    local DISABLED_HUM_STATES = {
        Enum.HumanoidStateType.Ragdoll,
        Enum.HumanoidStateType.FallingDown,
        Enum.HumanoidStateType.GettingUp,
        Enum.HumanoidStateType.PlatformStanding,
    }

    local function freezeCharacterAnimations(char, isOtherPlayer)
        if not char then return end
        pcall(function()
            local animScript = char:FindFirstChild("Animate")
            if animScript and animScript:IsA("LocalScript") then
                animScript.Disabled = true
            end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                if isOtherPlayer then
                    pcall(function() hum.EvaluateStateMachine = false end)
                    stripHumanoid(hum)
                else
                    pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, true) end)
                    pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, true) end)
                end
                for _, st in ipairs(DISABLED_HUM_STATES) do
                    -- Keep PlatformStanding available on the local Humanoid (hubs/tween movement use PlatformStand=true)
                    if isOtherPlayer or st ~= Enum.HumanoidStateType.PlatformStanding then
                        pcall(function() hum:SetStateEnabled(st, false) end)
                    end
                end
                local animator = hum:FindFirstChildOfClass("Animator")
                if animator then
                    if isOtherPlayer then
                        silenceAnimator(animator)
                    else
                        pcall(function()
                            for _, trk in ipairs(animator:GetPlayingAnimationTracks()) do
                                pcall(function() trk:Stop(0) end)
                            end
                        end)
                    end
                end
            end
            for _, inst in ipairs(char:GetDescendants()) do
                if isOtherPlayer and (
                    inst:IsA("Accessory") or inst:IsA("Hat") or inst:IsA("Shirt") or inst:IsA("Pants")
                    or inst:IsA("ShirtGraphic") or inst:IsA("CharacterMesh") or inst:IsA("SurfaceAppearance")
                    or inst:IsA("WrapLayer") or inst:IsA("WrapTarget") or inst:IsA("FaceControls") or inst:IsA("IKControl")
                ) then
                    pcall(function() inst:Destroy() end)
                elseif isOtherPlayer and (
                    inst:IsA("AnimationConstraint") or inst:IsA("BallSocketConstraint")
                    or inst:IsA("NoCollisionConstraint") or inst:IsA("AlignPosition")
                    or inst:IsA("AlignOrientation") or inst:IsA("RopeConstraint") or inst:IsA("SpringConstraint")
                ) then
                    pcall(_disableEnabled, inst)
                else
                    pcall(stripInstance, inst, not isOtherPlayer)
                    if isOtherPlayer and inst:IsA("BasePart") then
                        inst.Transparency = 1
                        pcall(function()
                            inst.CanTouch = false
                            inst.CanQuery = false
                            inst.CanCollide = false
                            inst.Massless = true
                        end)
                    end
                end
            end
        end)
    end

    local function muteOtherPlayers()
        pcall(function()
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= lp and plr.Character then
                    freezeCharacterAnimations(plr.Character, true)
                end
            end
        end)
    end

    local OTHER_PLOT_VISUAL_SUBS = {
        Sections = true,
        Booth = true,
        Plinths = true,
        ShopSign = true,
        Decorations = true,
        DECORATIONS = true,
        Props = true,
    }
    local MAP_DECOR_FOLDERS = {
        DECORATIONS = true,
        Decorations = true,
        Props = true,
        Trees = true,
        Foliage = true,
        Clouds = true,
    }
    local MAP_SKIP_FOLDERS = {
        INTERACT = true,
        PERSISTENT = true,
        SPAWNS = true,
    }
    local prunedPlotShells = {}
    local frozenNpcModels = {}
    local prunedDecorFolders = {}
    local clientPlotModRef = nil

    local function resolveLocalPlotModel()
        if not isPs99Game() then return nil end
        local okR, cp = pcall(function()
            if not clientPlotModRef or not clientPlotModRef.Parent then
                local lib = ReplicatedStorage:FindFirstChild("Library")
                local cli = lib and lib:FindFirstChild("Client")
                local pc = cli and cli:FindFirstChild("PlotCmds")
                local cpInst = (pc and pc:FindFirstChild("ClientPlot")) or (cli and cli:FindFirstChild("ClientPlot"))
                if cpInst and cpInst:IsA("ModuleScript") then
                    clientPlotModRef = cpInst
                end
            end
            if not clientPlotModRef then return nil end
            local okM, mod = safeRequire(clientPlotModRef, 3)
            return okM and mod or nil
        end)
        if not okR or type(cp) ~= "table" then return nil end
        local myModel = nil
        if type(cp.GetLocal) == "function" then
            for idx = 1, 2 do
                local plotType = (idx == 1) and "MysteryStore" or nil
                local okP, pObj = pcall(cp.GetLocal, plotType)
                if okP and type(pObj) == "table" and type(pObj.GetModel) == "function" then
                    local okM, mdl = pcall(pObj.GetModel, pObj)
                    if okM and typeof(mdl) == "Instance" and mdl.Parent then
                        myModel = mdl
                        break
                    end
                end
            end
        end
        if not myModel and type(cp.GetAll) == "function" then
            local okA, allPlots = pcall(cp.GetAll)
            if okA and type(allPlots) == "table" then
                for _, pObj in pairs(allPlots) do
                    if type(pObj) == "table" then
                        local own = pObj.Owner
                        if not own and type(pObj.GetOwner) == "function" then
                            local okO, ov = pcall(pObj.GetOwner, pObj)
                            if okO then own = ov end
                        end
                        if own == lp and type(pObj.GetModel) == "function" then
                            local okM, mdl = pcall(pObj.GetModel, pObj)
                            if okM and typeof(mdl) == "Instance" and mdl.Parent then
                                myModel = mdl
                                break
                            end
                        end
                    end
                end
            end
        end
        return myModel
    end

    local function pruneOneOtherPlot(plotModel, myPlot)
        if not plotModel or not plotModel.Parent or not myPlot or plotModel == myPlot then return end
        if prunedPlotShells[plotModel] then return end
        prunedPlotShells[plotModel] = true
        local destroyed = 0
        for _, sub in ipairs(plotModel:GetChildren()) do
            if not isCurrentRun() then break end
            if OTHER_PLOT_VISUAL_SUBS[sub.Name] then
                -- Clear visual children inside the sub-container, keeping the container shell so no script nil-indexes
                for _, item in ipairs(sub:GetChildren()) do
                    if not isCurrentRun() then break end
                    pcall(_destroyInst, item)
                    destroyed += 1
                    if destroyed % 500 == 0 then task.wait() end
                end
            end
        end
    end

    local function pruneOtherPlayerPlots()
        if not isPs99Game() then return end
        pcall(function()
            pruneDeadInstanceKeys(prunedPlotShells)
            local things = Workspace:FindFirstChild("__THINGS")
            local plots = things and things:FindFirstChild("Plots")
            if not plots then return end
            local myPlot = resolveLocalPlotModel()
            -- Strict safety gate: never prune any plot unless LocalPlayer's plot is positively identified
            if not myPlot then return end
            for _, pModel in ipairs(plots:GetChildren()) do
                if not isCurrentRun() then break end
                if pModel ~= myPlot then
                    pruneOneOtherPlot(pModel, myPlot)
                end
            end
        end)
    end

    local function freezeOneNpcCustomer(npc)
        if not npc or not npc.Parent or frozenNpcModels[npc] then return end
        frozenNpcModels[npc] = true
        freezeCharacterAnimations(npc, true)
    end

    local function pruneNpcCustomers()
        pcall(function()
            pruneDeadInstanceKeys(frozenNpcModels)
            local cust = Workspace:FindFirstChild("__MysteryStoreCustomers")
            if not cust then return end
            for idx, npc in ipairs(cust:GetChildren()) do
                if not isCurrentRun() then break end
                freezeOneNpcCustomer(npc)
                if idx % 10 == 0 then task.wait() end
            end
        end)
    end

    local function stripMapDecorFolders()
        if not isPs99Game() then return end
        pcall(function()
            pruneDeadInstanceKeys(prunedDecorFolders)
            local mapF = Workspace:FindFirstChild("Map")
            if not mapF then return end
            local destroyed = 0
            local function walkDecor(node, depth)
                if not node or not node.Parent or depth > 3 or not isCurrentRun() then return end
                if node:IsA("Folder") then
                    if MAP_SKIP_FOLDERS[node.Name] then return end
                    if MAP_DECOR_FOLDERS[node.Name] then
                        if prunedDecorFolders[node] then return end
                        prunedDecorFolders[node] = true
                        for _, item in ipairs(node:GetChildren()) do
                            pcall(_destroyInst, item)
                            destroyed += 1
                            if destroyed % 500 == 0 then task.wait() end
                        end
                        return
                    end
                end
                for _, ch in ipairs(node:GetChildren()) do
                    if ch:IsA("Folder") or ch:IsA("Model") then
                        walkDecor(ch, depth + 1)
                    end
                end
            end
            walkDecor(mapF, 0)
        end)
    end

    -- Hidden BindToRenderStep unbinding: getconnections(RenderStepped) cannot see BindToRenderStep callbacks
    -- (Poppercam occlusion raycasts in CameraModule, PS99 tile/variant animations, camera shakes, click trails).
    local VISUAL_RENDER_STEP_NAMES = {
        "ItemUI_TileAnimations",
        "ItemUI_VariantTileFX",
        "SpawnDoorLockShake",
        "ClickToMoveResizeTrail",
        "UpgradeFruitsSelectorMachine",
    }
    local CAMERA_RENDER_STEP_NAMES = {
        "cameraRenderUpdate",
        "RbxCameraRenderStep",
        "CameraController",
        "ControlScriptRenderstep",
        "Freecam",
        "RbxCharacterSounds",
    }
    local function unbindVisualRenderSteps()
        for _, bName in ipairs(VISUAL_RENDER_STEP_NAMES) do
            pcall(function() RunService:UnbindFromRenderStep(bName) end)
        end
        if DISABLE_3D_RENDER then
            for _, cName in ipairs(CAMERA_RENDER_STEP_NAMES) do
                pcall(function() RunService:UnbindFromRenderStep(cName) end)
            end
            pcall(function()
                local cam = Workspace.CurrentCamera
                if cam and cam.CameraType ~= Enum.CameraType.Scriptable then
                    if getgenv and getgenv().__ONECLICK_ORIG_CAM_TYPE == nil then
                        getgenv().__ONECLICK_ORIG_CAM_TYPE = cam.CameraType
                    end
                    cam.CameraType = Enum.CameraType.Scriptable
                end
            end)
        end
    end

    -- Disable non-critical CoreGui ScreenGuis that remain Enabled after SetCoreGuiEnabled(All, false)
    -- (never touches RobloxPromptGui for watchdog disconnect detection, RobloxGui, TopBarApp, or executor GUIs)
    local NON_CRITICAL_COREGUIS = {
        "ExperienceChat",
        "CaptureManager",
        "CaptureOverlay",
        "ScreenshotsCarousel",
        "MomentsCreationFlow",
        "ImmersiveBrandedAds",
        "RewardedVideoAdPlayer",
        "ShortcutBar",
        "PurchasePromptApp",
        "InExperienceInterventionApp",
        "SystemScrim",
        "SelfView",
        "FaceAnimatorGui",
        "PlayerList",
        "EmotesMenu",
        "_FullscreenTestGui",
        "_DeviceTestGui",
    }
    local ROBLOXGUI_HIDE_FRAMES = { "ControlFrame", "AvatarContextMenu", "ScreenshotHudFrame", "VehicleHudFrame" }
    local INSTANCE_FX_CLASSES = {
        ParticleEmitter = true, BillboardGui = true, SurfaceGui = true,
        Trail = true, Beam = true, PointLight = true, SpotLight = true, SurfaceLight = true,
    }
    local function sweepStreamedInstanceFx()
        -- Re-strip portal sparkles & billboards that StreamingEnabled / portal scripts re-enable after boot (<0.2ms on ~20 portal folders)
        pcall(function()
            local things = Workspace:FindFirstChild("__THINGS")
            local instF = things and things:FindFirstChild("Instances")
            if not instF then return end
            local n = 0
            local tInst = os.clock()
            for _, d in ipairs(instF:GetDescendants()) do
                if not isCurrentRun() then break end
                if INSTANCE_FX_CLASSES[d.ClassName] then
                    pcall(stripInstance, d, true)
                end
                n += 1
                if (n % 64) == 0 and (os.clock() - tInst) >= 0.002 then
                    task.wait()
                    tInst = os.clock()
                end
            end
        end)
    end
    local function muteNonCriticalCoreGuis()
        if not DISABLE_3D_RENDER then return end
        local disabledCG = (getgenv and getgenv().__ONECLICK_DISABLED_CGUIS) or nil
        if type(disabledCG) ~= "table" then
            disabledCG = {}
        else
            pruneDeadInstanceKeys(disabledCG)
        end
        if getgenv then getgenv().__ONECLICK_DISABLED_CGUIS = disabledCG end
        local hiddenRF = (getgenv and getgenv().__ONECLICK_HIDDEN_RGUI_FRAMES) or nil
        if type(hiddenRF) ~= "table" then
            hiddenRF = {}
        else
            pruneDeadInstanceKeys(hiddenRF)
        end
        if getgenv then getgenv().__ONECLICK_HIDDEN_RGUI_FRAMES = hiddenRF end
        pcall(function()
            for _, cgName in ipairs(NON_CRITICAL_COREGUIS) do
                local cg = CoreGuiSvc:FindFirstChild(cgName)
                if cg and cg:IsA("ScreenGui") then
                    if cg.Enabled then
                        pcall(function()
                            cg.Enabled = false
                            disabledCG[cg] = true
                        end)
                    end
                    if not strippedGuiRoots[cg] then
                        strippedGuiRoots[cg] = true
                        pcall(stripGuiSubtreeVisuals, cg, false)
                    end
                end
            end
            local rg = CoreGuiSvc:FindFirstChild("RobloxGui")
            if rg then
                for _, fName in ipairs(ROBLOXGUI_HIDE_FRAMES) do
                    local fr = rg:FindFirstChild(fName)
                    if fr and fr:IsA("GuiObject") then
                        if fr.Visible then
                            pcall(function()
                                fr.Visible = false
                                hiddenRF[fr] = true
                            end)
                        end
                        if not strippedGuiRoots[fr] then
                            strippedGuiRoots[fr] = true
                            pcall(stripGuiSubtreeVisuals, fr, false)
                        end
                    end
                end
            end
        end)
    end

    local function syncNo3dBackdrop()
        pcall(function()
            local pg = lp and (lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 2))
            if not pg then return end
            local existing = pg:FindFirstChild("OneClickNo3dBackdrop")
            if not DISABLE_3D_RENDER then
                if existing then pcall(function() existing:Destroy() end) end
                return
            end
            if existing and existing:IsA("ScreenGui") then
                if existing.DisplayOrder ~= -2147483648 then existing.DisplayOrder = -2147483648 end
                if not existing.IgnoreGuiInset then existing.IgnoreGuiInset = true end
                if existing.ResetOnSpawn then existing.ResetOnSpawn = false end
                if not existing.Enabled then existing.Enabled = true end
                if existing:FindFirstChild("Backdrop") then return end
                pcall(function() existing:Destroy() end)
            elseif existing then
                pcall(function() existing:Destroy() end)
            end
            local sg = Instance.new("ScreenGui")
            sg.Name = "OneClickNo3dBackdrop"
            sg.DisplayOrder = -2147483648
            sg.IgnoreGuiInset = true
            sg.ResetOnSpawn = false
            sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
            sg.Enabled = true
            local fr = Instance.new("Frame")
            fr.Name = "Backdrop"
            fr.Size = UDim2.fromScale(1, 1)
            fr.Position = UDim2.fromOffset(0, 0)
            fr.BorderSizePixel = 0
            fr.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
            fr.BackgroundTransparency = 0
            fr.Active = false
            fr.Selectable = false
            fr.Parent = sg
            sg.Parent = pg
        end)
    end

    local lastStreamFocusPos = nil
    local function syncStreamingFocus()
        if not DISABLE_3D_RENDER or not Workspace.StreamingEnabled then return end
        pcall(function()
            if lp.ReplicationFocus ~= nil then return end
            local ch = lp.Character
            local hrp = ch and (ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart)
            if not hrp or not hrp:IsA("BasePart") then return end
            local cam = Workspace.CurrentCamera
            if not cam then return end
            local pos = hrp.Position
            if lastStreamFocusPos and (pos - lastStreamFocusPos).Magnitude <= 24 and (pos - cam.Focus.Position).Magnitude <= 24 then
                return
            end
            lastStreamFocusPos = pos
            local cf = CFrame.new(pos)
            cam.Focus = cf
            if cam.CameraType == Enum.CameraType.Scriptable then
                cam.CFrame = cf
            end
        end)
    end

    applyEngineCaps()
    stripLightingAndTerrain()
    mutePlayerGuiViewports()
    syncNo3dBackdrop()
    syncStreamingFocus()
    muteNonCriticalCoreGuis()
    unbindVisualRenderSteps()
    disableVisualLocalScripts()
    pruneVisualRenderLoops()
    muteVisualRemoteListeners(true)
    purgeGameDebris()
    muteOtherPlayers()
    task.spawn(function()
        if not isCurrentRun() then return end
        pruneOtherPlayerPlots()
        pruneNpcCustomers()
        stripMapDecorFolders()
        sweepStreamedInstanceFx()
    end)
    if lp.Character then
        freezeCharacterAnimations(lp.Character, false)
    end

    -- Initial filtered sweep (opt91): strict 2ms wall-clock frame budget so 50k+ part maps never stall at 6 FPS
    local function sweepSubtree(container, classSet, isRep)
        if not container or not container.Parent then return end
        local okD, desc = pcall(function() return container:GetDescendants() end)
        if not okD or not desc then return end
        local t0 = os.clock()
        for i, inst in ipairs(desc) do
            if not isCurrentRun() then break end
            if classSet[inst.ClassName] then
                pcall(stripInstance, inst, isRep)
            end
            if (i % 48) == 0 and (os.clock() - t0) >= 0.002 then
                task.wait()
                t0 = os.clock()
            end
        end
    end
    for _, entry in ipairs({{Workspace, STRIP_INITIAL_CLASSES, false}, {ReplicatedStorage, STRIP_REP_CLASSES, true}}) do
        sweepSubtree(entry[1], entry[2], entry[3])
    end

    if getgenv and getgenv().__ONECLICK_HEADLESS_CONN then
        pcall(function() getgenv().__ONECLICK_HEADLESS_CONN:Disconnect() end)
    end
    if getgenv and getgenv().__ONECLICK_HEADLESS_REP_CONN then
        pcall(function() getgenv().__ONECLICK_HEADLESS_REP_CONN:Disconnect() end)
    end
    if getgenv and getgenv().__ONECLICK_HEADLESS_EXTRA_CONNS then
        for _, ec in ipairs(getgenv().__ONECLICK_HEADLESS_EXTRA_CONNS) do
            pcall(function() ec:Disconnect() end)
        end
    end
    if getgenv and type(getgenv().__ONECLICK_HEADLESS_PLAYER_CONNS) == "table" then
        for _, pc in pairs(getgenv().__ONECLICK_HEADLESS_PLAYER_CONNS) do
            pcall(function() pc:Disconnect() end)
        end
    end
    local extraConns = {}
    local playerConns = {}
    local stripQueueDropped = 0
    local conn
    do
    -- Bounded time-budgeted DescendantAdded queue: prevents frame spikes during zone loads & breakable waves
    local STRIP_QUEUE_MAX = 6144
    local STRIP_FRAME_MAX = 160
    local STRIP_FRAME_BUDGET = 0.0025
    -- Priority queue guard: yield low-priority plain geometry above 45% occupancy so high-value FX/Audio/Billboard/Mesh never drop
    local STRIP_LOW_PRIO = {
        Part = true, WedgePart = true, CornerWedgePart = true, TrussPart = true, UnionOperation = true,
    }
    local STRIP_LOW_PRIO_CAP = math.floor(STRIP_QUEUE_MAX * 0.45)
    local PREFILTER_CHECKS = {
        ParticleEmitter = function(inst) return (not inst.Enabled) and inst.Rate == 0 and inst.Texture == "" end,
        Decal = function(inst) return inst.Transparency == 1 and inst.Texture == "" end,
        Texture = function(inst) return inst.Transparency == 1 and inst.Texture == "" end,
        MeshPart = function(inst) return (not inst.CastShadow) and inst.Material == Enum.Material.SmoothPlastic and inst.TextureID == "" end,
        Sound = function(inst) return inst.Volume == 0 and not inst.Looped end,
    }
    local stripQueue = {}
    local stripQueued = {}
    local stripQHead = 1
    local stripQTail = 0
    local stripDraining = false
    local lastDropSweptAt = 0
    local lastDropSweptVal = 0
    local dropCatchupScheduled = false
    local function scheduleDropCatchup()
        if dropCatchupScheduled then return end
        local nowC = os.clock()
        if (nowC - lastDropSweptAt) < 45 then return end
        dropCatchupScheduled = true
        task.delay(4.0, function()
            dropCatchupScheduled = false
            if not isCurrentRun() then return end
            if (stripQueueDropped - lastDropSweptVal) < 200 then return end
            lastDropSweptAt = os.clock()
            lastDropSweptVal = stripQueueDropped
            local targetRoot = Workspace:FindFirstChild("__THINGS") or Workspace
            sweepSubtree(targetRoot, STRIP_FAST_CLASSES, true)
        end)
    end
    local function drainStripQueue()
        local okDrain = pcall(function()
            while isCurrentRun() and stripQHead <= stripQTail do
                local tStart = os.clock()
                local count = 0
                while isCurrentRun() and stripQHead <= stripQTail and count < STRIP_FRAME_MAX do
                    local inst = stripQueue[stripQHead]
                    stripQueue[stripQHead] = nil
                    stripQHead += 1
                    if inst then
                        stripQueued[inst] = nil
                        if inst.Parent then
                            local cls = inst.ClassName
                            local skipUi = false
                            if UI_SKIP_ANCESTOR[cls] then
                                local bb = inst:FindFirstAncestorOfClass("BillboardGui") or inst:FindFirstAncestorOfClass("SurfaceGui")
                                if bb and bb.Enabled == false then
                                    skipUi = true
                                end
                            end
                            if not skipUi then
                                pcall(stripInstance, inst, true)
                            end
                        end
                    end
                    count += 1
                    if (count % 16) == 0 and (os.clock() - tStart) >= STRIP_FRAME_BUDGET then
                        break
                    end
                end
                if stripQHead <= stripQTail and isCurrentRun() then
                    task.wait()
                end
            end
        end)
        if not isCurrentRun() or stripQHead > stripQTail then
            if table.clear then
                table.clear(stripQueue)
                table.clear(stripQueued)
            else
                stripQueue = {}
                stripQueued = {}
            end
            stripQHead = 1
            stripQTail = 0
        end
        stripDraining = false
        if okDrain and isCurrentRun() and stripQHead <= stripQTail then
            stripDraining = true
            task.defer(drainStripQueue)
        end
    end
    conn = Workspace.DescendantAdded:Connect(function(inst)
        local cls = inst.ClassName
        if not STRIP_FAST_CLASSES[cls] then return end
        if not isCurrentRun() then return end
        if stripQueued[inst] then return end
        local preChk = PREFILTER_CHECKS[cls]
        if preChk then
            local okPre, alreadyDone = pcall(preChk, inst)
            if okPre and alreadyDone then return end
        end
        local qLen = stripQTail - stripQHead + 1
        if STRIP_LOW_PRIO[cls] and qLen >= STRIP_LOW_PRIO_CAP then
            return
        end
        if qLen >= STRIP_QUEUE_MAX then
            stripQueueDropped += 1
            if (stripQueueDropped - lastDropSweptVal) >= 200 then
                scheduleDropCatchup()
            end
            return
        end
        stripQueued[inst] = true
        stripQTail += 1
        stripQueue[stripQTail] = inst
        if not stripDraining then
            stripDraining = true
            task.defer(drainStripQueue)
        end
    end)
    end
    local repConn = ReplicatedStorage.DescendantAdded:Connect(function(inst)
        if not STRIP_REP_CLASSES[inst.ClassName] then return end
        if not isCurrentRun() then return end
        pcall(stripInstance, inst, true)
    end)
    -- Dynamic Lighting & SoundService hooks: catch event skyboxes, post-fx & sounds spawned after initial load
    pcall(function()
        table.insert(extraConns, Lighting.ChildAdded:Connect(function(ch)
            if not isCurrentRun() then return end
            task.defer(function()
                if isCurrentRun() and ch and ch.Parent then
                    stripLightingChild(ch)
                end
            end)
        end))
    end)
    pcall(function()
        local ter = Workspace:FindFirstChildOfClass("Terrain")
        if ter then
            table.insert(extraConns, ter.ChildAdded:Connect(function(ch)
                if not isCurrentRun() then return end
                if ch and ch:IsA("Clouds") then
                    task.defer(function()
                        if isCurrentRun() and ch.Parent then
                            stripLightingChild(ch)
                        end
                    end)
                end
            end))
        end
    end)
    pcall(function()
        table.insert(extraConns, SoundService.DescendantAdded:Connect(function(ch)
            if not isCurrentRun() then return end
            if ch:IsA("Sound") then
                pcall(stripSound, ch)
            elseif ch:IsA("SoundGroup") then
                pcall(function() ch.Volume = 0 end)
            elseif ch.ClassName == "AudioPlayer" then
                pcall(stripAudioPlayer, ch)
            elseif ch.ClassName == "AudioFader" then
                pcall(stripAudioFader, ch)
            elseif ch.ClassName == "AudioDeviceInput" then
                pcall(stripAudioDeviceInput, ch)
            elseif ch:IsA("SoundEffect") then
                pcall(_disableEnabled, ch)
            elseif ch.ClassName:sub(1, 5) == "Audio" then
                pcall(stripAudioDsp, ch)
            end
        end))
    end)
    pcall(function()
        local ms = game:GetService("MaterialService")
        if ms then
            table.insert(extraConns, ms.DescendantAdded:Connect(function(ch)
                if not isCurrentRun() then return end
                if ch and ch:IsA("MaterialVariant") then
                    task.defer(function()
                        if isCurrentRun() and ch.Parent then
                            stripMaterialVariant(ch)
                        end
                    end)
                end
            end))
        end
    end)
    -- Pure event-driven muting for newly joined players & newly added ScreenGuis (avoids periodic GetDescendants swap wakeups)
    local function hookPlayer(plr)
        if not plr or playerConns[plr] then return end
        local cCh = plr.CharacterAdded:Connect(function(ch)
            task.defer(function()
                task.wait(0.25)
                if isCurrentRun() then
                    freezeCharacterAnimations(ch, plr ~= lp)
                    if plr == lp then
                        lastStreamFocusPos = nil
                        syncStreamingFocus()
                    end
                end
                if plr ~= lp then
                    -- Accessories/clothing stream in after CharacterAdded: second strip pass once appearance settles
                    task.wait(3.5)
                    if isCurrentRun() and ch.Parent then
                        freezeCharacterAnimations(ch, true)
                    end
                end
            end)
        end)
        playerConns[plr] = cCh
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        hookPlayer(plr)
    end
    table.insert(extraConns, Players.PlayerAdded:Connect(hookPlayer))
    -- Prune per-player & dead animator connections when players leave (keeps long sessions from accumulating dead listeners)
    table.insert(extraConns, Players.PlayerRemoving:Connect(function(plr)
        local pc = playerConns[plr]
        if pc then
            pcall(function() pc:Disconnect() end)
            playerConns[plr] = nil
        end
        for anim, ac in pairs(animConns) do
            if not anim or not anim.Parent or not anim:IsDescendantOf(game) then
                pcall(function() ac:Disconnect() end)
                animConns[anim] = nil
            end
        end
    end))
    -- Event-driven hooks for other-player plots and MysteryStore NPC customers (re-attaches if folders spawn late after teleport)
    pcall(function()
        local watchedPlotsF, watchedCustF, watchedThingsF = nil, nil, nil
        local function attachPlotsWatcher(plotsF)
            if not plotsF or watchedPlotsF == plotsF then return end
            watchedPlotsF = plotsF
            table.insert(extraConns, plotsF.ChildAdded:Connect(function(pModel)
                if not isCurrentRun() then return end
                task.delay(1.5, function()
                    if not isCurrentRun() or not pModel or not pModel.Parent then return end
                    local myPlot = resolveLocalPlotModel()
                    if myPlot and pModel ~= myPlot then
                        pruneOneOtherPlot(pModel, myPlot)
                    end
                end)
            end))
            task.defer(pruneOtherPlayerPlots)
        end
        local function attachCustWatcher(custF)
            if not custF or watchedCustF == custF then return end
            watchedCustF = custF
            table.insert(extraConns, custF.ChildAdded:Connect(function(npc)
                if not isCurrentRun() then return end
                task.defer(function()
                    task.wait(0.2)
                    if isCurrentRun() and npc and npc.Parent then
                        freezeOneNpcCustomer(npc)
                    end
                end)
            end))
            task.defer(pruneNpcCustomers)
        end
        local function attachThingsWatcher(thingsF)
            if not thingsF or watchedThingsF == thingsF then return end
            watchedThingsF = thingsF
            attachPlotsWatcher(thingsF:FindFirstChild("Plots"))
            table.insert(extraConns, thingsF.ChildAdded:Connect(function(ch)
                if not isCurrentRun() then return end
                if ch and ch.Name == "Plots" then
                    attachPlotsWatcher(ch)
                end
            end))
        end
        attachThingsWatcher(Workspace:FindFirstChild("__THINGS"))
        attachCustWatcher(Workspace:FindFirstChild("__MysteryStoreCustomers"))
        table.insert(extraConns, Workspace.ChildAdded:Connect(function(ch)
            if not isCurrentRun() or not ch then return end
            if ch.Name == "__MysteryStoreCustomers" then
                attachCustWatcher(ch)
            elseif ch.Name == "__THINGS" then
                attachThingsWatcher(ch)
            end
        end))
    end)
    pcall(function()
        table.insert(extraConns, lp.OnTeleport:Connect(function(tpState)
            if tpState == Enum.TeleportState.Started or tpState == Enum.TeleportState.InProgress then
                fpsBoostUntil = os.clock() + 45
                enforceFpsGovernor()
                if DISABLE_3D_RENDER then
                    pcall(function() RunService:Set3dRenderingEnabled(false) end)
                end
            end
        end))
    end)
    -- Universal zero-idle-CPU Anti-AFK (prevents Error 278 20-min idle kicks on all games/scripts)
    pcall(function()
        local vu = game:GetService("VirtualUser")
        if vu then
            table.insert(extraConns, lp.Idled:Connect(function()
                if not isCurrentRun() then return end
                pcall(function()
                    vu:CaptureController()
                    vu:ClickButton2(Vector2.zero)
                end)
            end))
        end
    end)
    -- Streaming/network GameplayPaused recovery boost: lift to full TARGET_FPS_CAP & re-lock RakNet FFlags to clear pause fast
    pcall(function()
        table.insert(extraConns, lp:GetPropertyChangedSignal("GameplayPaused"):Connect(function()
            if not isCurrentRun() then return end
            if lp.GameplayPaused then
                local boostTo = os.clock() + 30
                if fpsBoostUntil < boostTo then
                    fpsBoostUntil = boostTo
                end
                enforceFpsGovernor()
                reapplyDynamicFastFlags()
            end
        end))
    end)
    pcall(function()
        if DISABLE_3D_RENDER then
            table.insert(extraConns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
                if not isCurrentRun() then return end
                lastStreamFocusPos = nil
                task.defer(function()
                    if not isCurrentRun() then return end
                    local cam = Workspace.CurrentCamera
                    if cam and cam.CameraType ~= Enum.CameraType.Scriptable then
                        pcall(function() cam.CameraType = Enum.CameraType.Scriptable end)
                    end
                    syncStreamingFocus()
                end)
            end))
        end
    end)
    pcall(function()
        local pg = lp:FindFirstChildOfClass("PlayerGui")
        if pg and DISABLE_3D_RENDER then
            table.insert(extraConns, pg.ChildAdded:Connect(function(sg)
                if isCurrentRun() and sg:IsA("ScreenGui") and not isProtectedGui(sg) then
                    pcall(function()
                        if sg.Enabled then
                            sg.Enabled = false
                            if getgenv and type(getgenv().__ONECLICK_DISABLED_GUIS) == "table" then
                                getgenv().__ONECLICK_DISABLED_GUIS[sg] = true
                            end
                        end
                    end)
                    if not strippedGuiRoots[sg] then
                        strippedGuiRoots[sg] = true
                        task.defer(function()
                            if isCurrentRun() and sg.Parent then
                                pcall(stripGuiSubtreeVisuals, sg, false)
                            end
                        end)
                    end
                end
            end))
        end
    end)
    -- Event-driven late Event/Zone transition pruning (zero polling)
    pcall(function()
        local lastZonePrune = 0
        local thingsF = Workspace:FindFirstChild("__THINGS")
        local icF = thingsF and thingsF:FindFirstChild("__INSTANCE_CONTAINER")
        local act = icF and icF:FindFirstChild("Active")
        if act then
            table.insert(extraConns, act.ChildAdded:Connect(function(zone)
                if not isCurrentRun() then return end
                local nowZ = os.clock()
                if (nowZ - lastZonePrune) < 5 then return end
                lastZonePrune = nowZ
                task.delay(1.5, function()
                    if not isCurrentRun() then return end
                    pcall(purgeGameDebris)
                    pcall(pruneOtherPlayerPlots)
                    pcall(pruneNpcCustomers)
                    pcall(stripMapDecorFolders)
                    pcall(sweepStreamedInstanceFx)
                    pcall(sweepSubtree, zone, STRIP_INITIAL_CLASSES, false)
                    pcall(mutePlayerGuiViewports, false)
                    pcall(syncNo3dBackdrop)
                    pcall(syncStreamingFocus)
                    pcall(muteNonCriticalCoreGuis)
                    pcall(unbindVisualRenderSteps)
                    pcall(disableVisualLocalScripts)
                    pcall(pruneVisualRenderLoops)
                    pcall(muteVisualRemoteListeners, true)
                end)
            end))
        end
    end)
    if getgenv then
        getgenv().__ONECLICK_HEADLESS_CONN = conn
        getgenv().__ONECLICK_HEADLESS_REP_CONN = repConn
        getgenv().__ONECLICK_HEADLESS_EXTRA_CONNS = extraConns
        getgenv().__ONECLICK_HEADLESS_PLAYER_CONNS = playerConns
    end

    -- Settle late-init visual loops before /dev/memcg compaction (Roblox Luau only exposes collectgarbage("count"); no manual GC tuning)
    task.wait(1.5)
    applyFastFlags()
    applyEngineCaps()
    disableVisualLocalScripts()
    pruneVisualRenderLoops()
    muteVisualRemoteListeners(true)
    muteVisualWorldFxModules()

    local memAfterMb = 0
    local placeMemMb = 0
    pcall(function()
        memAfterMb = math.floor(Stats:GetTotalMemoryUsageMb())
        local ps = Stats:FindFirstChild("PerformanceStats")
        local memNode = ps and ps:FindFirstChild("Memory")
        local pmNode = memNode and memNode:FindFirstChild("PlaceMemory")
        if pmNode then
            placeMemMb = math.floor(pmNode:GetValue() * 10) / 10
        end
    end)

    if getgenv then
        getgenv().__ONECLICK_HEADLESS_DONE = true
    end
    pcall(function()
        if writefile then
            local uid = tostring(lp.UserId)
            local rootDir = "oc_bridge"
            local acctDir = rootDir .. "/" .. uid
            if makefolder then
                if not (isfolder and isfolder(rootDir)) then pcall(makefolder, rootDir) end
                if not (isfolder and isfolder(acctDir)) then pcall(makefolder, acctDir) end
            end
            local HttpService = game:GetService("HttpService")
            writefile(acctDir .. "/headless_ready.json", HttpService:JSONEncode({
                user_id = uid,
                username = lp.Name,
                place_id = game.PlaceId,
                job_id = game.JobId,
                headless = true,
                no_3d = DISABLE_3D_RENDER,
                fps_cap = TARGET_FPS_CAP,
                rbx_mem_before_mb = memBeforeMb,
                rbx_mem_mb = memAfterMb,
                place_mem_mb = placeMemMb,
                ts = os.time(),
            }))
        end
    end)

    local lastOptiWriteTs = 0
    local lastOptiTotalMb = -1
    local lastPingBoostAt = 0
    local pingBoostCount = 0
    local function readPerfMemMb(memNode, name)
        if not memNode then return 0 end
        local ch = memNode:FindFirstChild(name)
        if not ch then return 0 end
        local okV, v = pcall(function() return ch:GetValue() end)
        if okV and type(v) == "number" then
            return math.floor(v + 0.5)
        end
        return 0
    end
    local function readTagMb(tag)
        local okT, v = pcall(function() return Stats:GetMemoryUsageMbForTag(tag) end)
        if okT and type(v) == "number" then
            return math.floor(v + 0.5)
        end
        return 0
    end
    local smartStreamActive = false
    local function applySmartStreamingRelief()
        if not DISABLE_3D_RENDER or not Workspace.StreamingEnabled then return end
        local baseTgt = 192
        if baseTgt <= 160 then return end
        local totMb = 0
        pcall(function() totMb = math.floor(Stats:GetTotalMemoryUsageMb() + 0.5) end)
        local bpMb = readTagMb(Enum.DeveloperMemoryTag.BaseParts)
        if (totMb >= 1000 or bpMb >= 140) and not smartStreamActive then
            smartStreamActive = true
            pcall(function()
                Workspace.StreamingMinRadius = 64
                Workspace.StreamingTargetRadius = 160
            end)
            if sethiddenproperty then
                pcall(sethiddenproperty, Workspace, "StreamingMinRadius", 64)
                pcall(sethiddenproperty, Workspace, "StreamingTargetRadius", 160)
            end
        elseif smartStreamActive and totMb > 0 and totMb < 820 and (bpMb == 0 or bpMb < 100) then
            smartStreamActive = false
            local baseMin = 96
            pcall(function()
                Workspace.StreamingMinRadius = baseMin
                Workspace.StreamingTargetRadius = baseTgt
            end)
            if sethiddenproperty then
                pcall(sethiddenproperty, Workspace, "StreamingMinRadius", baseMin)
                pcall(sethiddenproperty, Workspace, "StreamingTargetRadius", baseTgt)
            end
        end
    end
    local function writeOptiState(force)
        if not writefile then return end
        local nowS = os.time()
        local totMb = 0
        pcall(function() totMb = math.floor(Stats:GetTotalMemoryUsageMb() + 0.5) end)
        if not force and lastOptiTotalMb >= 0 and math.abs(totMb - lastOptiTotalMb) < 24 and (nowS - lastOptiWriteTs) < 180 then
            return
        end
        lastOptiWriteTs = nowS
        lastOptiTotalMb = totMb
        pcall(function()
            local uid = tostring(lp.UserId)
            local rootDir = "oc_bridge"
            local acctDir = rootDir .. "/" .. uid
            if makefolder then
                if not (isfolder and isfolder(rootDir)) then pcall(makefolder, rootDir) end
                if not (isfolder and isfolder(acctDir)) then pcall(makefolder, acctDir) end
            end
            local ps = Stats:FindFirstChild("PerformanceStats")
            local memNode = ps and ps:FindFirstChild("Memory")
            local gcMb = 0
            pcall(function()
                local kb = collectgarbage("count")
                if type(kb) == "number" then
                    gcMb = math.floor((kb / 1024) * 10 + 0.5) / 10
                end
            end)
            local HttpService = game:GetService("HttpService")
            local rawLuaMb = readTagMb(Enum.DeveloperMemoryTag.LuaHeap)
            local pscrMb = readPerfMemMb(memNode, "PlaceScriptMemory")
            -- opt91 + opt125: Fall back to PlaceScriptMemory / Lua GC heap when IXP zeroes DeveloperMemoryTag
            local luaMb = (type(rawLuaMb) == "number" and rawLuaMb > 0) and rawLuaMb or math.max(pscrMb or 0, gcMb or 0)
            if setfflag and type(luaMb) == "number" and luaMb > 0 then
                if luaMb >= 65 then
                    pcall(setfflag, "LuauGcGoal", "118")
                elseif luaMb < 45 then
                    pcall(setfflag, "LuauGcGoal", "105")
                end
            end
            local intMb = readTagMb(Enum.DeveloperMemoryTag.Internal)
            local bpMb = readTagMb(Enum.DeveloperMemoryTag.BaseParts)
            local guiMb = readTagMb(Enum.DeveloperMemoryTag.Gui)
            local instMb = readTagMb(Enum.DeveloperMemoryTag.Instances)
            local sigMb = readTagMb(Enum.DeveloperMemoryTag.Signals)
            local animMb = readTagMb(Enum.DeveloperMemoryTag.Animation)
            local sndMb = readTagMb(Enum.DeveloperMemoryTag.Sounds)
            local texMb = readTagMb(Enum.DeveloperMemoryTag.GraphicsTexture)
            local meshMb = readTagMb(Enum.DeveloperMemoryTag.GraphicsMeshParts)
            local gpartMb = readTagMb(Enum.DeveloperMemoryTag.GraphicsParts)
            local physMb = readTagMb(Enum.DeveloperMemoryTag.PhysicsParts)
            local scrMb = readTagMb(Enum.DeveloperMemoryTag.Script)
            local topName, topVal = "", 0
            for _, kv in ipairs({
                {"lua", rawLuaMb}, {"scr", scrMb}, {"sig", sigMb}, {"inst", instMb},
                {"bp", bpMb}, {"gui", guiMb}, {"tex", texMb}, {"mesh", meshMb},
                {"gpart", gpartMb}, {"phys", physMb}, {"anim", animMb}, {"snd", sndMb},
            }) do
                if type(kv[2]) == "number" and kv[2] > topVal then
                    topName, topVal = kv[1], kv[2]
                end
            end
            local tagsOk = (intMb + rawLuaMb + bpMb + guiMb + instMb + scrMb) > 0
            local topCat = (topVal > 0) and (topName .. ":" .. tostring(math.floor(topVal + 0.5))) or ""
            writefile(acctDir .. "/opti_state.json", HttpService:JSONEncode({
                ts = nowS,
                job_id = game.JobId,
                fps_cap = currentFpsCap(),
                total_mb = totMb,
                core_mb = readPerfMemMb(memNode, "CoreMemory"),
                place_mb = readPerfMemMb(memNode, "PlaceMemory"),
                pscr_mb = pscrMb,
                cscr_mb = readPerfMemMb(memNode, "CoreScriptMemory"),
                untrk_mb = readPerfMemMb(memNode, "UntrackedMemory"),
                int_mb = intMb,
                lua_mb = rawLuaMb,
                bp_mb = bpMb,
                gui_mb = guiMb,
                inst_mb = instMb,
                sig_mb = sigMb,
                anim_mb = animMb,
                snd_mb = sndMb,
                tex_mb = texMb,
                mesh_mb = meshMb,
                gpart_mb = gpartMb,
                phys_mb = physMb,
                scr_mb = scrMb,
                tags_ok = tagsOk and 1 or 0,
                top_cat = topCat,
                gc_mb = gcMb,
                dis_rs = visualLoopsDisabled,
                q_dropped = stripQueueDropped,
                ping_boosts = pingBoostCount,
                s_rel = smartStreamActive and 1 or 0,
                sig = HEADLESS_CFG_SIG,
            }))
        end)
    end
    writeOptiState(true)

    -- Delayed 2nd pass (~25s post-load): catches late-bound visual RenderStepped/Heartbeat/Network listeners, BindToRenderStep, plots, NPCs & late-enabled GUIs
    task.delay(25, function()
        if not isCurrentRun() then
            return
        end
        pruneOtherPlayerPlots()
        pruneNpcCustomers()
        stripMapDecorFolders()
        sweepStreamedInstanceFx()
        mutePlayerGuiViewports(false)
        syncNo3dBackdrop()
        syncStreamingFocus()
        muteNonCriticalCoreGuis()
        unbindVisualRenderSteps()
        disableVisualLocalScripts()
        pruneVisualRenderLoops()
        muteVisualRemoteListeners(true)
        muteVisualWorldFxModules()
        reapplyDynamicFastFlags()
        -- Early settle: wait >=90s post-boot (and __LOADED==true on PS99) so heavy farm/Luarmor scripts finish setup cleanly
        if lp and lp.Character and (not isPs99Game() or lp:GetAttribute("__LOADED") == true) then
            local settleAt = os.clock() + 15
            local minBootFloor = GOVERNOR_BOOT_CLOCK + 90
            if settleAt < minBootFloor then
                settleAt = minBootFloor
            end
            if fpsBoostUntil > settleAt then
                fpsBoostUntil = settleAt
            end
        end
        pcall(writeOptiState, true)
    end)

    -- Zero-Wakeup lightweight keepalive: enforces FPS/3D lock, prunes dead refs & reports compact memory buckets ~every 60s
    local function pruneAllDeadRefs()
        pruneDeadInstanceKeys(clutterHidden)
        pruneDeadInstanceKeys(prunedPlotShells)
        pruneDeadInstanceKeys(frozenNpcModels)
        pruneDeadInstanceKeys(prunedDecorFolders)
        pruneDeadInstanceKeys(scriptVerdictCache)
        pruneDeadInstanceKeys(strippedGuiRoots)
        for anim, ac in pairs(animConns) do
            if not anim or not anim.Parent or not anim:IsDescendantOf(game) then
                pcall(function() ac:Disconnect() end)
                animConns[anim] = nil
            end
        end
        if type(fxRemoteCache) == "table" and #fxRemoteCache > 0 then
            local keptFx = {}
            for _, entry in ipairs(fxRemoteCache) do
                if entry and entry[1] and entry[1].Parent then
                    keptFx[#keptFx + 1] = entry
                end
            end
            fxRemoteCache = keptFx
        end
        if getgenv then
            local g = getgenv()
            for _, tk in ipairs({ "__ONECLICK_DISABLED_GUIS", "__ONECLICK_DISABLED_CGUIS", "__ONECLICK_HIDDEN_RGUI_FRAMES", "__ONECLICK_MUTED_WORLDFX" }) do
                if type(g[tk]) == "table" then
                    pruneDeadInstanceKeys(g[tk])
                end
            end
            if type(g.__ONECLICK_HEADLESS_FX_STUBS) == "table" then
                for oldInst, oldStub in pairs(g.__ONECLICK_HEADLESS_FX_STUBS) do
                    if not oldInst or not oldInst.Parent then
                        pcall(function() oldStub:Disconnect() end)
                        g.__ONECLICK_HEADLESS_FX_STUBS[oldInst] = nil
                    end
                end
            end
            if type(g.__ONECLICK_DISABLED_SCRIPTS) == "table" and #g.__ONECLICK_DISABLED_SCRIPTS > 0 then
                local keptS = {}
                for _, s in ipairs(g.__ONECLICK_DISABLED_SCRIPTS) do
                    if s and s.Parent then
                        keptS[#keptS + 1] = s
                    end
                end
                g.__ONECLICK_DISABLED_SCRIPTS = keptS
            end
        end
    end
    local lastHighMemFlush = 0
    local lastGpuGcPulse = 0
    local bootClock = os.clock()
    local function maybePulseGpuGeomGc(nowC)
        -- opt118a: Live-proven (-56.5MB render/gpu_geom_mgr in 3s on PS99 World 2) gated GPU DeviceCache GC pulse.
        -- Only runs when DISABLE_3D_RENDER is true and CoreMemory >= 260MB (every 600s; capped at 0.8s; backdrop stays active).
        if not DISABLE_3D_RENDER or (nowC - bootClock) < 180 or (nowC - lastGpuGcPulse) < 600 then return end
        local coreMb = 0
        pcall(function()
            local ps = Stats:FindFirstChild("PerformanceStats")
            local mn = ps and ps:FindFirstChild("Memory")
            local cm = mn and mn:FindFirstChild("CoreMemory")
            if cm then coreMb = cm:GetValue() end
        end)
        if coreMb < 260 then return end
        lastGpuGcPulse = nowC
        pcall(function()
            syncNo3dBackdrop()
            RunService:Set3dRenderingEnabled(true)
            local tEnd = os.clock() + 0.8
            for _ = 1, 5 do
                if not isCurrentRun() or os.clock() >= tEnd then break end
                RunService.RenderStepped:Wait()
            end
        end)
        pcall(function() RunService:Set3dRenderingEnabled(false) end)
    end
    local function checkHighMemGuard()
        if not DISABLE_3D_RENDER then return end
        local nowC = os.clock()
        if (nowC - bootClock) < 120 or (nowC - lastHighMemFlush) < 180 then return end
        local gp = false
        pcall(function() gp = (lp and lp.GameplayPaused == true) end)
        if gp then return end
        pcall(applySmartStreamingRelief)
        pcall(maybePulseGpuGeomGc, nowC)
        local totMb = 0
        pcall(function() totMb = Stats:GetTotalMemoryUsageMb() end)
        if totMb >= 1100 then
            lastHighMemFlush = nowC
            pcall(purgeGameDebris)
            pcall(sweepStreamedInstanceFx)
            pcall(mutePlayerGuiViewports, false, true)
            pcall(pruneAllDeadRefs)
        end
    end
    local pingSpikeStreak = 0
    local function checkPingBurstBoost()
        -- Closed-loop anti-277 & frametime-spike governor (opt91 + opt132): require 2 consecutive spike samples
        -- (or severe >=1.2s ping / >=600ms Heartbeat stall) before lifting to TARGET_FPS_CAP for 20s (60s cooldown),
        -- preventing single-tick micro-glitches from firing unnecessary FPS bursts across 12-tab farms.
        if IDLE_FPS_CAP >= TARGET_FPS_CAP then return end
        local nowC = os.clock()
        if nowC < fpsBoostUntil or (nowC - lastPingBoostAt) < 60 then
            pingSpikeStreak = 0
            return
        end
        local okP, pSec = pcall(function() return lp and lp.GetNetworkPing and lp:GetNetworkPing() end)
        local pingSpike = (okP and type(pSec) == "number" and pSec >= 0.45 and pSec < 60)
        local severeSpike = (pingSpike and pSec >= 1.2)
        local frameSpike = false
        if not pingSpike then
            local okF, hbMs = pcall(function() return Stats.HeartbeatTimeMs end)
            if okF and type(hbMs) == "number" and hbMs >= 220 and hbMs < 30000 then
                frameSpike = true
                if hbMs >= 600 then
                    severeSpike = true
                end
            end
        end
        if pingSpike or frameSpike then
            pingSpikeStreak += 1
            if severeSpike or pingSpikeStreak >= 2 then
                pingSpikeStreak = 0
                lastPingBoostAt = nowC
                pingBoostCount += 1
                fpsBoostUntil = nowC + 20
                reapplyDynamicFastFlags()
            end
        else
            pingSpikeStreak = 0
        end
    end
    if DISABLE_3D_RENDER then
        task.spawn(function()
            while isCurrentRun() do
                task.wait(2.5)
                if not isCurrentRun() then break end
                syncStreamingFocus()
            end
        end)
    end
    -- opt132: Deterministic per-tab phase jitter (0..10.4s) spreads 10-15 tabs' 60s/180s sweeps across the clock so CPU never spikes in lockstep
    local tabPhaseJitter = ((lp and tonumber(lp.UserId) or 0) % 13) * 0.8
    local waitPlan = { 3.0, 6.0, 10.0, 15.0 + tabPhaseJitter }
    local planIdx = 0
    while true do
        if not isCurrentRun() then
            break
        end
        planIdx += 1
        task.wait(waitPlan[planIdx] or 15.0)
        if not isCurrentRun() then
            break
        end
        checkPingBurstBoost()
        enforceFpsGovernor()
        if DISABLE_3D_RENDER then
            pcall(function() RunService:Set3dRenderingEnabled(false) end)
            syncNo3dBackdrop()
            syncStreamingFocus()
        end
        if planIdx >= 4 then
            pcall(function()
                for _, dName in ipairs({"__DEBRIS", "Debris"}) do
                    local df = Workspace:FindFirstChild(dName)
                    if df then cleanTopDebrisFolder(df) end
                end
            end)
        end
        if planIdx > 4 and (planIdx % 4) == 0 then
            pcall(function()
                if DISABLE_3D_RENDER then
                    mutePlayerGuiViewports(true)
                    muteNonCriticalCoreGuis()
                end
                unbindVisualRenderSteps()
                pruneVisualRenderLoops()
                pruneAllDeadRefs()
                if (planIdx % 12) == 0 then
                    sweepStreamedInstanceFx()
                    pcall(purgePureScenery)
                end
                if DISABLE_3D_RENDER and (planIdx % 48) == 0 then
                    -- Long-soak ~12min GUI & Debris anti-creep: strip newly cloned dynamic Main/non-protected GUI textures & viewports
                    local gpNow = false
                    pcall(function() gpNow = (lp and lp.GameplayPaused == true) end)
                    if not gpNow then
                        mutePlayerGuiViewports(false, true)
                        purgeGameDebris()
                    end
                end
                checkHighMemGuard()
                if (planIdx % 20) == 0 then
                    -- Re-lock Dynamic FFlags (DFInt/DFFlag) that Roblox remote config periodically resets back to defaults
                    reapplyDynamicFastFlags()
                end
            end)
            pcall(writeOptiState, false)
        end
    end
end)
