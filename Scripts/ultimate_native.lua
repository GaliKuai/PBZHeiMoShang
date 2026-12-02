-- Scoped native input/effect adapter. Does not borrow any original attribute as currency.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local C1='GA_Hun_HeiMoShang_C1_C'
local BUFF='CharacterState.AbilityState.HeiMoShang.Buff'
local ART='Ability.Action.Hun.CombatArt.Atk01'
local GE='/PBZCombatAsset/ActorData/Players/Hun/Weapon/HeiMoShang/GE_Hun_HeiMoShang_Buff.GE_Hun_HeiMoShang_Buff_C'
local COST='/PBZCombatAsset/Prototypes/Abilities/Base/BP_CombatArt_Base.BP_CombatArt_Base_C:GetUltimateChargeCost'
local PLAY='/Script/LegoAbility.LegoAbility:PlayTimeline'
local function attempt(fn)local ok,v=pcall(fn);if ok then return v end end
function M.new(N,model)
    local s={model=model,plans={},markers={},tried={},patches={},pendingDodges={},callbacks={},cursor=1,nextScan=0,ready=false,stopped=false}
    local function get(o,k)return attempt(function()return o[k]end)end
    local function object(o)
        o=N.unwrap(o)
        local t=attempt(function()return o:type()end)
        if t=='FWeakObjectPtr'then o=attempt(function()return o:Get()end)end
        if N.valid(o)then return o end
    end
    local function same(a,b)a=object(a);b=object(b);return a and b and a:GetAddress()==b:GetAddress()end
    local function ref(o)return {object=o,address=o:GetAddress(),path=N.path(o)}end
    local function resolve(r)
        if r and N.valid(r.object)and r.object:GetAddress()==r.address and N.path(r.object)==r.path then return r.object end
    end
    local function tag(t)return {TagName=FName(t)}end
    local function tagText(t)return attempt(function()return N.text(t.TagName)end)end
    local function own(a,c)
        return c and object(a)and same(attempt(function()return a:GetAvatarActorFromActorInfo()end),c.pawn)
    end
    local function identity(a,c)return c.scope..'/'..a:GetAddress()..'#'..tostring(a.ActivationCount)end
    local function effectActive(c)return c.eligible and c.alive and c.asc:GetGameplayTagCount(tag(BUFF))>0 end
    local function fieldBullet(f)return object(get(f,'Bullet'))or object(get(f,'SourceBullet'))end
    local function frameType(f,channel)
        local a=object(get(f,'SourceAction'));local t=a and get(a,'DeflectBulletType')
        if type(t)=='number'then return t end
        local b=fieldBullet(f)
        if b and attempt(function()return b:HasTag(tag('Bullet.Tag.Feature.Deflect.CanDodgeAfterDeflect'),false)end)then return 2 end
        if channel=='red'then return 3 end -- native Dodge-frame path, not ordinary Dodge input
    end
    local function frameId(f,c,handle)
        local b=fieldBullet(f);if not b then return end
        return c.scope..'/hit/'..b:GetAddress()..'/'..tostring(handle or'')..'/'..string.format('%.2f',get(f,'HitGameTime')or 0)
    end
    local function lib(p)return assert(N.find('/Script/'..p),'ultimate API missing: '..p)end
    local function gas()return lib('GameplayAbilities.Default__AbilitySystemBlueprintLibrary')end
    s.effects=dofile(dir..'ultimate_effects.lua').new(N)
    local function cleanLease()s.effects:clear('context cleanup')end
    local function restorePatches()
        for key,r in pairs(s.patches)do
            local a=resolve(r.action);local owner=resolve(r.ability)
            if not a or not owner then s.patches[key]=nil
            elseif not owner.bIsActive then
                local req=a.ActivationRequirements;local current=N.read(req,'IgnoreTags')
                if #current.tags==1 and current.tags[1]==ART then N.write(req,'IgnoreTags',r.old.tags,r.old.parents)end
                s.patches[key]=nil
            end
        end
    end
    function s:stop(why)
        if not self.stopped then self.stopped=true;N.log('ULTIMATE stopped; base features remain: '..tostring(why))end
        local errors={}
        for _,fn in ipairs({cleanLease,restorePatches,function()self.pendingDodges={};self.model:context(self.scope,false,false)end})do
            local ok,err=pcall(fn);if not ok then errors[#errors+1]=tostring(err)end
        end
        assert(#errors==0,table.concat(errors,' | '))
    end
    local function touch()
        local c=N.context()
        if not c then
            model:context(nil,false,false)
            s.scope=nil;s.plans={};s.markers={};s.tried={};s.pendingDodges={};s.ready=false;s.pendingSWT=nil;s.lastDefense=nil
            cleanLease();return
        end
        if s.scope~=c.scope then
            cleanLease();restorePatches();s.scope=c.scope;s.c1=nil;s.blue=nil;s.red=nil;s.cursor=1;s.nextScan=0
            s.plans={};s.markers={};s.tried={};s.pendingDodges={};s.ready=false;s.lastDefense=nil;s.pendingSWT=nil
        end
        if not c.alive or not c.eligible then
            if not c.alive or not s.effects.rebirth then cleanLease()end
            s.plans={};s.markers={};s.tried={};s.pendingDodges={};s.lastDefense=nil
            if not c.alive then s.pendingSWT=nil end
        end
        model:context(c.scope,c.eligible,c.alive)
        return c
    end
    local function award(c,kind,key,color,automatic,source)
        if not c or not c.eligible or not c.alive or not key then return end
        if kind=='switch_perfect'or kind=='perfect_dodge'then
            local last=s.lastDefense
            if last and last.kind~=kind and last.source and source==last.source and c.now-last.time<=0.05 then return end
            s.lastDefense={kind=kind,source=source,time=c.now}
        end
        local ok,delta=model:award{kind=kind,key=key,color=color,automatic=automatic,confirmed=true}
        if ok then N.log('BLACK SHACHI gain '..kind..' delta='..delta..' count='..model.value..'/4')end
        return ok,delta
    end
    local function patchExit(a)
        if a.bIsActive then return end
        for _,name in ipairs({'Main','Exit'})do
            local timeline=a[name];assert(N.valid(timeline),'ultimate timeline missing: '..name)
            assert(same(timeline:GetOuter(),a),'ultimate refuses shared '..name..' timeline')
            local found=0
            for i=1,#timeline.Actions do local action=object(N.unwrap(timeline.Actions[i]).Action)
                local isMain=action and name=='Main'and N.class(action)=='GAA_GameplayEffectFrame_C'and N.path(action['Gameplay Effect Class'])==GE
                local isExit=action and name=='Exit'and N.class(action)=='GAA_RemoveGameplayEffect_C'and N.path(action['Gameplay Effect'])==GE
                if isMain or isExit then
                    found=found+1;local key=action:GetAddress()..'@'..N.path(action)
                    if not s.patches[key]then
                        local req=action.ActivationRequirements;local old=N.read(req,'IgnoreTags')
                        assert(#old.tags==0 and #req.RequireTags.GameplayTags==0 and #req.TagQuery.QueryTokenStream==0,'ultimate effect event baseline changed')
                        s.patches[key]={action=ref(action),ability=ref(a),old=old}
                        N.write(req,'IgnoreTags',{ART});assert(N.read(req,'IgnoreTags').tags[1]==ART)
                        N.log('ULTIMATE '..name..' original effect event replaced by owned duration coordinator')
                    end
                end
            end
            assert(found==1,'ultimate expected one '..name..' original effect event')
        end
    end
    local function hook(path,fn,post,optional)
        if not N.find(path)then
            if optional then return false end
            error('ultimate hook function not loaded: '..path)
        end
        local function safe(f)
            local wrapper=function(...)
                if s.stopped then return end
                local ok,value=pcall(f,...)
                if not ok then local recovered,err=pcall(function()s:stop(value)end);if not recovered then N.log('ULTIMATE recovery error: '..tostring(err))end;return end
                return value
            end
            s.callbacks[#s.callbacks+1]=wrapper;return wrapper
        end
        RegisterHook(path,safe(fn),post and safe(post)or nil)
        return true
    end
    function s:install()
        if self.installed then return end
        hook(COST,function(context,outCost)
            local a=object(context)
            if s.probe and a and same(a,s.probe.ability)then
                s.probe.called=true;s.probe.original=N.unwrap(outCost)
                outCost:set(0);assert(N.unwrap(outCost)==0,'cost output zero write failed');s.probe.written=true;return
            end
            local c=touch()
            if not s.ready or not c or not c.eligible or not c.alive or not a or N.class(a)~=C1 or not own(a,c)or not a.bIsActive then return end
            local id=identity(a,c);local p=s.plans[id]
            if p and p.failed then return end
            if not p then
                local pure=c.pawn.AttributeSetBase.UltimateChargeCount.CurrentValue
                local token=model:reserve(pure,id);if not token then return end
                p={token=token,ability=ref(a),created=c.now,pureBefore=pure};s.plans[id]=p
                N.log('ULTIMATE plan '..token.route..' pureCost='..token.pureCost..' blackReserved='..token.blackReserved)
            end
            outCost:set(p.token.pureCost);assert(N.unwrap(outCost)==p.token.pureCost,'ultimate cost output readback mismatch')
            p.queries=(p.queries or 0)+1
        end)
        hook(PLAY,function(context,timeline,rate,sync,start)
            local a=object(context);local c=touch()
            if not c or not a or N.class(a)~=C1 or not own(a,c)or not c.eligible then return end
            local p=s.plans[identity(a,c)];if not p or p.started then return end
            local original=object(timeline)
            if not original or (not same(original,a.Main)and not same(original,a.Exit))then model:resolve(p.token,false);p.failed=true;return end
            local target=p.token.route=='Exit'and a.Exit or a.Main
            assert(N.valid(target),'ultimate target timeline missing')
            timeline:set(target);start:set(p.token.route=='Exit'and .6 or .2)
            assert(same(object(timeline),target),'ultimate timeline argument write failed')
            p.requested=ref(target)
        end,function(context,timeline)
            local a=object(context);local c=touch()
            if not c or not a or N.class(a)~=C1 or not own(a,c)then return end
            local p=s.plans[identity(a,c)];if not p or p.started or not p.requested then return end
            local target=resolve(p.requested)
            assert(target and same(object(timeline),target)and a:IsPlayingTimeline(target),'ultimate requested timeline did not start')
            local pureNow=c.pawn.AttributeSetBase.UltimateChargeCount.CurrentValue
            if p.token.route=='Exit'then assert(pureNow>=p.pureBefore-.001,'free Exit consumed native pure shachi')end
            assert(model:resolve(p.token,true),'ultimate transaction commit failed');p.started=true
            local applied,err=pcall(function()s.effects:grant(c,p.token.route,a)end)
            if not applied then
                N.log('ULTIMATE empowerment error (resource stays active): '..tostring(err))
                local cleaned,why=pcall(cleanLease)
                if not cleaned then N.log('ULTIMATE empowerment cleanup error: '..tostring(why))end
            end
            N.log('ULTIMATE '..p.token.route..' CONFIRMED pure='..p.pureBefore..'->'..pureNow..' black='..model.value..'/4 queries='..tostring(p.queries))
        end)
        -- Remaining success and native auto-defense hooks are below.
        self.retrySpecialDodgeHook=dofile(dir..'ultimate_events.lua').install(self,N,hook,touch,object,own,tag,tagText,fieldBullet,frameType,frameId,award,effectActive,identity,cleanLease)
        self.installed=true;N.log('ULTIMATE hooks installed; waiting for scalar output preflight')
    end
    function s:update(c)
        if self.stopped then cleanLease();restorePatches();return end
        c=touch();if not c or not c.alive then return end
        if not c.eligible then if self.effects.rebirth then self.effects:update(c)end;return end
        self:install()
        if self.drainPerfectDodges then self:drainPerfectDodges(c)end
        self.effects:update(c)
        if self.pendingSWT then local p=self.pendingSWT
            if c.now<=p.untilTime and c.scope==p.scope then award(c,'switch_perfect',p.key,nil,false,p.source)end
            self.pendingSWT=nil
        end
        for _,p in pairs(self.plans)do if not p.started and not p.failed and c.now-p.created>1 then model:resolve(p.token,false);p.failed=true end end
        for key,m in pairs(self.markers)do if c.now>m.untilTime then self.markers[key]=nil end end
        for key,r in pairs(self.tried)do if c.now-r.time>3 then self.tried[key]=nil end end
        for key,p in pairs(self.plans)do if c.now-p.created>30 and(p.started or p.failed)then self.plans[key]=nil end end
        if c.now<self.nextScan then return end;self.nextScan=c.now+.1
        if self.retrySpecialDodgeHook then self.retrySpecialDodgeHook()end
        local items=c.asc.ActivatableAbilities.Items;if #items==0 then return end
        if self.cursor>#items then self.cursor=1 end
        for _=1,math.min(16,#items)do
            local spec=N.unwrap(items[self.cursor]);local base=object(spec.Ability);local cls=base and N.class(base)
            if cls==C1 or cls=='BP_PlayerDeflectPassive_C'or cls=='BP_PerfectDodgePassive_C'then
                for _,field in ipairs({'NonReplicatedInstances','ReplicatedInstances'})do local list=spec[field]
                    for j=1,#list do local a=object(N.unwrap(list[j]));if a and own(a,c)then
                        if cls==C1 then self.c1=ref(a);patchExit(a)
                        elseif cls=='BP_PlayerDeflectPassive_C'then self.blue=ref(a)else self.red=ref(a)end
                    end end
                end
            end
            self.cursor=self.cursor+1;if self.cursor>#items then self.cursor=1;break end
        end
        local a=resolve(self.c1)
        if not self.ready and a and not a.bIsActive and resolve(self.blue)and resolve(self.red)then
            local before=c.pawn.AttributeSetBase.UltimateChargeCount.CurrentValue
            self.probe={ability=a};local p=self.probe
            -- Named non-const OutParm requires a table in this UE4SS build;
            -- the void function writes it under the reflected parameter name.
            local output={}
            local ok,err=pcall(function()a:GetUltimateChargeCost(output)end);self.probe=nil
            assert(ok,err);assert(p.called and p.written and p.original>=1,'ultimate scalar out hook self-test failed')
            assert(output['Ultimate Charge Cost']==0,'ultimate scalar output table self-test failed')
            assert(c.pawn.AttributeSetBase.UltimateChargeCount.CurrentValue==before,'cost query self-test changed native resource')
            self.ready=true;N.log('ULTIMATE PREFLIGHT PASSED: real scalar out zero, no native resource changed; black shachi enabled')
        end
    end
    s._resolve=resolve;s._ref=ref -- only owned UObject identities; no borrowed structs escape hooks
    return s
end
return M
