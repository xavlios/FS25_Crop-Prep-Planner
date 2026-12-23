-- Entry point: loading, saving, key binding and passing changes to the server.
CropPrepPlanner = {}
CropPrepPlanner.dir = g_currentModDirectory
CropPrepPlanner.SAVE_FOLDER = "/FS25_CropPrepPlanner"
CropPrepPlanner.FILE_NAME = "/cropPrepPlanner.xml"

function CropPrepPlanner:loadMap()
    CropPrepPlannerStore.reset()

    local directory = g_currentMission.missionInfo.savegameDirectory
    if g_server ~= nil and directory ~= nil then
        local path = directory .. CropPrepPlanner.SAVE_FOLDER .. CropPrepPlanner.FILE_NAME
        if not fileExists(path) then
            path = directory .. CropPrepPlanner.FILE_NAME -- savegames from version 0.2 and older
        end
        CropPrepPlannerStore.load(path)
    end

    if g_dedicatedServer ~= nil then
        return -- nobody looks at the screen there, the server only keeps and shares the plans
    end

    g_gui:loadProfiles(CropPrepPlanner.dir .. "gui/guiProfiles.xml")
    CropPrepPlanner.settingsDialog = CropPrepPlannerSettingsDialog.new()
    g_gui:loadGui(CropPrepPlanner.dir .. "gui/CropPrepPlannerSettingsDialog.xml", "CropPrepPlannerSettingsDialog",
        CropPrepPlanner.settingsDialog)
    CropPrepPlanner.page = CropPrepPlannerPage.new()
    g_gui:loadGui(CropPrepPlanner.dir .. "gui/CropPrepPlannerPage.xml", CropPrepPlannerPage.NAME, CropPrepPlanner.page,
        true)
    CropPrepPlanner.page:setIngameMap(g_inGameMenu.baseIngameMap or g_currentMission.hud.ingameMap)
    CropPrepPlanner.addMenuPage(CropPrepPlanner.page)

    g_messageCenter:subscribe(MessageType.PLAYER_FARM_CHANGED, CropPrepPlanner.refreshViews, CropPrepPlanner)
end

function CropPrepPlanner:deleteMap()
    g_messageCenter:unsubscribeAll(CropPrepPlanner)
    CropPrepPlannerStore.reset()
end

-- Adds the page to the tabs of the game menu, right below the map.
function CropPrepPlanner.addMenuPage(page)
    local menu, paging, name = g_inGameMenu, g_inGameMenu.pagingElement, CropPrepPlannerPage.NAME

    local position = 1
    for i, element in ipairs(paging.elements) do
        if element == menu.pageMapOverview then
            position = i + 1
        end
    end

    -- the game appends new pages, so each of its lists has to be reordered
    local function moveToPosition(list, isPage)
        for i, entry in ipairs(list) do
            if isPage(entry) then
                table.insert(list, math.min(position, #list), table.remove(list, i))
                return
            end
        end
    end

    menu.controlIDs[name] = nil
    menu[name] = page
    paging:addElement(page)
    menu:exposeControlsAsFields(name)
    moveToPosition(paging.elements, function(entry) return entry == page end)
    moveToPosition(paging.pages, function(entry) return entry.element == page end)
    paging:updateAbsolutePosition()
    paging:updatePageMapping()

    menu:registerPage(page, nil, function() return true end)
    menu:addPageTab(page, CropPrepPlanner.dir .. "gui/menuIcon.dds", GuiUtils.getUVs({ 0, 0, 1024, 1024 }))
    moveToPosition(menu.pageFrames, function(entry) return entry == page end)
    menu:rebuildTabList()
end

function CropPrepPlanner.saveToSavegame(missionInfo)
    -- no farm state means the planner was never opened, so there is nothing to write
    if g_server ~= nil and missionInfo.isValid and missionInfo.savegameDirectory ~= nil
        and next(CropPrepPlannerStore.farms) ~= nil then
        local folder = missionInfo.savegameDirectory .. CropPrepPlanner.SAVE_FOLDER
        createFolder(folder)
        CropPrepPlannerStore.save(folder .. CropPrepPlanner.FILE_NAME)
    end
end

function CropPrepPlanner.getFarmId()
    local farm = g_farmManager:getFarmByUserId(g_currentMission.playerUserId)
    return farm ~= nil and farm.farmId or FarmManager.SPECTATOR_FARM_ID
end

-- Fields of the map as { id, text }, the farm's own fields first.
function CropPrepPlanner.getFields(farmId)
    local fields = {}
    for _, field in pairs(g_fieldManager:getFields()) do
        local isOwned = field.farmland ~= nil and g_farmlandManager:getFarmlandOwner(field.farmland.id) == farmId
        local details = g_i18n:formatArea(field:getAreaHa(), 2)
        if isOwned then
            details = details .. ", " .. g_i18n:getText("fp_owned")
        end
        table.insert(fields, {
            id = field:getId(),
            isOwned = isOwned,
            text = string.format(g_i18n:getText("fp_fieldName"), tostring(field:getName()), details)
        })
    end
    table.sort(fields, function(a, b)
        if a.isOwned ~= b.isOwned then
            return a.isOwned
        end
        return a.id < b.id
    end)
    return fields
end

-- Field on the land at this position, or nil.
function CropPrepPlanner.getFieldIdAt(x, z)
    local farmland = g_farmlandManager:getFarmlandAtWorldPosition(x, z)
    local field = farmland ~= nil and farmland:getField() or nil
    return field ~= nil and field:getId() or nil
end

-- Field the player stands or drives on, or nil.
function CropPrepPlanner.getFieldIdAtPlayer()
    if g_localPlayer == nil then
        return nil
    end
    local vehicle = g_localPlayer:getCurrentVehicle()
    local node = vehicle ~= nil and vehicle.rootNode or g_localPlayer.rootNode
    if node == nil then
        return nil
    end
    local x, _, z = getWorldTranslation(node)
    return CropPrepPlanner.getFieldIdAt(x, z)
end

-- Called by the page and the settings. Runs directly on the host, otherwise asks the server.
function CropPrepPlanner.request(action, fieldId, id, text)
    if CropPrepPlanner.getFarmId() == FarmManager.SPECTATOR_FARM_ID then
        return
    end
    if g_server ~= nil then
        CropPrepPlanner.applyOnServer(CropPrepPlanner.getFarmId(), action, fieldId, id, text)
    else
        g_client:getServerConnection():sendEvent(CropPrepPlannerActionEvent.new(action, fieldId, id, text))
    end
end

function CropPrepPlanner.applyOnServer(farmId, action, fieldId, id, text)
    if CropPrepPlannerStore.apply(farmId, action, fieldId, id, text) then
        g_server:broadcastEvent(CropPrepPlannerStateEvent.new(farmId))
        CropPrepPlanner.refreshViews()
    end
end

function CropPrepPlanner.refreshViews()
    for _, view in pairs({ CropPrepPlanner.page, CropPrepPlanner.settingsDialog }) do
        if view.isShown then
            view:refresh()
        end
    end
end

function CropPrepPlanner.open()
    if not g_gui:getIsGuiVisible() then
        g_gui:changeScreen(nil, InGameMenu)
        g_inGameMenu:goToPage(CropPrepPlanner.page)
    end
end

function CropPrepPlanner.registerInput(playerInput, superFunc, ...)
    superFunc(playerInput, ...)
    local _, eventId = g_inputBinding:registerActionEvent(InputAction.CROP_PREP_PLANNER_OPEN, CropPrepPlanner,
        CropPrepPlanner.open, false, true, false, true)
    g_inputBinding:setActionEventTextVisibility(eventId, false)
end

function CropPrepPlanner.sendInitialState(mission, connection)
    for farmId in pairs(CropPrepPlannerStore.farms) do
        connection:sendEvent(CropPrepPlannerStateEvent.new(farmId))
    end
end

FSCareerMissionInfo.saveToXMLFile = Utils.appendedFunction(FSCareerMissionInfo.saveToXMLFile,
    CropPrepPlanner.saveToSavegame)
FSBaseMission.sendInitialClientState = Utils.appendedFunction(FSBaseMission.sendInitialClientState,
    CropPrepPlanner.sendInitialState)
PlayerInputComponent.registerGlobalPlayerActionEvents = Utils.overwrittenFunction(
    PlayerInputComponent.registerGlobalPlayerActionEvents, CropPrepPlanner.registerInput)

addModEventListener(CropPrepPlanner)
