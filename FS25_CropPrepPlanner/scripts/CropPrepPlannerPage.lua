-- Page in the game menu: field, crop and job list on the left, clickable map on the right.
CropPrepPlannerPage = {}
CropPrepPlannerPage.NAME = "cropPrepPlannerPage" -- must match the name used in loadGui, the menu sets the focus by it
CropPrepPlannerPage.CROP_SEND_DELAY = 400 -- ms
CropPrepPlannerPage.OUTLINE_POINT_DISTANCE = 8 -- m, field borders have far more points than the map can show
CropPrepPlannerPage.COLOR_SELECTED = { 0.55, 0.9, 0.05 }
CropPrepPlannerPage.COLOR_TODO = { 1, 0.45, 0.02 }

local CropPrepPlannerPage_mt = Class(CropPrepPlannerPage, TabbedMenuFrameElement)

function CropPrepPlannerPage.new(target, customMt)
    local self = TabbedMenuFrameElement.new(target, customMt or CropPrepPlannerPage_mt)
    self.name = CropPrepPlannerPage.NAME
    self.fields = {}
    self.cropKeys = {}
    self.outlines = {}
    self.fieldId = nil
    self.pendingCrop = nil
    self.selectedIndex = 1
    self.isShown = false

    self:setMenuButtonInfo({
        { inputAction = InputAction.MENU_BACK },
        {
            inputAction = InputAction.MENU_ACCEPT,
            text = g_i18n:getText("fp_btnStatus"),
            callback = function() self:onClickStatus() end
        },
        {
            inputAction = InputAction.MENU_EXTRA_1,
            text = g_i18n:getText("fp_btnSettings"),
            callback = function() self:onClickSettings() end
        },
        {
            inputAction = InputAction.MENU_EXTRA_2,
            text = g_i18n:getText("fp_btnClear"),
            callback = function() self:onClickClear() end
        }
    })
    return self
end

function CropPrepPlannerPage:onGuiSetupFinished()
    CropPrepPlannerPage:superClass().onGuiSetupFinished(self)
    self.jobList:setDataSource(self)
    self.jobList:setDelegate(self)
end

function CropPrepPlannerPage:setIngameMap(ingameMap)
    self.ingameMapBase = ingameMap
    self.ingameMap:setIngameMap(ingameMap)
end

function CropPrepPlannerPage:onFrameOpen()
    self.ingameMap:setTerrainSize(g_currentMission.terrainSize)
    CropPrepPlannerPage:superClass().onFrameOpen(self)
    self.ingameMap:onOpen()
    self.ingameMap:removeActionEvents()
    self.ingameMap:registerActionEvents()
    self.ingameMap:setHotspotSelectionActive(false)
    self.ingameMap:setIsCursorAvailable(false)

    -- the map covers the whole screen behind the page, so ignore clicks and zooming outside its window
    self.ingameMap:clearCursorDeadzones()
    for _, frame in ipairs({ self.mapFrameLeft, self.mapFrameRight, self.mapFrameTop, self.mapFrameBottom }) do
        self.ingameMap:addCursorDeadzone(frame.absPosition[1], frame.absPosition[2], frame.absSize[1], frame.absSize[2])
    end

    self.isShown = true
    self.fieldId = CropPrepPlanner.getFieldIdAtPlayer() or self.fieldId
    self:refresh()
    self:centerMapOnField()
    FocusManager:setFocus(self.jobList)
end

function CropPrepPlannerPage:onFrameClose()
    self:sendPendingCrop()
    self.isShown = false
    self.ingameMap:onClose()
    CropPrepPlannerPage:superClass().onFrameClose(self)
end

function CropPrepPlannerPage:update(dt)
    CropPrepPlannerPage:superClass().update(self, dt)
    if self.pendingCrop ~= nil then
        self.pendingCrop.delay = self.pendingCrop.delay - dt
        if self.pendingCrop.delay <= 0 then
            self:sendPendingCrop()
        end
    end
end

function CropPrepPlannerPage:getPlan()
    return self.state.plans[self.fieldId] or { crop = "", jobs = {} }
end

function CropPrepPlannerPage:refresh()
    local farmId = CropPrepPlanner.getFarmId()
    self.state = CropPrepPlannerStore.getState(farmId)
    self.fields = CropPrepPlanner.getFields(farmId)

    local fieldTexts, fieldIndex = {}, 1
    for i, field in ipairs(self.fields) do
        local text = field.text
        local todo = CropPrepPlannerStore.countTodo(self.state.plans[field.id])
        if todo > 0 then
            text = text .. " - " .. string.format(g_i18n:getText("fp_todoCount"), todo)
        end
        table.insert(fieldTexts, text)
        if field.id == self.fieldId then
            fieldIndex = i
        end
    end
    self.fieldId = self.fields[fieldIndex] ~= nil and self.fields[fieldIndex].id or nil
    self.fieldSelector:setTexts(fieldTexts)
    self.fieldSelector:setState(fieldIndex)

    local cropKey = self.pendingCrop ~= nil and self.pendingCrop.key or self:getPlan().crop
    local cropTexts, cropIndex = { g_i18n:getText("fp_noCrop") }, 1
    self.cropKeys = { "" }
    for _, crop in ipairs(CropPrepPlannerStore.getCropOptions(self.state)) do
        table.insert(cropTexts, crop.title)
        table.insert(self.cropKeys, crop.key)
        if cropKey == crop.key then
            cropIndex = #cropTexts
        end
    end
    self.cropSelector:setTexts(cropTexts)
    self.cropSelector:setState(cropIndex)

    local hint = "fp_hint"
    if farmId == FarmManager.SPECTATOR_FARM_ID then
        hint = "fp_noFarm"
    elseif self.fieldId == nil then
        hint = "fp_noFields"
    end
    self.hintText:setText(g_i18n:getText(hint))

    self.jobList:reloadData()
end

function CropPrepPlannerPage:getNumberOfSections()
    return 1
end

function CropPrepPlannerPage:getNumberOfItemsInSection(list, section)
    return self.state ~= nil and #self.state.jobs or 0
end

function CropPrepPlannerPage:getTitleForSectionHeader(list, section)
    return ""
end

function CropPrepPlannerPage:populateCellForItemInSection(list, section, index, cell)
    local job = self.state.jobs[index]
    local plan = self:getPlan()

    local name = CropPrepPlannerStore.getJobTitle(job)
    local cropTitle = CropPrepPlannerStore.getCropTitle(self.state, plan.crop)
    if job.id == CropPrepPlannerStore.PLANT_JOB_ID and cropTitle ~= nil then
        name = name .. ": " .. cropTitle
    end

    local status = "-"
    if plan.jobs[job.id] == CropPrepPlannerStore.STATUS_TODO then
        status = g_i18n:getText("fp_statusTodo")
    elseif plan.jobs[job.id] == CropPrepPlannerStore.STATUS_DONE then
        status = g_i18n:getText("fp_statusDone")
    end

    cell:getAttribute("number"):setText(tostring(index))
    cell:getAttribute("name"):setText(name)
    cell:getAttribute("status"):setText(status)
end

function CropPrepPlannerPage:onListSelectionChanged(list, section, index)
    self.selectedIndex = index
end

function CropPrepPlannerPage:selectField(fieldId)
    self:sendPendingCrop()
    self.fieldId = fieldId
    self:refresh()
end

function CropPrepPlannerPage:onFieldChanged(index)
    if self.fields[index] ~= nil then
        self:selectField(self.fields[index].id)
        self:centerMapOnField()
    end
end

-- Scrolling through the crops only sends the one the player stops at. Otherwise the server's
-- answers to earlier steps would jump the selector back while the player is still scrolling.
function CropPrepPlannerPage:onCropChanged(index)
    if self.fieldId ~= nil then
        self.pendingCrop = {
            fieldId = self.fieldId,
            key = self.cropKeys[index],
            delay = CropPrepPlannerPage.CROP_SEND_DELAY
        }
    end
end

function CropPrepPlannerPage:sendPendingCrop()
    local pending = self.pendingCrop
    if pending ~= nil then
        self.pendingCrop = nil
        CropPrepPlanner.request(CropPrepPlannerStore.ACTION.SET_CROP, pending.fieldId, 0, pending.key)
    end
end

function CropPrepPlannerPage:onClickStatus()
    local job = self.state.jobs[self.selectedIndex]
    if job ~= nil and self.fieldId ~= nil then
        -- blank -> to do -> done -> blank
        local status = ((self:getPlan().jobs[job.id] or 0) + 1) % 3
        CropPrepPlanner.request(CropPrepPlannerStore.ACTION.SET_JOB, self.fieldId, job.id, tostring(status))
    end
end

function CropPrepPlannerPage:onDoubleClick(list, section, index, cell)
    self.selectedIndex = index
    self:onClickStatus()
end

function CropPrepPlannerPage:onClickClear()
    local fieldId = self.fieldId
    if fieldId == nil then
        return
    end
    YesNoDialog.show(function(_, yes)
        if yes then
            self.pendingCrop = nil
            CropPrepPlanner.request(CropPrepPlannerStore.ACTION.CLEAR_FIELD, fieldId, 0, "")
        end
    end, self, g_i18n:getText("fp_confirmClear"))
end

function CropPrepPlannerPage:onClickSettings()
    if CropPrepPlanner.getFarmId() ~= FarmManager.SPECTATOR_FARM_ID then
        g_gui:showDialog("CropPrepPlannerSettingsDialog")
    end
end

function CropPrepPlannerPage:onClickMap(element, worldX, worldZ)
    -- a gamepad uses the same button for the map and for "Change status", so only the mouse picks fields here
    if not self.ingameMap.useMouse then
        return
    end
    local fieldId = CropPrepPlanner.getFieldIdAt(worldX, worldZ)
    if fieldId ~= nil then
        self:selectField(fieldId)
    end
end

local function worldToScreen(map, x, z)
    local u = (x + map.worldCenterOffsetX) / map.worldSizeX * map.mapExtensionScaleFactor + map.mapExtensionOffsetX
    local v = (z + map.worldCenterOffsetZ) / map.worldSizeZ * map.mapExtensionScaleFactor + map.mapExtensionOffsetZ
    local screenX, screenY = map.fullScreenLayout:getMapObjectPosition(u, v, 0, 0, 0, true)
    return screenX, screenY
end

-- Moves the selected field to the middle of the map window.
function CropPrepPlannerPage:centerMapOnField()
    local field = self.fieldId ~= nil and g_fieldManager:getFieldById(self.fieldId) or nil
    if field == nil then
        return
    end
    local x, y = worldToScreen(self.ingameMapBase, field:getCenterOfFieldWorldPosition())
    local left = self.mapFrameLeft.absPosition[1] + self.mapFrameLeft.absSize[1]
    local bottom = self.mapFrameBottom.absPosition[2] + self.mapFrameBottom.absSize[2]
    local centerX = (left + self.mapFrameRight.absPosition[1]) * 0.5
    local centerY = (bottom + self.mapFrameTop.absPosition[2]) * 0.5
    self.ingameMap:moveCenter(centerX - x, centerY - y)
end

-- Border of a field as a list of { x, z }, thinned out and cached.
function CropPrepPlannerPage:getOutline(fieldId)
    if self.outlines[fieldId] == nil then
        local outline = {}
        local field = g_fieldManager:getFieldById(fieldId)
        local polygon = field ~= nil and field:getDensityMapPolygon() or nil
        local vertices = polygon ~= nil and polygon:getVerticesList() or {}
        for i = 1, #vertices - 1, 2 do
            local x, z, last = vertices[i], vertices[i + 1], outline[#outline]
            if last == nil or MathUtil.vector2Length(x - last[1], z - last[2]) >= self.OUTLINE_POINT_DISTANCE then
                table.insert(outline, { x, z })
            end
        end
        self.outlines[fieldId] = outline
    end
    return self.outlines[fieldId]
end

function CropPrepPlannerPage:drawOutline(map, fieldId, color, pixels)
    local outline = self:getOutline(fieldId)
    if #outline < 3 then
        return
    end
    local lastX, lastY = worldToScreen(map, outline[#outline][1], outline[#outline][2])
    for _, point in ipairs(outline) do
        local x, y = worldToScreen(map, point[1], point[2])
        drawLine2D(lastX, lastY, x, y, pixels * g_pixelSizeY, color[1], color[2], color[3], 1)
        lastX, lastY = x, y
    end
end

function CropPrepPlannerPage:onDrawPostIngameMap(element, map)
    if self.state == nil then
        return
    end
    for fieldId, plan in pairs(self.state.plans) do
        if fieldId ~= self.fieldId and CropPrepPlannerStore.countTodo(plan) > 0 then
            self:drawOutline(map, fieldId, CropPrepPlannerPage.COLOR_TODO, 3)
        end
    end
    if self.fieldId ~= nil then
        self:drawOutline(map, self.fieldId, CropPrepPlannerPage.COLOR_SELECTED, 5)
    end
end
