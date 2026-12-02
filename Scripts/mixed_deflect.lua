-- Instance-owned native GAA_DeflectFrame events. No Lua collision emulation.
local M={}
local function near(a,b)return type(a)=='number'and type(b)=='number'and math.abs(a-b)<0.00002 end
function M.new(N,plan)
    local s={rows={},cursor=1,serial=0,nextScan=0,announced={},stopped=false}
    local function ref(o)return {object=o,address=o:GetAddress(),path=N.path(o)}end
    local function resolve(r)
        if r and N.valid(r.object)and r.object:GetAddress()==r.address and N.path(r.object)==r.path then return r.object end
    end
    local function same(a,b)return N.valid(a)and N.valid(b)and a:GetAddress()==b:GetAddress()end
    local function emptyTags()return {GameplayTags={},ParentTags={}}end
    local function tag(name)return {TagName=FName(name)}end
    local function eventCopy(e)
        e=N.unwrap(e)
        local sections={}
        for i=1,#e.Sections do local q=N.unwrap(e.Sections[i]);local c=q.Color
            sections[i]={duration=q.duration,Color={B=c.B,G=c.G,R=c.R,A=c.A}}
        end
        local g=e.Guid
        return {StartTime=e.StartTime,duration=e.duration,TriggerTimeOffset=e.TriggerTimeOffset,
            EndTriggerTimeOffset=e.EndTriggerTimeOffset,Action=N.unwrap(e.Action),
            Guid={A=g.A,B=g.B,C=g.C,D=g.D},TrackIndex=e.TrackIndex,Sections=sections}
    end
    local function snapshot(t)
        local out={};for i=1,#t.Actions do out[i]=eventCopy(t.Actions[i])end;return out
    end
    local function equalEvent(a,b)
        if not same(a.Action,b.Action)or not near(a.StartTime,b.StartTime)or not near(a.duration,b.duration)
            or not near(a.TriggerTimeOffset,b.TriggerTimeOffset)or not near(a.EndTriggerTimeOffset,b.EndTriggerTimeOffset)
            or a.TrackIndex~=b.TrackIndex or #a.Sections~=#b.Sections then return false end
        for _,k in ipairs({'A','B','C','D'})do if a.Guid[k]~=b.Guid[k]then return false end end
        for i,q in ipairs(a.Sections)do local other=b.Sections[i]
            if not near(q.duration,other.duration)then return false end
            for _,k in ipairs({'A','R','G','B'})do if q.Color[k]~=other.Color[k]then return false end end
        end
        return true
    end
    local function checkRows(t,expected)
        assert(#t.Actions==#expected,'mixed deflect event count readback failed')
        for i,e in ipairs(expected)do assert(equalEvent(eventCopy(t.Actions[i]),e),'mixed deflect event readback failed at '..i)end
    end
    local function writeRows(t,events)
        -- Never assign a TArray to itself: this UE4SS build empties destination first.
        -- All nested fields above were copied to Lua before this reallocation.
        t.Actions:Empty()
        for i,e in ipairs(events)do t.Actions[i]=e;assert(#t.Actions==i,'mixed deflect array append failed')end
        -- This UE4SS build's nested table->TArray pusher reads lua_rawlen(1),
        -- where arg1 is outer userdata. Nested Sections therefore become empty.
        -- Fill the nested arrays individually after ALL outer reallocations.
        for i,e in ipairs(events)do
            local sections=N.unwrap(t.Actions[i]).Sections
            sections:Empty()
            for j,q in ipairs(e.Sections)do
                sections[j]=q;assert(#sections==j,'mixed deflect section append failed')
            end
        end
        checkRows(t,events)
    end
    local function configure(a)
        a['Melee Result']=tag('Deflect.Result.Perfect');a['Projectile Result']=tag('Deflect.Result.Perfect')
        a['Deflect Angle']=360;a['Accept Red Eye']=false;a['Only Block Hit']=false
        a['Weapon Index']=0;a['Particle Socket']=FName('None');a['Break Deflect Timeline']=FName('None')
        a['Damage Ignore Break']=false
        for _,k in ipairs({'Prepare Event','Impact Event','Deflected Bullet Tag'})do a[k]=tag('None')end
        for _,k in ipairs({'Ignored Bullet Tags','Ignored Tags','To Stance Strength List','To Stance Bullet Tag List','ActionTags'})do a[k]=emptyTags()end
        a.ActivationRequirements={RequireTags=emptyTags(),IgnoreTags=emptyTags(),TagQuery={TokenStreamVersion=0,TagDictionary={},QueryTokenStream={},UserDescription='',AutoDescription=''}}
        a.bIsSingleFrame=false;a.bGuaranteedToBeTriggered=false;a.bIgnoreInitialSkip=false
        assert(N.text(a['Melee Result'].TagName)=='Deflect.Result.Perfect'and N.text(a['Projectile Result'].TagName)=='Deflect.Result.Perfect','mixed deflect result mismatch')
        assert(a['Deflect Angle']==360 and not a['Accept Red Eye']and not a['Only Block Hit'],'mixed deflect policy mismatch')
        assert(#a.ActivationRequirements.RequireTags.GameplayTags==0 and #a.ActivationRequirements.IgnoreTags.GameplayTags==0
            and #a.ActivationRequirements.TagQuery.QueryTokenStream==0,'foreign activation condition remains')
        assert(#a['To Stance Bullet Tag List'].GameplayTags==0 and #a['To Stance Strength List'].GameplayTags==0,'foreign stance handoff remains')
    end
    function s:apply(ability,c)
        local profile=plan.profiles[N.class(ability)]
        if not profile or ability.bIsActive==true then return false end
        if not same(ability:GetAvatarActorFromActorInfo(),c.pawn)then return false end
        local t=ability.Main
        if not N.valid(t)then return false end
        assert(same(t:GetOuter(),ability),'mixed deflect refuses shared/default timeline')
        local key=t:GetAddress()..'@'..N.path(t)
        if self.rows[key]then return false end
        assert(near(t.SequenceLength,profile.length)and #t.Actions==profile.count,'mixed deflect timeline baseline changed: '..profile.name)
        local old=snapshot(t);local phase
        for _,e in ipairs(old)do if N.class(e.Action)=='GAAction_ActionPhase_C'then phase=e.Action end end
        assert(N.valid(phase)and near(phase.StartDuration+phase.ActDuration,profile.finish),'mixed deflect attack phase changed: '..profile.name)
        local cls=N.find(plan.actionClass)
        if not N.valid(cls)then cls=LoadAsset(plan.actionClass)end -- game-thread update only
        assert(N.valid(cls),'native GAA_DeflectFrame class unavailable')
        self.serial=self.serial+1
        local action=StaticConstructObject(cls,t,FName('PBZHeiMoShang_MixedDeflect_'..self.serial),EObjectFlags.RF_Transient)
        assert(N.valid(action)and same(action:GetOuter(),t),'mixed deflect action construction failed')
        configure(action)
        local track=0;for _,row in ipairs(old)do track=math.max(track,row.TrackIndex+1)end
        local e={StartTime=profile.start,duration=profile.finish-profile.start,TriggerTimeOffset=0.0001,EndTriggerTimeOffset=0,
            Action=action,Guid={A=1346525768,B=1297302597,C=self.serial,D=7},TrackIndex=track,Sections={}}
        -- First event is at zero; keep all original rows, their order and nested data.
        local intended={e};for _,row in ipairs(old)do intended[#intended+1]=row end
        local r={ability=ref(ability),timeline=ref(t),action=ref(action),old=old,intended=intended,profile=profile,partial=true}
        self.rows[key]=r -- owns rollback before the first array write
        local ok,err=pcall(function()
            writeRows(t,intended)
            assert(same(action:GetAbility(),ability)and same(action:GetTimeline(),t),'mixed deflect native outer resolution failed')
            local actual={};action:GetActionEvent(actual)
            assert(near(actual.StartTime,e.StartTime)and near(actual.duration,e.duration)and same(actual.Action,action),'mixed deflect native event lookup failed')
            -- K2_CanActivateAction is an unimplemented Blueprint event on this
            -- class (zero Script bytes), not a callable default-true predicate.
            -- Let the native scheduler apply the empty requirements normally.
            r.partial=false
        end)
        if not ok then
            local recovered,recovery=pcall(function()writeRows(t,old)end)
            if recovered then self.rows[key]=nil end
            error(tostring(err)..'; event rollback='..tostring(recovered)..' '..tostring(recovery))
        end
        N.log(string.format('MIXED DEFLECT installed %s: %.6f..%.6f native=GAA_DeflectFrame events=%d->%d; own instance; no Yanyue requirements',profile.name,profile.start,profile.finish,#old,#intended))
        self.announced[profile.name]=true
        self:hooks()
        local n=0;for _ in pairs(self.announced)do n=n+1 end
        if n==7 and not self.ready then self.ready=true;N.log('MIXED DEFLECT READY 7/7: AB ABB AAB AABB AAAB AAABB AAAAAB; pure A/B excluded')end
        return true
    end
    function s:restore()
        local errors={}
        for key,r in pairs(self.rows)do
            local ok,err=pcall(function()
                local t=resolve(r.timeline);local a=resolve(r.ability)
                if not t or not a then self.rows[key]=nil;return end
                if a.bIsActive==true then return end -- never reallocate a live timeline
                if r.partial then writeRows(t,r.old)
                else
                    -- Remove only our own event; preserve external additions/edits.
                    local rows=snapshot(t);local keep={};local removed=false
                    for _,e in ipairs(rows)do if same(e.Action,resolve(r.action))then removed=true else keep[#keep+1]=e end end
                    if removed then writeRows(t,keep)end
                end
                self.rows[key]=nil
            end)
            if not ok then errors[#errors+1]=tostring(err)end
        end
        assert(#errors==0,table.concat(errors,' | '))
    end
    function s:stop(reason)
        if not self.stopped then self.stopped=true;N.log('MIXED DEFLECT stopped (existing buffs/routes stay active): '..tostring(reason))end
        self:restore()
    end
    function s:update(c)
        if self.stopped then self:restore();return end
        if not c or not c.alive then return end
        if self.scope~=c.scope then self:restore();self.scope=c.scope;self.cursor=1;self.nextScan=0;self.announced={};self.ready=false end
        -- Ineligible weapon instances retain inert events. Native ability cancellation
        -- owns ActionEnd; no fake Begin/Tick calls or periodic manual invulnerability.
        if not c.eligible or c.now<self.nextScan then return end
        self.nextScan=c.now+0.1
        for key,r in pairs(self.rows)do if not resolve(r.timeline)or not resolve(r.ability)then self.rows[key]=nil end end
        local items=c.asc.ActivatableAbilities.Items;if #items==0 then return end
        if self.cursor>#items then self.cursor=1 end
        for _=1,math.min(16,#items)do
            local spec=N.unwrap(items[self.cursor]);local base=N.unwrap(spec.Ability)
            if N.valid(base)and plan.profiles[N.class(base)]then
                for _,field in ipairs({'NonReplicatedInstances','ReplicatedInstances'})do local instances=spec[field]
                    for j=1,#instances do local a=N.unwrap(instances[j]);if N.valid(a)then self:apply(a,c)end end
                end
            end
            self.cursor=self.cursor+1;if self.cursor>#items then self.cursor=1;break end
        end
    end
    function s:observe(action,kind)
        if not N.valid(action)then return end
        for _,r in pairs(self.rows)do if same(action,resolve(r.action))then
            N.log('MIXED DEFLECT native '..kind..' '..r.profile.name)
            return true
        end end
    end
    function s:hooks()
        if self.hooked then return end
        self.callbacks={}
        for _,event in ipairs({'Received_ActionBegin','Received_ActionEnd'})do
            local fn=function(context)
                local ok,err=pcall(function()self:observe(N.unwrap(context),event)end)
                if not ok then N.log('MIXED DEFLECT observation error: '..tostring(err))end
            end
            self.callbacks[#self.callbacks+1]=fn
            RegisterHook(plan.actionClass..':'..event,fn)
        end
        self.hooked=true
    end
    return s
end
return M
