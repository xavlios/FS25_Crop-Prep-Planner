-- Settings window: add, remove and reorder jobs, and manage the crops the farm added.
CropPrepPlannerSettingsDialog = {}
local CropPrepPlannerSettingsDialog_mt = Class(CropPrepPlannerSettingsDialog, MessageDialog)

function CropPrepPlannerSettingsDialog.new(target, customMt)
    local self = MessageDialog.new(target, customMt or CropPrepPlannerSettingsDialog_mt)
    self.showsJobs = true
    self.selectedIndex = 1
    self.isShown = false
    return self
end

function CropPrepPlannerSettingsDialog:onGuiSetupFinished()
    CropPrepPlannerSettingsDialog:superClass().onGuiSetupFinished(self)
    self.entryList:setDataSource(self)
    self.entryList:setDelegate(self)
end

function CropPrepPlannerSettingsDialog:onOpen()
    CropPrepPlannerSettingsDialog:superClass().onOpen(self)
    self.isShown = true
    self.selectAfterMove = nil
    self.listSelector:setTexts({ g_i18n:getText("fp_listJobs"), g_i18n:getText("fp_listCrops") })
    self.listSelector:setState(self.showsJobs and 1 or 2)
    self:refresh()
    FocusManager:setFocus(self.entryList)
end

function CropPrepPlannerSettingsDialog:onClose()
    self.isShown = false
    CropPrepPlannerSettingsDialog:superClass().onClose(self)
end

function CropPrepPlannerSettingsDialog:refresh()
    self.state = CropPrepPlannerStore.getState(CropPrepPlanner.getFarmId())
    self.entryList:reloadData()

    -- keep the moved entry selected so it can be moved again
    if self.selectAfterMove ~= nil then
        for index, entry in ipairs(self:getEntries()) do
            if (self.showsJobs and entry.id or entry) == self.selectAfterMove then
                self.selectedIndex = index
                self.entryList:setSelectedIndex(index, true, 0)
            end
        end
        self.selectAfterMove = nil
    end
end

function CropPrepPlannerSettingsDialog:getEntries()
    if self.state == nil then
        return {}
    end
    return self.showsJobs and self.state.jobs or self.state.crops
end

function CropPrepPlannerSettingsDialog:getSelectedEntry()
    return self:getEntries()[self.selectedIndex]
end

function CropPrepPlannerSettingsDialog:getNumberOfSections()
    return 1
end

function CropPrepPlannerSettingsDialog:getNumberOfItemsInSection(list, section)
    return #self:getEntries()
end

function CropPrepPlannerSettingsDialog:getTitleForSectionHeader(list, section)
    return ""
end

function CropPrepPlannerSettingsDialog:populateCellForItemInSection(list, section, index, cell)
    local entry = self:getEntries()[index]
    cell:getAttribute("number"):setText(tostring(index))
    cell:getAttribute("name"):setText(self.showsJobs and CropPrepPlannerStore.getJobTitle(entry) or entry)
end

function CropPrepPlannerSettingsDialog:onListSelectionChanged(list, section, index)
    self.selectedIndex = index
end

function CropPrepPlannerSettingsDialog:onListChanged(index)
    self.showsJobs = index == 1
    self:refresh()
    self.selectedIndex = 1
    if #self:getEntries() > 0 then
        self.entryList:setSelectedIndex(1, true, 0)
    end
end

function CropPrepPlannerSettingsDialog:onClickAdd()
    local isJob = self.showsJobs
    local prompt = g_i18n:getText(isJob and "fp_askJob" or "fp_askCrop")
    TextInputDialog.show(function(_, text, ok)
        if not ok then
            return
        end
        if CropPrepPlannerStore.canAdd(self.state, isJob and "jobs" or "crops", text) then
            local A = CropPrepPlannerStore.ACTION
            CropPrepPlanner.request(isJob and A.ADD_JOB or A.ADD_CROP, 0, 0, text)
        else
            InfoDialog.show(g_i18n:getText("fp_nameRejected"))
        end
    end, self, "", prompt, prompt, CropPrepPlannerStore.MAX_NAME_LENGTH, g_i18n:getText("fp_btnAdd"), nil, nil, false)
end

function CropPrepPlannerSettingsDialog:onClickRemove()
    local entry = self:getSelectedEntry()
    if entry == nil then
        return
    end
    local isJob = self.showsJobs
    YesNoDialog.show(function(_, yes)
        if not yes then
            return
        end
        if isJob then
            CropPrepPlanner.request(CropPrepPlannerStore.ACTION.REMOVE_JOB, 0, entry.id, "")
        else
            CropPrepPlanner.request(CropPrepPlannerStore.ACTION.REMOVE_CROP, 0, 0, entry)
        end
    end, self, string.format(g_i18n:getText("fp_confirmRemove"), isJob and CropPrepPlannerStore.getJobTitle(entry) or entry))
end

function CropPrepPlannerSettingsDialog:moveSelected(isUp)
    local entry = self:getSelectedEntry()
    if entry == nil then
        return
    end
    self.selectAfterMove = self.showsJobs and entry.id or entry
    if self.showsJobs then
        CropPrepPlanner.request(CropPrepPlannerStore.ACTION.MOVE_JOB, 0, entry.id, isUp and "up" or "down")
    else
        CropPrepPlanner.request(CropPrepPlannerStore.ACTION.MOVE_CROP, 0, isUp and 0 or 1, entry)
    end
end

function CropPrepPlannerSettingsDialog:onClickUp()
    self:moveSelected(true)
end

function CropPrepPlannerSettingsDialog:onClickDown()
    self:moveSelected(false)
end

function CropPrepPlannerSettingsDialog:onClickBack()
    self:close()
end
