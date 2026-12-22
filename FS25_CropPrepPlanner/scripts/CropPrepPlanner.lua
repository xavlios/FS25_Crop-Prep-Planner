-- Entry point: loading, saving, key binding and passing changes to the server.
CropPrepPlanner = {}
CropPrepPlanner.dir = g_currentModDirectory
CropPrepPlanner.FILE_NAME = "cropPrepPlanner.xml"

function CropPrepPlanner:loadMap()
    CropPrepPlannerStore.reset()

    local directory = g_currentMission.missionInfo.savegameDirectory
    if g_server ~= nil and directory ~= nil then
        CropPrepPlannerStore.load(directory .. "/" .. CropPrepPlanner.FILE_NAME)
    end

    g_gui:loadProfiles(CropPrepPlanner.dir .. "gui/guiProfiles.xml")
    CropPrepPlanner.dialog = CropPrepPlannerDialog.new()
    g_gui:loadGui(CropPrepPlanner.dir .. "gui/CropPrepPlannerDialog.xml", "CropPrepPlannerDialog", CropPrepPlanner.dialog)
    CropPrepPlanner.settingsDialog = CropPrepPlannerSettingsDialog.new()
    g_gui:loadGui(CropPrepPlanner.dir .. "gui/CropPrepPlannerSettingsDialog.xml", "CropPrepPlannerSettingsDialog",
        CropPrepPlanner.settingsDialog)
end

function CropPrepPlanner.saveToSavegame(missionInfo)
    if g_server ~= nil and missionInfo.isValid and missionInfo.savegameDirectory ~= nil then
        CropPrepPlannerStore.save(missionInfo.savegameDirectory .. "/" .. CropPrepPlanner.FILE_NAME)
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
    local farmland = g_farmlandManager:getFarmlandAtWorldPosition(x, z)
    local field = farmland ~= nil and farmland:getField() or nil
    return field ~= nil and field:getId() or nil
end

-- Called by the dialogs. Runs directly on the host, otherwise asks the server.
function CropPrepPlanner.request(action, fieldId, id, text)
    if g_server ~= nil then
        CropPrepPlanner.applyOnServer(CropPrepPlanner.getFarmId(), action, fieldId, id, text)
    else
        g_client:getServerConnection():sendEvent(CropPrepPlannerActionEvent.new(action, fieldId, id, text))
    end
end

function CropPrepPlanner.applyOnServer(farmId, action, fieldId, id, text)
    if CropPrepPlannerStore.apply(farmId, action, fieldId, id, text) then
        g_server:broadcastEvent(CropPrepPlannerStateEvent.new(farmId))
        CropPrepPlanner.refreshDialogs()
    end
end

function CropPrepPlanner.refreshDialogs()
    for _, dialog in pairs({ CropPrepPlanner.dialog, CropPrepPlanner.settingsDialog }) do
        if dialog.isShown then
            dialog:refresh()
        end
    end
end

function CropPrepPlanner.open()
    if g_gui:getIsGuiVisible() then
        return
    end
    local message = nil
    if CropPrepPlanner.getFarmId() == FarmManager.SPECTATOR_FARM_ID then
        message = "fp_noFarm"
    elseif next(g_fieldManager:getFields()) == nil then
        message = "fp_noFields"
    end
    if message ~= nil then
        InfoDialog.show(g_i18n:getText(message))
        return
    end
    g_gui:showDialog("CropPrepPlannerDialog")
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
