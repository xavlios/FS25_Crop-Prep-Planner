# Runs the mod's Lua against a small stand-in for the game. Needs: pip install lupa==2.9
import os
import re
import xml.etree.ElementTree as ET
from lupa.lua51 import LuaRuntime

M = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'FS25_CropPrepPlanner', '')
MODDESC = ET.parse(M + 'modDesc.xml')
TEXTS = {lang: {t.get('name'): t.get('text') for t in ET.parse(M + f'translations/translation_{lang}.xml').iter('text')}
         for lang in ('en', 'de')}
L10N = TEXTS['en']
assert TEXTS['en'].keys() == TEXTS['de'].keys()
for key, text in L10N.items():
    assert re.findall('%.', text) == re.findall('%.', TEXTS['de'][key]), key
code = ''.join(open(os.path.join(d, f), errors='ignore').read() for d, _, fs in os.walk(M) for f in fs if f.endswith(('.lua', '.xml')) and 'translation' not in f)
assert [k for k in L10N if k.startswith('fp_') and not re.match(r'fp_job\d', k) and k not in code] == []  # no unused texts
SOURCES = [s.get('filename') for s in MODDESC.iter('sourceFile')]
for path in ['modDesc.xml'] + ['gui/' + f for f in os.listdir(M + 'gui') if f.endswith('.xml')]:
    ET.parse(M + path)
for path in SOURCES + [MODDESC.find('iconFilename').text]:
    assert os.path.exists(M + path), path

STUBS = r'''
function Class(t,p) t.superClass=function() return p end; setmetatable(t,{__index=p}); return {__index=t} end
function noop() end
Event={new=function(mt) return setmetatable({},mt) end}; InitEventClass=noop
local base={onOpen=noop,onClose=noop,onFrameOpen=noop,onFrameClose=noop,update=noop,onGuiSetupFinished=noop,close=function(s) s:onClose() end,setMenuButtonInfo=function(s,b) s.buttons=b end}
MessageDialog=setmetatable({new=function(t,mt) return setmetatable({},mt) end},{__index=base})
TabbedMenuFrameElement=setmetatable({new=MessageDialog.new},{__index=base})
Logging={warning=function() warned=true end,error=error}
FarmManager={SPECTATOR_FARM_ID=0}; g_time=0; g_currentModDirectory=""; InputAction={}; MessageType={PLAYER_FARM_CHANGED=1}
Utils={appendedFunction=function(a,b) return function(...) if a then a(...) end b(...) end end,
 overwrittenFunction=function(a,b) return function(s,...) return b(s,a or noop,...) end end}
FSCareerMissionInfo={} FSBaseMission={} PlayerInputComponent={} addModEventListener=noop; FocusManager={setFocus=noop}
g_messageCenter={subscribe=function(_,_,f,t) farmChanged=function() f(t) end end,unsubscribeAll=noop}
g_i18n={getText=function(_,k) assert(L10N[k],"missing text "..k) return L10N[k] end,formatArea=function(_,a) return a.." ha" end}
local function field(id,owned) local x=id*100 return {getId=function() return id end,getName=function() return tostring(id) end,getAreaHa=function() return id/2 end,farmland={id=id,owner=owned},
 getCenterOfFieldWorldPosition=function() return x,0 end,getDensityMapPolygon=function() return {getVerticesList=function() return {x-20,-20,x-19,-20,x+20,-20,x+20,20,x-20,20} end} end} end
FIELDS={field(1,0),field(2,1),field(7,0)}
g_fieldManager={getFields=function() return FIELDS end,getFieldById=function(_,i) for _,f in pairs(FIELDS) do if f:getId()==i then return f end end end}
g_farmlandManager={getFarmlandOwner=function(_,i) return g_fieldManager:getFieldById(i).farmland.owner end,
 getFarmlandAtWorldPosition=function(_,x) for _,f in pairs(FIELDS) do if math.abs(f:getCenterOfFieldWorldPosition()-x)<30 then return {getField=function() return f end} end end end}
local function ft(n,t,plane,seed) return {name=n,fillType={title=t},terrainDataPlaneId=plane,allowsSeeding=seed} end
g_fruitTypeManager={getFruitTypes=function() return {ft("WHEAT","Wheat",1,true),ft("BARLEY","Barley",2,true),ft("RICE","Rice",nil,true),ft("MEADOW","Meadow",3,false),ft("MODCROP","Hemp",4,true)} end}
FARM_OF={[1]=1,[2]=2,[3]=3,[0]=0} -- user -> farm
g_farmManager={getFarmByUserId=function(_,u) return {farmId=FARM_OF[u]} end}
g_currentMission={playerUserId=1,terrainSize=2048,missionInfo={savegameDirectory="s"},userManager={getUserByConnection=function(_,c) return c.user and {getId=function() return c.user end} end}}
g_localPlayer={rootNode=1,getCurrentVehicle=noop}; getWorldTranslation=function() return 700,0,0 end
MathUtil={vector2Length=function(a,b) return math.sqrt(a*a+b*b) end}; g_pixelSizeY=1/1080; lines={}; drawLine2D=function(a,b,c,d,t,r) table.insert(lines,r) end
sent=0; g_server={broadcastEvent=function(_,e) sent=sent+1 if BROADCAST then e:writeStream(1) BROADCAST() end end}
FILES={}; createFolder=noop; fileExists=function(p) return FILES[p]~=nil end
local X={}; X.__index=X
XMLFile={create=function(_,p) return setmetatable({p=p,d={}},X) end,load=function(_,p) return setmetatable({p=p,d=FILES[p]},X) end}
function X:setInt(k,v) assert(type(v)=="number") self.d[k]=v end; function X:setString(k,v) assert(type(v)=="string") self.d[k]=v end
function X:getInt(k) return self.d[k] end; X.getString=X.getInt; function X:save() FILES[self.p]=self.d end; X.delete=noop
function X:iterate(b,f) local i=0 while true do local k=b.."("..i..")" local hit=false for q in pairs(self.d) do if q:sub(1,#k)==k then hit=true end end if not hit then return end f(i+1,k) i=i+1 end end
Q={}; for _,t in pairs{"UInt8","Int32","String"} do _G["streamWrite"..t]=function(_,v) assert(type(v)==(t=="String" and "string" or "number")) table.insert(Q,{t,v}) end
 _G["streamRead"..t]=function() local e=table.remove(Q,1) assert(e[1]==t,"stream mismatch") return e[2] end end
YesNoDialog={show=function(f,t) f(t,true) end}; InfoDialog={show=function(m) info=m end}
TextInputDialog={show=function(f,t) f(t,TYPED,true) end}
g_gui={loadProfiles=noop,getIsGuiVisible=function() return false end,changeScreen=function(_,_,s) screen=s end,D={},loadGui=function(s,p,n,c) s.D[n]=c WIRE(p,c) c:onGuiSetupFinished() end,showDialog=function(s,n) s.D[n]:onOpen() end}
-- game menu: map, prices, settings
InGameMenu={}; GuiUtils={getUVs=function(u) return u end}
local map,prices,settings={},{},{}
MAP={worldCenterOffsetX=1024,worldCenterOffsetZ=1024,worldSizeX=2048,worldSizeZ=2048,mapExtensionScaleFactor=0.5,mapExtensionOffsetX=0.25,mapExtensionOffsetZ=0.25,
 fullScreenLayout={getMapObjectPosition=function(_,u,v) return u,1-v end}}
g_inGameMenu={baseIngameMap=MAP,controlIDs={},pageMapOverview=map,pageFrames={map,prices,settings},exposeControlsAsFields=noop,rebuildTabList=noop,
 pagingElement={elements={map,prices,settings},pages={{element=map},{element=prices},{element=settings}},updateAbsolutePosition=noop,updatePageMapping=noop,
  addElement=function(s,e) table.insert(s.elements,e) table.insert(s.pages,{element=e}) end},
 registerPage=function(s,p) table.insert(s.pageFrames,p) end,addPageTab=function(_,_,icon) tabIcon=icon end,goToPage=function(_,p) p:onFrameOpen() end}
'''
ELEMENT = r'''function(cells) local e={cells=cells,absPosition={0,0},absSize={0,0}} function e:setTexts(t) self.texts=t end function e:setState(i) self.state=i end function e:setText(t) self.text=t end
 function e:setDataSource(d) self.src=d end function e:setDelegate(d) self.del=d end function e:setSelectedIndex(i) self.sel=i self.del:onListSelectionChanged(self,1,i) end
 function e:reloadData() self.rows={} for i=1,self.src:getNumberOfItemsInSection(self,1) do local row={}
  self.src:populateCellForItemInSection(self,1,i,{getAttribute=function(_,n) assert(cells[n],"no cell "..n) return {setText=function(_,t) assert(type(t)=="string") row[n]=t end} end}) self.rows[i]=row end end
 for _,n in pairs{"setTerrainSize","onOpen","onClose","registerActionEvents","removeActionEvents","setHotspotSelectionActive","setIsCursorAvailable"} do e[n]=noop end
 function e:setIngameMap(m) self.map=m end function e:clearCursorDeadzones() self.zones=0 end function e:addCursorDeadzone(x,y,w,h) assert(x and y and w and h) self.zones=self.zones+1 end
 function e:moveCenter(x,y) self.moved={x,y} end return e end'''


def new_game(setup='', texts=L10N):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS)
    lua.globals().L10N = lua.table_from(texts)
    element = lua.eval(ELEMENT)

    def wire(path, controller):
        for el in ET.parse(M + path).iter():
            for attr, value in el.attrib.items():
                if attr.startswith('on') and value != 'onCreate':
                    assert controller[value] is not None, (path, value)
                if value.startswith('$l10n_'):
                    assert value[6:] in L10N, value
            if el.get('id'):
                names = {x.get('name'): True for x in el.iter() if x.get('name')}
                controller[el.get('id')] = element(lua.table_from(names))
    lua.globals().WIRE = wire
    lua.execute(setup)
    for source in SOURCES:
        lua.execute(open(M + source).read())
    lua.execute('CropPrepPlanner:loadMap()')
    return lua


# --- single player: the page, the map and the settings ---
new_game().execute(r'''
local m=g_inGameMenu; local d,s=CropPrepPlanner.page,CropPrepPlanner.settingsDialog
local A,S=CropPrepPlannerStore.ACTION,CropPrepPlannerStore
-- the tab sits right after the map in every list the menu keeps
assert(m.pageFrames[2]==d and m.pagingElement.elements[2]==d and m.pagingElement.pages[2].element==d and #m.pageFrames==4 and tabIcon=="gui/menuIcon.dds")
CropPrepPlanner.open() assert(screen==InGameMenu and d.isShown and d.ingameMap.zones==4)
local names={} for i,r in ipairs(d.jobList.rows) do names[i]=r.name end
assert(table.concat(names,"|")=="Plow|Lime (pH)|Crop Cover|Cultivate|Plant Crop|Fertilize (Nitrogen)|Roll|Weeding")
-- standing on field 7; owned field first
assert(d.fieldId==7 and d.fieldSelector.state==3 and d.fieldSelector.texts[1]=="Field 2 (1 ha, owned)")
-- map crops only: no rice (not on map), no meadow (not sowable), mod crop present
assert(table.concat(d.cropSelector.texts,"|")=="No crop chosen|Barley|Hemp|Wheat")
d:onListSelectionChanged(nil,1,1)
d:onClickStatus() assert(d.jobList.rows[1].status=="To do" and d.fieldSelector.texts[3]:find("1 to do"))
d:onClickStatus() assert(d.jobList.rows[1].status=="Done")
d:onClickStatus() assert(d.jobList.rows[1].status=="-")
d:onDoubleClick(nil,1,2) assert(d.jobList.rows[2].status=="To do")
-- crop is sent once the player stops scrolling
local n=sent; d:onCropChanged(2) d:onCropChanged(3) d:onCropChanged(4) d:update(100) assert(sent==n)
d:refresh() assert(d.cropSelector.state==4)
d:update(400) assert(sent==n+1 and d.jobList.rows[5].name=="Plant Crop: Wheat" and d.cropSelector.state==4)
-- clicking the map selects the field and leaves the map where it is; empty land and gamepad presses do nothing
d.ingameMap.moved=nil; d.ingameMap.useMouse=true
d:onCropChanged(2) d:onClickMap(nil,205,5) assert(d.fieldId==2 and d.fieldSelector.state==1 and d.cropSelector.state==1 and d.jobList.rows[2].status=="-" and d.ingameMap.moved==nil)
assert(S.farms[1].plans[7].crop=="BARLEY" and S.farms[1].plans[2]==nil) -- unsent crop went to the field it was chosen for
d:onClickMap(nil,-900,0) assert(d.fieldId==2)
d.ingameMap.useMouse=false d:onClickMap(nil,700,0) assert(d.fieldId==2)
-- outlines: field 7 has jobs left (orange), field 2 is selected (green); 4 corners each
d:onDrawPostIngameMap(nil,MAP) assert(#lines==8 and lines[1]==1 and lines[8]==0.55)
-- picking from the list moves the map there
d:onFieldChanged(3) assert(d.fieldId==7 and d.ingameMap.moved)
-- settings: add, reorder, remove
d:onClickSettings()
TYPED="  Mulch "; s:onClickAdd() assert(#s.entryList.rows==9 and s.entryList.rows[9].name=="Mulch")
s:onListSelectionChanged(nil,1,9); s:onClickUp(); s:onClickUp()
assert(s.entryList.rows[7].name=="Mulch" and s.selectedIndex==7)
s:onClickDown() assert(d.jobList.rows[8].name=="Mulch")
TYPED="PLOW"; s:onClickAdd() assert(info==L10N.fp_nameRejected and #s.entryList.rows==9)
TYPED="   "; s:onClickAdd() assert(#s.entryList.rows==9)
s:onListSelectionChanged(nil,1,1); s:onClickUp() assert(s.entryList.rows[1].name=="Plow")
s:onListChanged(2) assert(#s.entryList.rows==0); s:onClickRemove(); s:onClickUp()
TYPED="Rice"; s:onClickAdd(); TYPED="Lavender"; s:onClickAdd(); info=nil; TYPED="wheat"; s:onClickAdd() assert(info)
s:onClickDown() assert(s.entryList.rows[1].name=="Lavender" and s.selectedIndex==2)
d:onCropChanged(5) d:update(500) assert(d.jobList.rows[5].name=="Plant Crop: Lavender")
-- save, wipe, load
FSCareerMissionInfo.saveToXMLFile({isValid=true,savegameDirectory="s"})
S.reset() S.load("s/FS25_CropPrepPlanner/cropPrepPlanner.xml") d:refresh()
assert(d.jobList.rows[2].status=="To do" and d.jobList.rows[5].name=="Plant Crop: Lavender" and d.jobList.rows[8].name=="Mulch" and S.farms[1].nextJobId==10)
-- removals clean plans; clear works; lists are capped
s:onListSelectionChanged(nil,1,1) s:onClickRemove() assert(S.farms[1].plans[7].crop=="")
S.apply(1,A.REMOVE_JOB,0,2,"") assert(S.farms[1].plans[7].jobs[2]==nil)
d:onClickClear() assert(S.farms[1].plans[7]==nil)
for i=1,80 do S.apply(1,A.ADD_JOB,0,0,"job"..i) end assert(#S.farms[1].jobs==50)
d:onFrameClose() assert(not d.isShown)
-- no farm: nothing can be changed and the page says why. no fields: the page still opens
FARM_OF[1]=0 d:onFrameOpen() assert(d.hintText.text==L10N.fp_noFarm) n=sent d:onClickStatus() assert(sent==n)
FARM_OF[1]=1 farmChanged() assert(d.hintText.text==L10N.fp_hint)
FIELDS={} d:refresh() assert(d.fieldId==nil and d.hintText.text==L10N.fp_noFields) d:onClickStatus() d:onCropChanged(1) d:onClickClear() d:centerMapOnField() d:onDrawPostIngameMap(nil,MAP)
''')

# --- German: default jobs are translated, typed ones are not, and either name counts as taken ---
new_game(texts=TEXTS['de']).execute(r'''
CropPrepPlanner.open() local d,s=CropPrepPlanner.page,CropPrepPlanner.settingsDialog d:onClickSettings()
TYPED="Mulch"; s:onClickAdd() assert(d.jobList.rows[1].name=="Pflügen" and s.entryList.rows[9].name=="Mulch")
TYPED="Walzen"; s:onClickAdd() TYPED="Roll"; s:onClickAdd() assert(#s.entryList.rows==9)
''')

# --- savegames: old location still loads, and nothing is written until the planner is used ---
new_game().execute(r'''
local S,save=CropPrepPlannerStore,FSCareerMissionInfo.saveToXMLFile
save({isValid=true,savegameDirectory="s"}) assert(next(FILES)==nil)
S.apply(1,S.ACTION.SET_JOB,7,1,"1") S.save("s/cropPrepPlanner.xml") S.reset()
CropPrepPlanner:loadMap() assert(S.farms[1].plans[7].jobs[1]==1)
S.apply(1,S.ACTION.SET_JOB,7,1,"2") save({isValid=true,savegameDirectory="s"})
CropPrepPlanner:loadMap() assert(S.farms[1].plans[7].jobs[1]==2)
''')

# --- multiplayer: a dedicated server, two players on farm 1, one on farm 2, and a late joiner on farm 1 ---
server = new_game('g_dedicatedServer={} g_localPlayer=nil')
assert server.eval('CropPrepPlanner.page') is None  # no screen on a dedicated server
clients = {}


def take(lua):
    q = lua.globals().Q
    items = [(e[1], e[2]) for e in q.values()]
    lua.execute('Q={}')
    return items


def deliver(lua, items, event, connection):
    lua.globals().Q = lua.table_from([lua.table_from(i) for i in items])
    lua.execute(f'{event}.emptyNew():readStream(1,{connection}) assert(#Q==0)')


def to_server(user):
    def send():
        items = take(clients[user][0])
        deliver(server, items, 'CropPrepPlannerActionEvent', '{user=%d,getIsServer=function() return false end}' % user)
    return send


def broadcast():
    items = take(server)
    for lua, _ in clients.values():
        deliver(lua, items, 'CropPrepPlannerStateEvent', '{getIsServer=function() return true end}')


def join(user, farm):
    lua = new_game(f'g_server=nil g_currentMission.playerUserId={user} FARM_OF={{[{user}]={farm}}} '
                   'g_client={getServerConnection=function() return {sendEvent=function(_,e) e:writeStream(1) SEND() end} end}')
    server.execute(f'FARM_OF[{user}]={farm}')
    clients[user] = (lua, farm)
    lua.globals().SEND = to_server(user)
    server.globals().SYNC = lambda: deliver(
        lua, take(server), 'CropPrepPlannerStateEvent', '{getIsServer=function() return true end}')
    server.execute('FSBaseMission.sendInitialClientState({},{sendEvent=function(_,e) e:writeStream(1) SYNC() end})')
    lua.execute('CropPrepPlanner.open() P=CropPrepPlanner.page')
    return lua


server.globals().BROADCAST = broadcast
anna, ben, cara = join(11, 1), join(12, 1), join(21, 2)
anna.execute('P:onDoubleClick(nil,1,1) P:onCropChanged(4) P:update(500)')
seen = 'return P.jobList.rows[1].status..","..P.jobList.rows[5].name'
assert anna.execute(seen) == ben.execute(seen) == 'To do,Plant Crop: Wheat'  # live on both open pages
assert cara.execute(seen) == '-,Plant Crop'  # the other farm keeps its own plan
# both mark the same job done before either hears back: it stays done
ben.execute('CropPrepPlanner.request(CropPrepPlannerStore.ACTION.SET_JOB,7,1,"2")')
anna.execute('CropPrepPlanner.request(CropPrepPlannerStore.ACTION.SET_JOB,7,1,"2")')
assert anna.execute(seen) == ben.execute(seen) == 'Done,Plant Crop: Wheat'
# settings travel too, and work on different fields does not overwrite each other
ben.execute('TYPED="Mulch" CropPrepPlanner.settingsDialog:onOpen() CropPrepPlanner.settingsDialog:onClickAdd()')
anna.execute('P:onFieldChanged(1) P:onDoubleClick(nil,1,2)')
ben.execute('P:onDoubleClick(nil,1,9)')
dan = join(13, 1)
for lua in (server, anna, ben, dan):
    lua.execute('local f=CropPrepPlannerStore.farms[1] assert(#f.jobs==9 and f.jobs[9].name=="Mulch" and f.plans[2].jobs[2]==1 and f.plans[7].jobs[9]==1 and f.plans[7].jobs[1]==2 and f.plans[7].crop=="WHEAT")')
assert dan.execute(seen) == 'Done,Plant Crop: Wheat'
# the server saves for everyone
server.execute('FSCareerMissionInfo.saveToXMLFile({isValid=true,savegameDirectory="s"}) CropPrepPlannerStore.reset() CropPrepPlannerStore.load("s/FS25_CropPrepPlanner/cropPrepPlanner.xml") assert(CropPrepPlannerStore.farms[1].plans[7].jobs[1]==2)')

# --- the server only accepts valid changes, for the sender's own farm ---
server.execute(r'''
BROADCAST=function() Q={} end
local A,S=CropPrepPlannerStore.ACTION,CropPrepPlannerStore
local function send(u,...) CropPrepPlannerActionEvent.new(...):writeStream(1) CropPrepPlannerActionEvent.emptyNew():readStream(1,{user=u,getIsServer=function() return false end}) end
FARM_OF[99]=0
local n=sent
send(99,A.SET_JOB,7,1,"1") send(nil,A.SET_JOB,7,1,"1")
send(21,A.SET_JOB,999,1,"1") send(21,A.SET_JOB,7,77,"1") send(21,A.SET_JOB,7,1,"5") send(21,A.SET_JOB,7,1,"x")
send(21,A.SET_CROP,7,0,"NOPE") send(21,99,0,0,"") send(21,A.ADD_JOB,0,0,string.rep("x",500)) assert(sent==n)
send(21,A.SET_JOB,7,1,"1") assert(sent==n+1 and S.farms[2].plans[7].jobs[1]==1 and S.farms[1].plans[7].jobs[1]==2)
for _=1,100 do send(21,A.SET_JOB,7,1,"1") end assert(warned and sent<n+70)
-- state sent by a client is ignored
CropPrepPlannerStateEvent.new(1):writeStream(1) local cur=S.farms[1]
CropPrepPlannerStateEvent.emptyNew():readStream(1,{getIsServer=function() return false end}) assert(S.farms[1]==cur)
''')
print('all passed')
