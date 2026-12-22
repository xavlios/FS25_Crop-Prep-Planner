-- Main window: field picker, crop picker and the ordered job list.
CropPrepPlannerDialog = {}
local CropPrepPlannerDialog_mt = Class(CropPrepPlannerDialog, MessageDialog)

function CropPrepPlannerDialog.new(target, customMt)
    local self = MessageDialog.new(target, customMt or CropPrepPlannerDialog_mt)
    self.fields = {}
    self.cropKeys = {}
    self.fieldId = nil
    self.selectedIndex = 1
    self.isShown = false
    return self
end

function CropPrepPlannerDialog:onGuiSetupFinished()
    CropPrepPlannerDialog:superClass().onGuiSetupFinished(self)
    self.jobList:setDataSource(self)
    self.jobList:setDelegate(self)
end

function CropPrepPlannerDialog:onOpen()
    CropPrepPlannerDialog:superClass().onOpen(self)
    self.isShown = true
    self.fieldId = CropPrepPlanner.getFieldIdAtPlayer() or self.fieldId
    self:refresh()
    FocusManager:setFocus(self.jobList)
end

function CropPrepPlannerDialog:onClose()
    self.isShown = false
    CropPrepPlannerDialog:superClass().onClose(self)
end

function CropPrepPlannerDialog:refresh()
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
    self.fieldId = self.fields[fieldIndex].id
    self.fieldSelector:setTexts(fieldTexts)
    self.fieldSelector:setState(fieldIndex)

    local plan = self.state.plans[self.fieldId]
    local cropTexts, cropIndex = { g_i18n:getText("fp_noCrop") }, 1
    self.cropKeys = { "" }
    for _, crop in ipairs(CropPrepPlannerStore.getCropOptions(self.state)) do
        table.insert(cropTexts, crop.title)
        table.insert(self.cropKeys, crop.key)
        if plan ~= nil and plan.crop == crop.key then
            cropIndex = #cropTexts
        end
    end
    self.cropSelector:setTexts(cropTexts)
    self.cropSelector:setState(cropIndex)

    self.jobList:reloadData()
end

function CropPrepPlannerDialog:getNumberOfSections()
    return 1
end

function CropPrepPlannerDialog:getNumberOfItemsInSection(list, section)
    return self.state ~= nil and #self.state.jobs or 0
end

function CropPrepPlannerDialog:getTitleForSectionHeader(list, section)
    return ""
end

function CropPrepPlannerDialog:populateCellForItemInSection(list, section, index, cell)
    local job = self.state.jobs[index]
    local plan = self.state.plans[self.fieldId] or { crop = "", jobs = {} }

    local name = job.name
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

function CropPrepPlannerDialog:onListSelectionChanged(list, section, index)
    self.selectedIndex = index
end

function CropPrepPlannerDialog:onFieldChanged(index)
    self.fieldId = self.fields[index].id
    self:refresh()
end

function CropPrepPlannerDialog:onCropChanged(index)
    CropPrepPlanner.request(CropPrepPlannerStore.ACTION.SET_CROP, self.fieldId, 0, self.cropKeys[index])
end

function CropPrepPlannerDialog:onClickStatus()
    local job = self.state.jobs[self.selectedIndex]
    if job ~= nil then
        CropPrepPlanner.request(CropPrepPlannerStore.ACTION.CYCLE_JOB, self.fieldId, job.id, "")
    end
end

function CropPrepPlannerDialog:onDoubleClick(list, section, index, cell)
    self.selectedIndex = index
    self:onClickStatus()
end

function CropPrepPlannerDialog:onClickClear()
    local fieldId = self.fieldId
    YesNoDialog.show(function(_, yes)
        if yes then
            CropPrepPlanner.request(CropPrepPlannerStore.ACTION.CLEAR_FIELD, fieldId, 0, "")
        end
    end, self, g_i18n:getText("fp_confirmClear"))
end

function CropPrepPlannerDialog:onClickSettings()
    g_gui:showDialog("CropPrepPlannerSettingsDialog")
end

function CropPrepPlannerDialog:onClickBack()
    self:close()
end
