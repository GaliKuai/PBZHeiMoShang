-- Reuse the native incoming-dodge ability through the existing LB+heavy tag.
-- Only its "same weapon" switch check is relaxed; parent GAS checks still run.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local SPECIAL='Ability.Action.Hun.Special.Tang.Buff'
local CAN='/PBZCombatAsset/Prototypes/BPL_PBZCombatUtils.BPL_PBZCombatUtils_C:Can Active Switch Attack'
local PARENT='/MagCombatAbilities/Abilities/BP_ActionAbilityBase.BP_ActionAbilityBase_C:K2_CanActivateAbility'
local SWITCH_CHECKS={
    '/PBZCombatAsset/Prototypes/Abilities/Base/BP_SwitchAttack_Base.BP_SwitchAttack_Base_C:K2_CanActivateAbility',
    '/PBZCombatAsset/Prototypes/Abilities/BP_SwitchAttack_Default.BP_SwitchAttack_Default_C:K2_CanActivateAbility',
}
function M.new(N)
    local s={frames={},origins={},hits={},callbacks={},installed=false,stopped=false,traces=0,input=dofile(dir..'manual_input.lua').new(N),gate=dofile(dir..'manual_gate.lua').new(N)}
    s.priority=dofile(dir..'manual_priority.lua').new(N,function(a,c)return s:isManual(a,c)end)
    function s:stop()
        self.stopped=true;self.frames={}
        -- A fault must not turn the running manual SWT into a rewarded normal
        -- switch merely because CurrentInput changed during its follow-up.
        local active={}
        for address,r in pairs(self.origins)do
            if r.manual and N.valid(r.object)and r.object.bIsActive and r.object.ActivationCount==r.count then active[address]=r end
        end
        self.origins=active;if not next(active)then self.hits={}end
        self.priority:stop()
        -- Close the native gate even if input restoration itself has a conflict.
        local ok,err=pcall(function()self.gate:stop()end)
        self.input:remove();assert(ok,err)
    end
    local function same(a,b)return N.valid(a)and N.valid(b)and a:GetAddress()==b:GetAddress()end
    local function tagText(t)local ok,v=pcall(function()return N.text(t.TagName)end);if ok then return v end end
    local function read(o,k)local ok,v=pcall(function()return o[k]end);if ok then return v end end
    local function manualInput(a)
        -- An unrelated stance activation can query a running SWT's source.
        -- Only explicit SWT routing frames may override that SWT's input.
        for i=#s.frames,1,-1 do if type(s.frames[i])=='boolean'then return s.frames[i]end end
        local input=read(a,'CurrentInput')
        return N.valid(input)and N.text(input:GetFName())=='IA_AttackH_Press'or false
    end
    function s:isManual(a,c)
        if not c or not N.valid(a)or N.class(a)~='GA_Hun_HeiMoShang_SWT_C'or not same(a:GetAvatarActorFromActorInfo(),c.pawn)then return false end
        local address=a:GetAddress();local path=N.path(a);local count=a.ActivationCount
        local r=self.origins[address]
        if not r or r.scope~=c.scope or r.path~=path or r.count~=count then
            r={scope=c.scope,path=path,count=count,manual=manualInput(a),object=a};self.origins[address]=r
            N.log('ENTRY SOURCE '..(r.manual and 'manual LB+heavy'or 'weapon switch')..' activation='..count)
        end
        return r.manual
    end
    function s:markManualHit(a,c,bullet)
        if not self:isManual(a,c)or not N.valid(bullet)then return end
        self.hits[bullet:GetAddress()]={object=bullet,path=N.path(bullet),scope=c.scope,time=c.now}
    end
    function s:blocksDodge(a,c,data)
        if self:isManual(a,c)then return true end
        local bullet=read(data,'Bullet');if not N.valid(bullet)then bullet=read(data,'SourceBullet')end
        if not N.valid(bullet)then return false end
        local r=self.hits[bullet:GetAddress()]
        if not r or r.scope~=c.scope or not N.valid(r.object)or N.path(bullet)~=r.path then return false end
        local hit=read(data,'HitGameTime')
        -- Suppress only the same incoming hit, not another red dodge later.
        return type(hit)=='number'and(hit>=0 and math.abs(hit-r.time)<=.15 or hit<0 and math.abs(c.now-r.time)<=.15)or false
    end
    local function add(path,pre,post)
        if not N.find(path)then return false end
        s.callbacks[#s.callbacks+1]=pre;if post then s.callbacks[#s.callbacks+1]=post end
        RegisterHook(path,pre,post);return true
    end
    function s:update(c)
        if self.stopped then self:stop();return end
        for key,r in pairs(self.hits)do if not c or r.scope~=c.scope or not c.alive or c.now-r.time>1 then self.hits[key]=nil end end
        if not c or not c.alive then self.origins={}
        elseif self.scope~=c.scope then self.scope=c.scope;self.origins={}end
        -- Install the same-weapon check before exposing the input route.
        if self.installed then self.input:update(c);self.gate:update(c);self.priority:update(c);return end
        if not c or not c.eligible or not c.alive or not N.find(CAN)then return end
        local function frame(kind)
            return function(context,first,second,third)
                local ok,c=pcall(N.context);if not ok then c=nil end
                local owner=N.unwrap(context)
                local active='unrelated'
                if c and c.alive then
                    local matches=kind=='component'and same(owner,c.component)or kind=='library'and same(N.unwrap(first),c.asc)
                    local tag=kind=='component'and tagText(N.unwrap(first))or tagText(N.unwrap(third))
                    if matches then
                        if tag==SPECIAL and c.eligible then active=true
                        elseif tag=='Ability.Action.Hun.Weapon.Switch.Normal'or tag=='Ability.Action.Hun.Weapon.Switch.Dash'then active=false end
                    end
                end
                self.frames[#self.frames+1]=active
            end
        end
        local function finish()table.remove(self.frames)end
        for _,method in ipairs({'TryActivateExternalActionAbilityByTag','ForceActivateExternalActionAbilityByTag','TryActivateExternalActionAbilityInterruptLowerByTag'})do
            add('/Script/SGameInputSystem.AbilityInputComponent:'..method,frame('component'),finish)
        end
        for _,method in ipairs({'TryActivateAbilityByTagAndInput','TryActivateAbilitiesByTagAndInput'})do
            add('/Script/SGameInputSystem.AbilityInputUtils:'..method,frame('library'),finish)
        end
        -- DebugAbility bindings resolve by class, not the tag-search wrappers.
        local function classFrame(context,first,second,third)
            local ok,c=pcall(N.context);local active='unrelated'
            if ok and c and c.alive and c.eligible then
                if same(N.unwrap(first),c.asc)and N.path(N.unwrap(third))=='/PBZCombatAsset/ActorData/Players/Hun/Abilities/HeiMoShang/GA_Hun_HeiMoShang_SWT.GA_Hun_HeiMoShang_SWT_C'then
                    active=N.valid(N.unwrap(second))and N.text(N.unwrap(second):GetFName())=='IA_AttackH_Press'
                end
            end
            self.frames[#self.frames+1]=active
        end
        add('/Script/SGameInputSystem.AbilityInputUtils:TryActivateAbilityByClassAndInput',classFrame,finish)
        add(CAN,function(_,avatar,ability)
            if s.stopped then return end
            local ok,value=pcall(function()
                local c=N.context();local a=N.unwrap(ability)
                if not c or not c.alive or not c.eligible or not N.valid(a)or N.class(a)~='GA_Hun_HeiMoShang_SWT_C'or not same(N.unwrap(avatar),c.pawn)then return end
                if not same(a:GetAvatarActorFromActorInfo(),c.pawn)then return end
                local manual=manualInput(a)
                if not s.lastCheck or c.now-s.lastCheck>=1 then
                    s.lastCheck=c.now
                    local input=read(a,'CurrentInput')
                    N.log('ENTRY CHECK input='..(N.valid(input)and N.text(input:GetFName())or 'nil')..' manual='..tostring(manual)
                        ..' ground='..tostring(N.avatarHas(c,'CharacterState.Space.Ground'))..' stance='..tostring(N.avatarHas(c,'CharacterState.AbilityState.Stance.HoldingStanceKey')))
                end
                if not manual then return end
                if not N.avatarHas(c,'CharacterState.Space.Ground')or not N.avatarHas(c,'CharacterState.AbilityState.Stance.HoldingStanceKey')then return end
                if N.manualCostAllowed and not N.manualCostAllowed(a,c)then return false end
                N.log('MANUAL ENTRY same-weapon check accepted; native parent activation checks retained')
                return true
            end)
            if not ok then s:stop();N.log('MANUAL ENTRY error: '..tostring(value));return end
            return value
        end)
        -- Secondary same-weapon adapter on the actual activation event.
        -- Call its original ActionAbility parent explicitly, skipping only the
        -- switch-specific same-weapon/cooldown wrapper. GAS has already run its
        -- tag/cost checks before this event; no ForceActivate API is used.
        local parent=N.find(PARENT)
        assert(parent,'manual entry ActionAbility parent check unavailable')
        local function activationCheck(context,actorInfo,handle)
            if s.stopped then return end
            local ok,value=pcall(function()
                local c=N.context();local a=N.unwrap(context)
                if not c or not N.valid(a)or N.class(a)~='GA_Hun_HeiMoShang_SWT_C'then return end
                if s.traces<40 and(not s.eventTraceAt or c.now-s.eventTraceAt>=1)then
                    s.eventTraceAt=c.now;s.traces=s.traces+1
                    local input=read(a,'CurrentInput')
                    N.log('ENTRY ACTIVATION EVENT: input='..(N.valid(input)and N.text(input:GetFName())or 'nil')..' eligible='..tostring(c.eligible)..' alive='..tostring(c.alive))
                end
                if not c.alive or not c.eligible then return end
                if not same(a:GetAvatarActorFromActorInfo(),c.pawn)then return end
                if not manualInput(a)then return end
                if not N.avatarHas(c,'CharacterState.Space.Ground')or not N.avatarHas(c,'CharacterState.AbilityState.Stance.HoldingStanceKey')then return end
                local out={}
                local allowed=parent(a,N.unwrap(actorInfo),N.unwrap(handle),out)
                assert(type(allowed)=='boolean','manual parent CanActivate returned non-boolean')
                if allowed and N.manualCostAllowed then allowed=N.manualCostAllowed(a,c)end
                N.log('MANUAL ACTIVATION CHECK: parent='..tostring(allowed)..'; native GAS checks retained; no forced activation')
                return allowed
            end)
            if not ok then
                N.log('MANUAL ENTRY error: activation parent check: '..tostring(value))
                local clean,why=pcall(function()s:stop()end)
                if not clean then N.log('MANUAL ENTRY recovery pending: '..tostring(why))end
                return
            end
            return value
        end
        local hooked=0
        for _,path in ipairs(SWITCH_CHECKS)do if add(path,activationCheck)then hooked=hooked+1 end end
        assert(hooked>0,'manual entry switch CanActivate event unavailable')
        self.priority:install()
        assert(add('/PBZCombatAsset/ActorData/Players/Hun/Abilities/HeiMoShang/GA_Hun_HeiMoShang_SWT.GA_Hun_HeiMoShang_SWT_C:K2_ActivateAbility',function(context)
            if s.stopped then return end
            local ok,err=pcall(function()
                local c=N.context();local a=N.unwrap(context)
                if c and c.alive and s:isManual(a,c)and N.manualCostBegin then N.manualCostBegin(a,c)end
            end)
            if not ok then N.log('MANUAL ENTRY origin error: '..tostring(err))end
        end),'manual entry activation source event unavailable')
        add('/Script/LegoAbility.LegoAbility:PlayTimeline',function(context)
            if s.stopped then return end
            local ok,err=pcall(function()
                local c=N.context();local a=N.unwrap(context)
                if c and c.alive then s:isManual(a,c)end
            end)
            if not ok then N.log('MANUAL ENTRY origin error: '..tostring(err))end
        end)
        self.installed=true;N.log('MANUAL ENTRY READY: LB+heavy -> HeiMoShang SWT, native perfect follow-ups; activation event hooks='..hooked)
        self.input:update(c)
        self.gate:update(c)
    end
    return s
end
return M
