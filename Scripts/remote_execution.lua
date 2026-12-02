-- Local Combat reach and weapon-source animation registration. Keep shared
-- assets unchanged and restore only this local component's original source.
local M={}
local MECHANIC='/PBZCombatAsset/Config/GlobalConfig_Mechanic.GlobalConfig_Mechanic'
local WEAPON='/PBZCombatAsset/ActorData/Players/Hun/Weapon/HeiMoShang/Weapon_Hun_HeiMoShang.Weapon_Hun_HeiMoShang'
local COMBAT='Execution.Type.Combat'
local REMOTE_COMBAT='Execution.Type.CombatFar'
local EQUIP='Weapon.Type.HeiMoShang'
local FAR='Execution.Volume.RemoteSphere'
local EXE='/PBZCombatAsset/ActorData/Players/Hun/Abilities/HeiMoShang/ExE/'
local function tag(t)return {TagName=FName(t)}end
local function container(names,parents)
    local out={GameplayTags={},ParentTags={}};local seen={}
    for _,name in ipairs(parents or{})do out.ParentTags[#out.ParentTags+1]=tag(name);seen[name]=true end
    for _,name in ipairs(names)do
        out.GameplayTags[#out.GameplayTags+1]=tag(name)
        local parent=name:match('^(.*)%.[^.]+$')
        while parent do
            if not seen[parent]then seen[parent]=true;out.ParentTags[#out.ParentTags+1]=tag(parent)end
            parent=parent:match('^(.*)%.[^.]+$')
        end
    end
    return out
end
function M.new(N)
    local s={callbacks={},installed={},serial=0}
    local function same(a,b)return N.valid(a)and N.valid(b)and a:GetAddress()==b:GetAddress()end
    local function copyTags(o,field,extra)
        local r=N.read(o,field);local names={table.unpack(r.tags)}
        if not extra then
            -- Near entries must preserve even the original parent cache exactly.
            local out={GameplayTags={},ParentTags={}}
            for i,name in ipairs(names)do out.GameplayTags[i]=tag(name)end
            for i,name in ipairs(r.parents)do out.ParentTags[i]=tag(name)end
            return out
        end
        if extra then
            local found=false;for _,name in ipairs(names)do if name==extra then found=true end end
            if not found then names[#names+1]=extra end
        end
        return container(names,r.parents)
    end
    local function query(q)
        local dictionary,stream={},{}
        for i=1,#q.TagDictionary do dictionary[i]=tag(N.text(N.unwrap(q.TagDictionary[i]).TagName))end
        for i=1,#q.QueryTokenStream do stream[i]=N.unwrap(q.QueryTokenStream[i])end
        return {TokenStreamVersion=q.TokenStreamVersion,TagDictionary=dictionary,QueryTokenStream=stream,
            UserDescription=N.text(q.UserDescription),AutoDescription=N.text(q.AutoDescription)}
    end
    local function condition(original)
        assert(N.text(original.ExecutionType.TagName)==COMBAT,'remote execution refuses another execution type')
        assert(N.text(original.ExecutionVolume.TagName)=='Execution.Volume.SmallSphere'
            and N.text(original.ExcludedVolume.TagName)=='None','native Combat volume baseline changed')
        -- Separate native types prevent near-only pairs from becoming eligible
        -- simply because the far target widget is available.
        return {ExecutionType=tag(REMOTE_COMBAT),ExecutionVolume=tag(FAR),ExcludedVolume=tag('Execution.Volume.SmallSphere'),
            ExecutorRequiredTags=copyTags(original,'ExecutorRequiredTags',EQUIP),
            ExecutorIgnoredTags=copyTags(original,'ExecutorIgnoredTags'),
            TargetRequiredTags=copyTags(original,'TargetRequiredTags'),
            TargetIgnoredTags=copyTags(original,'TargetIgnoredTags'),
            TargetTagQuery=query(original.TargetTagQuery),
            TargetWidgetHiddenTags=copyTags(original,'TargetWidgetHiddenTags'),FactionTarget=original.FactionTarget}
    end
    local function entries()
        local cfg=N.find(MECHANIC);assert(N.valid(cfg),'native mechanic config unavailable')
        local farRadius
        cfg['Execution Volumes']:ForEach(function(k,v)
            if N.text(k:get().TagName)==FAR then
                local volume=v:get();assert(volume.ShapeType==0,'native far execution volume is not a sphere')
                farRadius=volume.Radius
            end
        end)
        assert(farRadius==2000,'native 20m remote execution radius changed')
        local out={}
        cfg['Execution Conditions Map']:ForEach(function(k,v)
            if N.text(k:get())=='Execution'then
                local conditions=v:get().Conditions
                for i=1,#conditions do
                    local row=N.unwrap(conditions[i])
                    if N.text(row.ExecutionType.TagName)==COMBAT then
                        -- Native Channel is FName, although SDK TypeScript calls
                        -- it string. UE4SS's NameProperty setter dereferences a
                        -- userdata without a type check; a Lua string can crash.
                        out[#out+1]={Channel=FName('Execution'),Condition=condition(row)}
                    end
                end
            end
        end)
        assert(#out==1,'expected exactly one native Combat condition')
        return out
    end
    local function busy(component)
        local info=component.CurrentExecutionInfo
        -- Completed executions can retain both actor refs. A negative native
        -- StartTime is idle; zero without actor refs is also a valid idle state.
        if type(info.StartTime)=='number'and info.StartTime<0 then return false end
        return N.valid(info.Target)or N.valid(info.Executor)
    end
    local function current(c)
        if not c or not c.alive or not c.eligible then return end
        local config=N.currentMainWeapon(c,WEAPON)
        if N.valid(config)then return config end
    end
    local function canRestoreOriginal(r)
        local c=N.context()
        if not c or c.scope~=r.scope then return false end
        local config=current(c)
        if not same(config,r.original)then return false end
        local cls=N.find('/Script/PBZCombatAsset.PBZExecutionComponent')
        if not N.valid(cls)then return false end
        return same(c.pawn:GetComponentByClass(cls),r.component)
    end
    function s:restore()
        local r=self.record;if not r then return true end
        r.cleaning=true
        if not N.valid(r.component)or N.path(r.component)~=r.componentPath then self.record=nil;return true end
        if busy(r.component)then return false end
        local errors={};local restored=false
        -- Try both owned removals even if either one fails. Keep each unfinished
        -- step in the ledger; never re-register while the old far condition remains.
        if r.conditionsAttempted then
            local ok,err=pcall(function()
                if N.valid(r.source)and N.path(r.source)==r.sourcePath then r.component:UnregisterExecutionConditions(r.source)end
                r.conditionsAttempted=false
            end)
            if not ok then errors[#errors+1]='conditions: '..tostring(err)end
        end
        if r.poolAttempted then
            local ok,err=pcall(function()
                assert(N.valid(r.original)and N.path(r.original)==r.originalPath,'original weapon source identity lost')
                r.component:UnregisterExecutionAnims(r.original)
                if not r.conditionsAttempted and canRestoreOriginal(r)then
                    r.component:RegisterExecutionAnims(r.original,r.original.ExecutionAnims,0)
                    restored=true
                end
                -- A failed condition removal still needs another cleanup pass;
                -- it must not result in a lost original-pool restoration step.
                if not r.conditionsAttempted then r.poolAttempted=false end
            end)
            if not ok then errors[#errors+1]='animations: '..tostring(err)end
        end
        if #errors>0 then error(table.concat(errors,' | '))end
        self.record=nil
        N.log('REMOTE EXECUTION removed: own condition/pool cleanup complete; original re-registered='..tostring(restored))
        return true
    end
    function s:stop(reason)
        if not self.stopped then N.log('REMOTE EXECUTION stopped; owned cleanup will retry: '..tostring(reason))end
        self.stopped=true
        self:restore()
    end
    local function hook(path,fn)
        if s.installed[path]then return end
        if not N.find(path)then return end
        local callback=function(...)
            if s.stopped then return end
            local ok,err=pcall(fn,...)
            if not ok then local clean,why=pcall(function()s:stop(err)end)
                if not clean then N.log('REMOTE EXECUTION recovery pending: '..tostring(why))end
            end
        end
        s.callbacks[#s.callbacks+1]=callback
        RegisterHook(path,callback);s.installed[path]=true
    end
    local function copyPairs(config)
        assert(#config.ExecutionAnims==3,'black weapon execution pool baseline changed')
        local function snapshot(row,kind,extra)
            return {Channel=FName('Execution'),ExecutionType=tag(kind),
                ExecutionAbility=row.ExecutionAbility,ExecutedAbility=row.ExecutedAbility,
                ExecutorRequiredTags=copyTags(row,'ExecutorRequiredTags',extra),
                ExecutorIgnoredTags=copyTags(row,'ExecutorIgnoredTags'),
                TargetRequiredTags=copyTags(row,'TargetRequiredTags'),TargetIgnoredTags=copyTags(row,'TargetIgnoredTags'),
                bRequiresNavigation=row.bRequiresNavigation,bRequiresEquippedWeapon=row.bRequiresEquippedWeapon,
                ContinuousExecutionTargetingType=tag(N.text(row.ContinuousExecutionTargetingType.TagName))}
        end
        local selected={}
        for i,suffix in ipairs({'01','02','04'})do
            local row=N.unwrap(config.ExecutionAnims[i])
            local executor=EXE..'GA_Hun_BEx_HeiMoShang_M_'..suffix..'.GA_Hun_BEx_HeiMoShang_M_'..suffix..'_C'
            local target=EXE..'GA_Hun_BEd_HeiMoShang_M_'..suffix..'.GA_Hun_BEd_HeiMoShang_M_'..suffix..'_C'
            assert(N.path(row.ExecutionAbility)==executor and N.path(row.ExecutedAbility)==target,
                'black weapon execution pair baseline changed: '..suffix)
            assert(N.text(row.Channel)=='Execution'and N.text(row.ExecutionType.TagName)==COMBAT,
                'black weapon execution type changed')
            selected[i]=snapshot(row,COMBAT,EQUIP)
        end
        selected[4]=snapshot(N.unwrap(config.ExecutionAnims[1]),REMOTE_COMBAT,EQUIP)
        return selected
    end
    function s:update(c)
        if self.stopped then self:restore();return end
        if self.record and self.record.cleaning then self:restore();return end
        local equipped=current(c)
        if not equipped then self:restore();return end
        local cls=N.find('/Script/PBZCombatAsset.PBZExecutionComponent')
        if not N.valid(cls)then self:restore();return end
        local component=c.pawn:GetComponentByClass(cls)
        if not N.valid(component)then self:restore();return end
        if self.record and(self.record.scope~=c.scope or not same(self.record.component,component)
            or not same(self.record.original,equipped)
            or not N.valid(self.record.source)or N.path(self.record.component)~=self.record.componentPath
            or N.path(self.record.source)~=self.record.sourcePath)then
            if not self:restore()then return end
        end
        if not self.record then
            if busy(component)then return end
            N.log('REMOTE EXECUTION setup: snapshot native Combat condition')
            local rows=entries() -- Copy borrowed native fields before construction/calls.
            local original=equipped -- already verified in the active main slot
            assert(N.valid(original),'black weapon config unavailable')
            local pairs=copyPairs(original)
            self.serial=self.serial+1
            N.log('REMOTE EXECUTION setup: construct private condition holder')
            -- Blank private holder: never overwrite the shared weapon asset.
            local source=StaticConstructObject(original:GetClass(),c.pawn,
                FName('PBZHeiMoShang_RemoteExecution_'..self.serial),EObjectFlags.RF_Transient)
            assert(N.valid(source)and same(source:GetOuter(),c.pawn),'private execution source construction failed')
            source.ExecutionConditions:Empty()
            N.log('REMOTE EXECUTION setup: write outer entry; Channel uses FName')
            source.ExecutionConditions[1]=rows[1]
            assert(#source.ExecutionConditions==1,'private condition array construction failed')
            local check=N.unwrap(source.ExecutionConditions[1]).Condition
            -- Installed UE4SS drops nested table->TArray contents during an outer
            -- struct assignment. Fill every nested array after outer allocation,
            -- as in mixed_deflect's measured native-array workaround.
            local intended=rows[1].Condition
            N.log('REMOTE EXECUTION setup: copy nested filters and target query')
            for _,field in ipairs({'ExecutorRequiredTags','ExecutorIgnoredTags','TargetRequiredTags','TargetIgnoredTags','TargetWidgetHiddenTags'})do
                local names,parentNames={},{}
                for i,v in ipairs(intended[field].GameplayTags)do names[i]=N.text(v.TagName)end
                for i,v in ipairs(intended[field].ParentTags)do parentNames[i]=N.text(v.TagName)end
                N.write(check,field,names,parentNames)
                local actual=N.read(check,field)
                assert(#actual.tags==#names and #actual.parents==#parentNames,'execution tag container copy lost data: '..field)
                for i,name in ipairs(names)do assert(actual.tags[i]==name,'execution target/equip filter copy mismatch')end
                for i,name in ipairs(parentNames)do assert(actual.parents[i]==name,'execution condition parent filter mismatch')end
            end
            local nativeQuery=check.TargetTagQuery
            nativeQuery.TagDictionary:Empty();nativeQuery.QueryTokenStream:Empty()
            for i,value in ipairs(intended.TargetTagQuery.TagDictionary)do nativeQuery.TagDictionary[i]=value end
            for i,value in ipairs(intended.TargetTagQuery.QueryTokenStream)do nativeQuery.QueryTokenStream[i]=value end
            assert(#nativeQuery.TagDictionary==#intended.TargetTagQuery.TagDictionary
                and #nativeQuery.QueryTokenStream==#intended.TargetTagQuery.QueryTokenStream,'execution query copy lost data')
            for i,value in ipairs(intended.TargetTagQuery.TagDictionary)do
                assert(N.text(N.unwrap(nativeQuery.TagDictionary[i]).TagName)==N.text(value.TagName),'execution target query dictionary mismatch')
            end
            for i,value in ipairs(intended.TargetTagQuery.QueryTokenStream)do
                assert(N.unwrap(nativeQuery.QueryTokenStream[i])==value,'execution target query byte mismatch')
            end
            assert(N.text(check.ExecutionType.TagName)==REMOTE_COMBAT and N.text(check.ExecutionVolume.TagName)==FAR,
                'private remote condition readback failed')
            local required=N.read(check,'ExecutorRequiredTags').tags;local equipped=false
            for _,name in ipairs(required)do if name==EQUIP then equipped=true end end
            assert(equipped,'private condition lost black weapon equip restriction')
            N.log('REMOTE EXECUTION setup: build original near pool + M_01-only far pool')
            source.ExecutionAnims:Empty()
            for i,pair in ipairs(pairs)do source.ExecutionAnims[i]=pair end
            assert(#source.ExecutionAnims==4,'private split execution pool construction failed')
            -- Do not hold element wrappers across outer-array reallocations.
            for i,pair in ipairs(pairs)do
                local entry=N.unwrap(source.ExecutionAnims[i])
                for _,field in ipairs({'ExecutorRequiredTags','ExecutorIgnoredTags','TargetRequiredTags','TargetIgnoredTags'})do
                    local names,parentNames={},{}
                    for j,v in ipairs(pair[field].GameplayTags)do names[j]=N.text(v.TagName)end
                    for j,v in ipairs(pair[field].ParentTags)do parentNames[j]=N.text(v.TagName)end
                    N.write(entry,field,names,parentNames)
                    local actual=N.read(entry,field)
                    assert(#actual.tags==#names,'split execution pool filters lost')
                    assert(#actual.parents==#parentNames,'split execution pool parents lost')
                    for j,name in ipairs(names)do assert(actual.tags[j]==name,'split execution pool filter mismatch')end
                    for j,name in ipairs(parentNames)do assert(actual.parents[j]==name,'split execution parent filter mismatch')end
                end
                assert(N.path(entry.ExecutionAbility)==N.path(pair.ExecutionAbility)
                    and N.path(entry.ExecutedAbility)==N.path(pair.ExecutedAbility)
                    and N.text(entry.ExecutionType.TagName)==N.text(pair.ExecutionType.TagName),
                    'split execution pair/type readback failed')
            end
            self.record={component=component,source=source,scope=c.scope,
                original=original,originalPath=N.path(original),poolAttempted=true,conditionsAttempted=false,
                componentPath=N.path(component),sourcePath=N.path(source)} -- own rollback before registration
            component:UnregisterExecutionAnims(original)
            component:RegisterExecutionAnims(original,source.ExecutionAnims,0)
            -- Recheck before exposing the new far-selection condition.
            assert(canRestoreOriginal(self.record),'current weapon changed before execution condition registration')
            self.record.conditionsAttempted=true
            N.log('REMOTE EXECUTION setup: register local native conditions')
            component:RegisterExecutionConditions(source,source.ExecutionConditions)
            N.log('REMOTE EXECUTION READY: near Combat original M_01/M_02/M_04; far CombatFar 300..2000 M_01 only; native target compatibility checks retained')
        end
        -- Observes actual native selection; does not force activation or move actors.
        hook('/Script/SGameExecution.ExecutionComponent:PlayExactExecution',function(context,dataParam,target)
            local current=N.context();local ec=N.unwrap(context);local actor=N.unwrap(target)
            if not current or not N.valid(current.pawn)or not N.valid(actor)then return end
            local playerComponent=current.pawn:GetComponentByClass(cls)
            if not same(ec,playerComponent)then return end
            local distance=current.pawn:GetDistanceTo(actor)
            local data=N.unwrap(dataParam)
            local active=N.currentMainWeapon(current)
            N.log(string.format('REMOTE EXECUTION selected: weapon=%s eligible=%s target=%s distance=%.3f executor=%s executed=%s; native paired playback',
                N.valid(active)and N.path(active)or'n/a',tostring(current.eligible==true),N.path(actor),distance,
                data and N.path(data.ExecutionAbility)or'n/a',data and N.path(data.ExecutedAbility)or'n/a'))
        end)
    end
    return s
end
return M
