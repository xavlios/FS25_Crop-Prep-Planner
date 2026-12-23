-- Plan data and rules. Every farm has its own state:
--   { jobs = { {id, name}, ... }, nextJobId, crops = { name, ... },
--     plans = { [fieldId] = { crop = "", jobs = { [jobId] = STATUS } } } }
-- Every change goes through apply(), which runs on the server and validates its input.

CropPrepPlannerStore = {}

CropPrepPlannerStore.STATUS_TODO = 1
CropPrepPlannerStore.STATUS_DONE = 2
CropPrepPlannerStore.PLANT_JOB_ID = 5
CropPrepPlannerStore.MAX_NAME_LENGTH = 40
CropPrepPlannerStore.MAX_ENTRIES = 50

CropPrepPlannerStore.DEFAULT_JOBS = {
    "Plow", "Lime (pH)", "Crop Cover", "Cultivate", "Plant Crop", "Fertilize (Nitrogen)", "Roll", "Weeding"
}

CropPrepPlannerStore.ACTION = {
    SET_JOB = 1, -- fieldId, id = job, text = "0" blank / "1" to do / "2" done
    SET_CROP = 2, -- fieldId, text = crop key
    CLEAR_FIELD = 3, -- fieldId
    ADD_JOB = 4, -- text
    REMOVE_JOB = 5, -- id = job
    MOVE_JOB = 6, -- id = job, text = "up" / "down"
    ADD_CROP = 7, -- text
    REMOVE_CROP = 8, -- text
    MOVE_CROP = 9 -- text = crop, id = 0 up / 1 down
}

CropPrepPlannerStore.farms = {}
CropPrepPlannerStore.mapCrops = nil

function CropPrepPlannerStore.reset()
    CropPrepPlannerStore.farms = {}
    CropPrepPlannerStore.mapCrops = nil
end

function CropPrepPlannerStore.newState()
    local state = { jobs = {}, nextJobId = #CropPrepPlannerStore.DEFAULT_JOBS + 1, crops = {}, plans = {} }
    for id, name in ipairs(CropPrepPlannerStore.DEFAULT_JOBS) do
        table.insert(state.jobs, { id = id, name = name })
    end
    return state
end

function CropPrepPlannerStore.getState(farmId)
    local state = CropPrepPlannerStore.farms[farmId]
    if state == nil then
        state = CropPrepPlannerStore.newState()
        CropPrepPlannerStore.farms[farmId] = state
    end
    return state
end

-- Crops that can be sown on the current map, as { key, title }, sorted by title.
function CropPrepPlannerStore.getMapCrops()
    if CropPrepPlannerStore.mapCrops ~= nil then
        return CropPrepPlannerStore.mapCrops
    end

    local onMap, seedable = {}, {}
    for _, fruitType in pairs(g_fruitTypeManager:getFruitTypes()) do
        if fruitType.allowsSeeding ~= false and fruitType.fillType ~= nil then
            local crop = { key = fruitType.name, title = fruitType.fillType.title or fruitType.name }
            table.insert(seedable, crop)
            -- the game registers crops the map has no foliage layer for; those have no data plane
            if fruitType.terrainDataPlaneId ~= nil then
                table.insert(onMap, crop)
            end
        end
    end

    local crops = #onMap > 0 and onMap or seedable
    table.sort(crops, function(a, b) return a.title < b.title end)
    CropPrepPlannerStore.mapCrops = crops
    return crops
end

-- Map crops followed by the crops the farm added.
function CropPrepPlannerStore.getCropOptions(state)
    local options = {}
    for _, crop in ipairs(CropPrepPlannerStore.getMapCrops()) do
        table.insert(options, crop)
    end
    for _, name in ipairs(state.crops) do
        table.insert(options, { key = name, title = name })
    end
    return options
end

function CropPrepPlannerStore.getCropTitle(state, key)
    for _, crop in ipairs(CropPrepPlannerStore.getCropOptions(state)) do
        if crop.key == key then
            return crop.title
        end
    end
    return nil
end

-- The default jobs are shown in the player's own language, added jobs as they were typed.
function CropPrepPlannerStore.getJobTitle(job)
    if job.id <= #CropPrepPlannerStore.DEFAULT_JOBS then
        return g_i18n:getText("fp_job" .. job.id)
    end
    return job.name
end

function CropPrepPlannerStore.countTodo(plan)
    local count = 0
    for _, status in pairs(plan ~= nil and plan.jobs or {}) do
        if status == CropPrepPlannerStore.STATUS_TODO then
            count = count + 1
        end
    end
    return count
end

local function cleanName(text)
    text = string.gsub(text or "", "%c", " ")
    text = string.gsub(text, "^%s*(.-)%s*$", "%1")
    if text == "" or #text > CropPrepPlannerStore.MAX_NAME_LENGTH * 4 then -- up to 4 bytes per character
        return nil
    end
    return text
end

local function findJob(state, id)
    for index, job in ipairs(state.jobs) do
        if job.id == id then
            return index
        end
    end
    return nil
end

local function findCrop(state, name)
    for index, crop in ipairs(state.crops) do
        if crop == name then
            return index
        end
    end
    return nil
end

local function move(list, index, offset)
    local target = index + offset
    if list[target] == nil then
        return false
    end
    list[index], list[target] = list[target], list[index]
    return true
end

local function getPlan(state, fieldId)
    if g_fieldManager:getFieldById(fieldId) == nil then
        return nil
    end
    if state.plans[fieldId] == nil then
        state.plans[fieldId] = { crop = "", jobs = {} }
    end
    return state.plans[fieldId]
end

-- True if the name can be added to the given list ("jobs" or "crops").
function CropPrepPlannerStore.canAdd(state, listName, text)
    local name = cleanName(text)
    if name == nil or #state[listName] >= CropPrepPlannerStore.MAX_ENTRIES then
        return false
    end
    local taken = listName == "jobs" and state.jobs or CropPrepPlannerStore.getCropOptions(state)
    for _, entry in ipairs(taken) do
        local title = listName == "jobs" and CropPrepPlannerStore.getJobTitle(entry) or entry.title
        if string.lower(title) == string.lower(name) or string.lower(entry.key or entry.name) == string.lower(name) then
            return false
        end
    end
    return true
end

-- Applies one change to a farm. Returns true if something changed.
function CropPrepPlannerStore.apply(farmId, action, fieldId, id, text)
    local A = CropPrepPlannerStore.ACTION
    local state = CropPrepPlannerStore.getState(farmId)

    if action == A.SET_JOB then
        local plan = getPlan(state, fieldId)
        local status = tonumber(text)
        if plan == nil or findJob(state, id) == nil or (status ~= 0 and status ~= CropPrepPlannerStore.STATUS_TODO
            and status ~= CropPrepPlannerStore.STATUS_DONE) then
            return false
        end
        plan.jobs[id] = status ~= 0 and status or nil
        return true
    elseif action == A.SET_CROP then
        local plan = getPlan(state, fieldId)
        if plan == nil or (text ~= "" and CropPrepPlannerStore.getCropTitle(state, text) == nil) then
            return false
        end
        plan.crop = text
        return true
    elseif action == A.CLEAR_FIELD then
        state.plans[fieldId] = nil
        return true
    elseif action == A.ADD_JOB then
        if not CropPrepPlannerStore.canAdd(state, "jobs", text) then
            return false
        end
        table.insert(state.jobs, { id = state.nextJobId, name = cleanName(text) })
        state.nextJobId = state.nextJobId + 1
        return true
    elseif action == A.REMOVE_JOB then
        local index = findJob(state, id)
        if index == nil then
            return false
        end
        table.remove(state.jobs, index)
        for _, plan in pairs(state.plans) do
            plan.jobs[id] = nil
        end
        return true
    elseif action == A.MOVE_JOB then
        local index = findJob(state, id)
        return index ~= nil and move(state.jobs, index, text == "up" and -1 or 1)
    elseif action == A.ADD_CROP then
        if not CropPrepPlannerStore.canAdd(state, "crops", text) then
            return false
        end
        table.insert(state.crops, cleanName(text))
        return true
    elseif action == A.REMOVE_CROP then
        local index = findCrop(state, text)
        if index == nil then
            return false
        end
        table.remove(state.crops, index)
        for _, plan in pairs(state.plans) do
            if plan.crop == text then
                plan.crop = ""
            end
        end
        return true
    elseif action == A.MOVE_CROP then
        local index = findCrop(state, text)
        return index ~= nil and move(state.crops, index, id == 0 and -1 or 1)
    end
    return false
end

function CropPrepPlannerStore.save(path)
    local xmlFile = XMLFile.create("cropPrepPlannerXML", path, "cropPrepPlanner")
    if xmlFile == nil then
        Logging.error("Crop Prep Planner: could not write %s", path)
        return
    end

    local f = 0
    for farmId, state in pairs(CropPrepPlannerStore.farms) do
        local farmKey = string.format("cropPrepPlanner.farm(%d)", f)
        xmlFile:setInt(farmKey .. "#id", farmId)
        xmlFile:setInt(farmKey .. "#nextJobId", state.nextJobId)
        for i, job in ipairs(state.jobs) do
            local key = string.format("%s.job(%d)", farmKey, i - 1)
            xmlFile:setInt(key .. "#id", job.id)
            xmlFile:setString(key .. "#name", job.name)
        end
        for i, name in ipairs(state.crops) do
            xmlFile:setString(string.format("%s.crop(%d)#name", farmKey, i - 1), name)
        end
        local p = 0
        for fieldId, plan in pairs(state.plans) do
            local planKey = string.format("%s.plan(%d)", farmKey, p)
            xmlFile:setInt(planKey .. "#fieldId", fieldId)
            xmlFile:setString(planKey .. "#crop", plan.crop)
            local j = 0
            for jobId, status in pairs(plan.jobs) do
                local key = string.format("%s.job(%d)", planKey, j)
                xmlFile:setInt(key .. "#id", jobId)
                xmlFile:setInt(key .. "#status", status)
                j = j + 1
            end
            p = p + 1
        end
        f = f + 1
    end

    xmlFile:save()
    xmlFile:delete()
end

function CropPrepPlannerStore.load(path)
    if not fileExists(path) then
        return
    end
    local xmlFile = XMLFile.load("cropPrepPlannerXML", path)
    if xmlFile == nil then
        return
    end

    xmlFile:iterate("cropPrepPlanner.farm", function(_, farmKey)
        local farmId = xmlFile:getInt(farmKey .. "#id")
        if farmId == nil then
            return
        end
        local state = { jobs = {}, nextJobId = xmlFile:getInt(farmKey .. "#nextJobId") or 1, crops = {}, plans = {} }
        xmlFile:iterate(farmKey .. ".job", function(_, key)
            local id, name = xmlFile:getInt(key .. "#id"), xmlFile:getString(key .. "#name")
            if id ~= nil and name ~= nil then
                table.insert(state.jobs, { id = id, name = name })
                state.nextJobId = math.max(state.nextJobId, id + 1)
            end
        end)
        xmlFile:iterate(farmKey .. ".crop", function(_, key)
            local name = xmlFile:getString(key .. "#name")
            if name ~= nil then
                table.insert(state.crops, name)
            end
        end)
        xmlFile:iterate(farmKey .. ".plan", function(_, planKey)
            local fieldId = xmlFile:getInt(planKey .. "#fieldId")
            if fieldId == nil then
                return
            end
            local plan = { crop = xmlFile:getString(planKey .. "#crop") or "", jobs = {} }
            xmlFile:iterate(planKey .. ".job", function(_, key)
                local id, status = xmlFile:getInt(key .. "#id"), xmlFile:getInt(key .. "#status")
                if id ~= nil and findJob(state, id) ~= nil
                    and (status == CropPrepPlannerStore.STATUS_TODO or status == CropPrepPlannerStore.STATUS_DONE) then
                    plan.jobs[id] = status
                end
            end)
            state.plans[fieldId] = plan
        end)
        CropPrepPlannerStore.farms[farmId] = state
    end)
    xmlFile:delete()
end
