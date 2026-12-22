# Runs the mod's Lua against a small stand-in for the game. Needs: pip install lupa==2.9
import os
import xml.etree.ElementTree as ET
from lupa.lua51 import LuaRuntime
M=os.path.join(os.path.dirname(__file__),'..','FS25_CropPrepPlanner','')
lua=LuaRuntime(unpack_returned_tuples=True)
for f in ['modDesc.xml','gui/guiProfiles.xml','gui/CropPrepPlannerDialog.xml','gui/CropPrepPlannerSettingsDialog.xml']: ET.parse(M+f)
lua.execute(r'''
function Class(t,p) t.superClass=function() return p end; setmetatable(t,{__index=p}); return {__index=t} end
function noop() end
Event={new=function(mt) return setmetatable({},mt) end}; InitEventClass=noop
MessageDialog={new=function(t,mt) return setmetatable({},mt) end,onOpen=noop,onClose=noop,onGuiSetupFinished=noop,close=function(s) s:onClose() end}
Logging={warning=function() warned=true end,error=error}
FarmManager={SPECTATOR_FARM_ID=0}; g_time=0; g_currentModDirectory=""; InputAction={}
Utils={appendedFunction=function(a,b) return function(...) if a then a(...) end b(...) end end,
 overwrittenFunction=function(a,b) return function(s,...) return b(s,a or noop,...) end end}
FSCareerMissionInfo={} FSBaseMission={} PlayerInputComponent={} addModEventListener=noop; FocusManager={setFocus=noop}
g_i18n={getText=function(_,k) assert(L10N[k],"missing text "..k) return L10N[k] end,formatArea=function(_,a) return a.." ha" end}
local function field(id,owned) return {getId=function() return id end,getName=function() return tostring(id) end,getAreaHa=function() return id/2 end,farmland={id=id,owner=owned}} end
FIELDS={field(1,0),field(2,1),field(7,0)}
g_fieldManager={getFields=function() return FIELDS end,getFieldById=function(_,i) for _,f in pairs(FIELDS) do if f:getId()==i then return f end end end}
g_farmlandManager={getFarmlandOwner=function(_,i) return g_fieldManager:getFieldById(i).farmland.owner end,
 getFarmlandAtWorldPosition=function() return {getField=function() return FIELDS[3] end} end}
local function ft(n,t,plane,seed) return {name=n,fillType={title=t},terrainDataPlaneId=plane,allowsSeeding=seed} end
g_fruitTypeManager={getFruitTypes=function() return {ft("WHEAT","Wheat",1,true),ft("BARLEY","Barley",2,true),ft("RICE","Rice",nil,true),ft("MEADOW","Meadow",3,false),ft("MODCROP","Hemp",4,true)} end}
g_farmManager={getFarmByUserId=function(_,u) return {farmId=u} end}
g_currentMission={playerUserId=1,missionInfo={savegameDirectory="s"},userManager={getUserByConnection=function(_,c) return c.user and {getId=function() return c.user end} end}}
g_localPlayer={rootNode=1,getCurrentVehicle=function() end}; getWorldTranslation=function() return 0,0,0 end
sent=0; g_server={broadcastEvent=function() sent=sent+1 end}
FILES={}; fileExists=function(p) return FILES[p]~=nil end
local X={}; X.__index=X
XMLFile={create=function(_,p) return setmetatable({p=p,d={}},X) end,load=function(_,p) return setmetatable({p=p,d=FILES[p]},X) end}
function X:setInt(k,v) assert(type(v)=="number") self.d[k]=v end; function X:setString(k,v) assert(type(v)=="string") self.d[k]=v end
function X:getInt(k) return self.d[k] end; X.getString=X.getInt; function X:save() FILES[self.p]=self.d end; X.delete=noop
function X:iterate(b,f) local i=0 while true do local k=b.."("..i..")" local hit=false for q in pairs(self.d) do if q:sub(1,#k)==k then hit=true end end if not hit then return end f(i+1,k) i=i+1 end end
Q={}; for _,t in pairs{"UInt8","Int32","String"} do _G["streamWrite"..t]=function(_,v) assert(v~=nil) table.insert(Q,{t,v}) end
 _G["streamRead"..t]=function() local e=table.remove(Q,1) assert(e[1]==t,"stream mismatch") return e[2] end end
YesNoDialog={show=function(f,t) f(t,true) end}; InfoDialog={show=function(m) info=m end}
TextInputDialog={show=function(f,t) f(t,TYPED,true) end}
local dlg; g_gui={loadProfiles=noop,getIsGuiVisible=function() return false end,D={},loadGui=function(s,p,n,c) s.D[n]=c WIRE(p,c) c:onGuiSetupFinished() end,showDialog=function(s,n) s.D[n]:onOpen() end}
''')
l10n={t.get('name'):t.find('en').text for t in ET.parse(M+'modDesc.xml').iter('text')}
lua.globals().L10N=lua.table_from(l10n)
make=lua.eval('''function(cells) local e={cells=cells} function e:setTexts(t) self.texts=t end function e:setState(i) self.state=i end
 function e:setDataSource(d) self.src=d end function e:setDelegate(d) self.del=d end function e:setSelectedIndex(i) self.sel=i self.del:onListSelectionChanged(self,1,i) end
 function e:reloadData() self.rows={} for i=1,self.src:getNumberOfItemsInSection(self,1) do local row={} 
  self.src:populateCellForItemInSection(self,1,i,{getAttribute=function(_,n) assert(cells[n],"no cell "..n) return {setText=function(_,t) assert(type(t)=="string") row[n]=t end} end}) self.rows[i]=row end end return e end''')
def wire(path,c):
    for el in ET.parse(M+path).iter():
        for a in ('onClick','onDoubleClick','onOpen','onClose'):
            if el.get(a): assert c[el.get(a)] is not None,(path,el.get(a))
        for v in el.attrib.values():
            if v.startswith('$l10n_'): assert v[6:] in l10n,v
        if el.get('id'): c[el.get('id')]=make(lua.table_from({x.get('name'):True for x in el.iter() if x.get('name')}))
lua.globals().WIRE=wire
srcs=[s.get('filename') for s in ET.parse(M+'modDesc.xml').iter('sourceFile')]
for s in srcs: lua.execute(open(M+s).read())
lua.execute(r'''
CropPrepPlanner:loadMap(); CropPrepPlanner.open()
local d,s=CropPrepPlanner.dialog,CropPrepPlanner.settingsDialog
local A,S=CropPrepPlannerStore.ACTION,CropPrepPlannerStore
-- requested order
local names={} for i,r in ipairs(d.jobList.rows) do names[i]=r.name end
assert(table.concat(names,"|")=="Plow|Lime (pH)|Crop Cover|Cultivate|Plant Crop|Fertilize (Nitrogen)|Roll|Weeding")
-- standing on field 7; owned field first
assert(d.fieldId==7 and d.fieldSelector.state==3 and d.fieldSelector.texts[1]=="Field 2 (1 ha, owned)")
-- map crops only: no rice (not on map), no meadow (not sowable), mod crop present
assert(table.concat(d.cropSelector.texts,"|")=="No crop chosen|Barley|Hemp|Wheat")
d:onListSelectionChanged(nil,1,1)
d:onClickStatus() assert(d.jobList.rows[1].status=="To do") assert(d.fieldSelector.texts[3]:find("1 to do"))
d:onClickStatus() assert(d.jobList.rows[1].status=="Done")
d:onClickStatus() assert(d.jobList.rows[1].status=="-")
d:onDoubleClick(nil,1,2) assert(d.jobList.rows[2].status=="To do")
d:onCropChanged(4) assert(d.jobList.rows[5].name=="Plant Crop: Wheat" and d.cropSelector.state==4)
d:onFieldChanged(1) assert(d.fieldId==2 and d.cropSelector.state==1 and d.jobList.rows[2].status=="-")
d:onFieldChanged(3)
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
assert(#s.entryList.rows==2) s:onClickDown() assert(s.entryList.rows[1].name=="Lavender" and s.selectedIndex==2)
assert(#d.cropSelector.texts==6) d:onCropChanged(5)
assert(d.jobList.rows[5].name=="Plant Crop: Lavender")
-- save, wipe, load
FSCareerMissionInfo.saveToXMLFile({isValid=true,savegameDirectory="s"})
S.reset() S.load("s/cropPrepPlanner.xml") d:refresh()
assert(d.jobList.rows[2].status=="To do" and d.jobList.rows[5].name=="Plant Crop: Lavender" and d.jobList.rows[8].name=="Mulch" and S.farms[1].nextJobId==10)
-- network round trip of the state
local before=S.farms[1]; CropPrepPlannerStateEvent.new(1):writeStream(1)
local e=CropPrepPlannerStateEvent.emptyNew(); e:readStream(1,{getIsServer=function() return true end})
assert(#Q==0 and S.farms[1]~=before and S.farms[1].plans[7].crop=="Lavender" and S.farms[1].plans[7].jobs[2]==1 and #S.farms[1].jobs==9)
CropPrepPlannerStateEvent.new(1):writeStream(1); local cur=S.farms[1]
CropPrepPlannerStateEvent.emptyNew():readStream(1,{getIsServer=function() return false end}) assert(S.farms[1]==cur)
-- client requests act on the sender's own farm only, spectators and bad input are refused
local function send(u,...) CropPrepPlannerActionEvent.new(...):writeStream(1) CropPrepPlannerActionEvent.emptyNew():readStream(1,{user=u,getIsServer=function() return false end}) end
send(2,A.CYCLE_JOB,7,1,"") assert(S.farms[2].plans[7].jobs[1]==1 and S.farms[1].plans[7].jobs[1]==nil)
send(0,A.CYCLE_JOB,7,1,"") assert(S.farms[0]==nil or S.farms[0].plans[7]==nil)
local n=sent; send(2,A.CYCLE_JOB,999,1,"") send(2,A.CYCLE_JOB,7,77,"") send(2,A.SET_CROP,7,0,"NOPE") send(2,99,0,0,"") send(2,A.ADD_JOB,0,0,string.rep("x",500)) assert(sent==n)
for _=1,100 do send(3,A.CYCLE_JOB,7,1,"") end assert(warned)
-- removals clean plans; clear works
s:onListSelectionChanged(nil,1,1) s:onClickRemove() assert(S.farms[1].plans[7].crop=="")
S.apply(1,A.REMOVE_JOB,0,2,"") assert(S.farms[1].plans[7].jobs[2]==nil)
d:onClickClear() assert(S.farms[1].plans[7]==nil)
for i=1,80 do S.apply(1,A.ADD_JOB,0,0,"job"..i) end assert(#S.farms[1].jobs==50)
''')
print('all passed')
