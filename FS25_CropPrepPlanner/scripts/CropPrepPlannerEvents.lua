-- Client -> server: one requested change. The farm is taken from the connection, never from the client.
CropPrepPlannerActionEvent = {}
local CropPrepPlannerActionEvent_mt = Class(CropPrepPlannerActionEvent, Event)
InitEventClass(CropPrepPlannerActionEvent, "CropPrepPlannerActionEvent")

CropPrepPlannerActionEvent.MAX_PER_SECOND = 60
CropPrepPlannerActionEvent.usage = {} -- [userId] = { start, count }

function CropPrepPlannerActionEvent.emptyNew()
    return Event.new(CropPrepPlannerActionEvent_mt)
end

function CropPrepPlannerActionEvent.new(action, fieldId, id, text)
    local self = CropPrepPlannerActionEvent.emptyNew()
    self.action = action
    self.fieldId = fieldId
    self.id = id
    self.text = text
    return self
end

function CropPrepPlannerActionEvent:writeStream(streamId, connection)
    streamWriteUInt8(streamId, self.action)
    streamWriteInt32(streamId, self.fieldId)
    streamWriteInt32(streamId, self.id)
    streamWriteString(streamId, self.text)
end

function CropPrepPlannerActionEvent:readStream(streamId, connection)
    self.action = streamReadUInt8(streamId)
    self.fieldId = streamReadInt32(streamId)
    self.id = streamReadInt32(streamId)
    self.text = streamReadString(streamId)
    self:run(connection)
end

function CropPrepPlannerActionEvent.isRateLimited(userId)
    local usage = CropPrepPlannerActionEvent.usage[userId]
    if usage == nil or g_time - usage.start > 1000 then
        CropPrepPlannerActionEvent.usage[userId] = { start = g_time, count = 1 }
        return false
    end
    usage.count = usage.count + 1
    if usage.count == CropPrepPlannerActionEvent.MAX_PER_SECOND + 1 then
        Logging.warning("Crop Prep Planner: user %s sends too many changes, ignoring some", tostring(userId))
    end
    return usage.count > CropPrepPlannerActionEvent.MAX_PER_SECOND
end

function CropPrepPlannerActionEvent:run(connection)
    if connection:getIsServer() then
        return -- only the server accepts this event
    end
    local user = g_currentMission.userManager:getUserByConnection(connection)
    if user == nil or CropPrepPlannerActionEvent.isRateLimited(user:getId()) then
        return
    end
    local farm = g_farmManager:getFarmByUserId(user:getId())
    if farm == nil or farm.farmId == FarmManager.SPECTATOR_FARM_ID then
        return
    end
    CropPrepPlanner.applyOnServer(farm.farmId, self.action, self.fieldId, self.id, self.text)
end

-- Server -> client: the full state of one farm.
CropPrepPlannerStateEvent = {}
local CropPrepPlannerStateEvent_mt = Class(CropPrepPlannerStateEvent, Event)
InitEventClass(CropPrepPlannerStateEvent, "CropPrepPlannerStateEvent")

function CropPrepPlannerStateEvent.emptyNew()
    return Event.new(CropPrepPlannerStateEvent_mt)
end

function CropPrepPlannerStateEvent.new(farmId)
    local self = CropPrepPlannerStateEvent.emptyNew()
    self.farmId = farmId
    return self
end

local function countKeys(t)
    local count = 0
    for _ in pairs(t) do
        count = count + 1
    end
    return count
end

function CropPrepPlannerStateEvent:writeStream(streamId, connection)
    local state = CropPrepPlannerStore.getState(self.farmId)
    streamWriteInt32(streamId, self.farmId)
    streamWriteInt32(streamId, state.nextJobId)
    streamWriteInt32(streamId, #state.jobs)
    for _, job in ipairs(state.jobs) do
        streamWriteInt32(streamId, job.id)
        streamWriteString(streamId, job.name)
    end
    streamWriteInt32(streamId, #state.crops)
    for _, name in ipairs(state.crops) do
        streamWriteString(streamId, name)
    end
    streamWriteInt32(streamId, countKeys(state.plans))
    for fieldId, plan in pairs(state.plans) do
        streamWriteInt32(streamId, fieldId)
        streamWriteString(streamId, plan.crop)
        streamWriteInt32(streamId, countKeys(plan.jobs))
        for jobId, status in pairs(plan.jobs) do
            streamWriteInt32(streamId, jobId)
            streamWriteUInt8(streamId, status)
        end
    end
end

function CropPrepPlannerStateEvent:readStream(streamId, connection)
    local farmId = streamReadInt32(streamId)
    local state = { nextJobId = streamReadInt32(streamId), jobs = {}, crops = {}, plans = {} }
    for _ = 1, streamReadInt32(streamId) do
        local id = streamReadInt32(streamId)
        table.insert(state.jobs, { id = id, name = streamReadString(streamId) })
    end
    for _ = 1, streamReadInt32(streamId) do
        table.insert(state.crops, streamReadString(streamId))
    end
    for _ = 1, streamReadInt32(streamId) do
        local fieldId = streamReadInt32(streamId)
        local plan = { crop = streamReadString(streamId), jobs = {} }
        for _ = 1, streamReadInt32(streamId) do
            local jobId = streamReadInt32(streamId)
            plan.jobs[jobId] = streamReadUInt8(streamId)
        end
        state.plans[fieldId] = plan
    end

    if connection:getIsServer() then -- ignore state sent by a client
        CropPrepPlannerStore.farms[farmId] = state
        CropPrepPlanner.refreshDialogs()
    end
end
