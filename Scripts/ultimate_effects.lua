-- Reuses native awakening, with separate manual-LT protection and rebirth lifetime.
-- Duration is set on a native Spec. The original Attack bonus has a scoped lease.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local balance=dofile(dir..'balance_plan.lua')
local GE='/PBZCombatAsset/ActorData/Players/Hun/Weapon/HeiMoShang/GE_Hun_HeiMoShang_Buff.GE_Hun_HeiMoShang_Buff_C'
local BUFF='CharacterState.AbilityState.HeiMoShang.Buff'
function M.new(N)
    local s={}
    local function tag(t)return {TagName=FName(t)}end
    local function gas()return assert(N.find('/Script/GameplayAbilities.Default__AbilitySystemBlueprintLibrary'))end
    local function ref(a)return {object=a,address=a:GetAddress(),path=N.path(a),activation=a.ActivationCount}end
    local function resolve(r)
        if r and N.valid(r.object)and r.object:GetAddress()==r.address and N.path(r.object)==r.path and r.object.ActivationCount==r.activation then return r.object end
    end
    local function physical()
        if s.buff and N.valid(s.buff.pawn)then return gas():GetActiveGameplayEffectRemainingDuration(s.buff.pawn,s.buff.handle)end
        return 0
    end
    local function guard(c,remaining,total)
        assert(N.ultimateGuard,'ultimate guard coordinator missing')
        N.ultimateGuard(c,remaining,total)
    end
    local function manualGuard(c)
        if not s.normalDeadline then return end
        local left=s.normalDeadline-c.now
        if not c.eligible or left<=0 then
            s.normalDeadline=nil;s.normalTotal=nil;guard(c,0)
        else guard(c,left,s.normalTotal)end
    end
    function s:clear(reason)
        local had=self.buff~=nil
        local errors={}
        local function attempt(fn)local ok,err=pcall(fn);if not ok then errors[#errors+1]=tostring(err)end end
        attempt(function()
            if self.buff and N.valid(self.buff.asc)then
                self.buff.asc:RemoveActiveGameplayEffect(self.buff.handle,-1)
                assert(physical()<=.001,'ultimate owned effect removal rejected; handle retained')
            end
            self.buff=nil;self.deadline=nil;self.total=nil;self.exit=nil;self.rebirth=nil;self.rebirthDeadline=nil;self.normalDeadline=nil;self.normalTotal=nil
        end)
        attempt(function()
            if self.attack and N.valid(self.attack.cls)then
                local r=self.attack;local mod=N.unwrap(r.cls:GetCDO().Modifiers[r.index])
                local value=mod.ModifierMagnitude.ScalableFloatMagnitude
                if math.abs(value.Value-r.new)<.0001 then value.Value=r.old
                elseif math.abs(value.Value-r.old)>.0001 then N.log('ULTIMATE preserved external Attack modifier edit')end
            end
            self.attack=nil
        end)
        attempt(function()if self.rule and N.valid(self.rule.object)then self.rule.object.bEnabled=self.rule.old end;self.rule=nil end)
        attempt(function()guard(nil,0)end)
        assert(#errors==0,table.concat(errors,' | '))
        if had then N.log('ULTIMATE empowerment cleared: '..tostring(reason))end
    end
    local function definition(c)
        local cls=assert(N.find(GE),'ultimate original effect class unavailable');local def=cls:GetCDO()
        assert(def.DurationPolicy==2 and math.abs(def.DurationMagnitude.ScalableFloatMagnitude.Value-10)<.001,'ultimate original duration baseline changed')
        if not s.attack then
            local found
            for i=1,#def.Modifiers do local mod=N.unwrap(def.Modifiers[i])
                if N.text(mod.Attribute.AttributeName)=='Attack'then
                    assert(not found and mod.ModifierOp==1 and mod.ModifierMagnitude.MagnitudeCalculationType==0,'ultimate Attack modifier contract changed')
                    local value=mod.ModifierMagnitude.ScalableFloatMagnitude
                    assert(math.abs(value.Value-balance.originalAttackMultiplier)<.0001,'ultimate Attack baseline changed')
                    s.attack={cls=cls,index=i,old=value.Value,new=balance.attackMultiplier}
                    value.Value=balance.attackMultiplier;s.attack.new=value.Value
                    assert(math.abs(value.Value-balance.attackMultiplier)<.0001,'ultimate Attack bonus readback failed')
                    found=true
                end
            end
            assert(found,'ultimate Attack modifier missing')
        end
        local currentAttack=N.unwrap(def.Modifiers[s.attack.index]).ModifierMagnitude.ScalableFloatMagnitude.Value
        assert(math.abs(currentAttack-s.attack.new)<.0001,'ultimate Attack lease changed externally')
        if not s.rule then
            for i=1,#def.GEComponents do local q=N.unwrap(def.GEComponents[i])
                if N.valid(q)and N.class(q)=='TagRequirementsDurationGameplayEffectComponent'then
                    assert(not s.rule,'multiple ultimate duration rules');s.rule={object=q,old=q.bEnabled}
                end
            end
            assert(s.rule,'ultimate off-combat rule missing')
        end
        s.rule.object.bEnabled=false
        return cls
    end
    local function replace(c,duration)
        local cls=definition(c)
        c.asc:RemoveActiveGameplayEffectBySourceEffect(cls,nil,-1) -- void, not a count
        assert(c.asc:GetGameplayTagCount(tag(BUFF))==0,'ultimate old effect tag remained')
        s.buff=nil
        local h=N.timedEffect(c,cls,duration,function(handle)
            s.buff={asc=c.asc,pawn=c.pawn,handle=handle}
        end,s.rebirth==true)
        s.buff={asc=c.asc,pawn=c.pawn,handle=h}
        local actual=physical();assert(actual>0 and math.abs(actual-duration)<.1,'ultimate native duration mismatch')
        return actual
    end
    function s:remaining(c)
        if self.scope~=c.scope or not self.deadline or physical()<=0 then return 0 end
        return math.max(0,self.deadline-c.now)
    end
    function s:setRebirth(c,enabled)
        if not enabled then
            if self.rebirth then
                if c and c.alive and c.eligible and c.scope==self.scope and self.normalDeadline and self.normalDeadline>c.now then
                    -- Restoring the revive charge must not erase a separately paid LT.
                    self.rebirth=nil;self.rebirthDeadline=nil
                    local left=self.normalDeadline-c.now;local actual=replace(c,left)
                    self.deadline=self.normalDeadline;self.total=self.normalTotal
                    guard(c,actual,self.normalTotal)
                    N.log('REBIRTH ended; remaining manual LT awakening/guard retained')
                else self:clear('native revive charge restored or context ended')end
            end
            return
        end
        assert(c and c.alive,'invalid rebirth awakening context')
        if self.scope and self.scope~=c.scope then self:clear('avatar changed')end
        if not self.rebirth then
            self.normalDeadline=nil;self.normalTotal=nil
            guard(c,0) -- clear only the LT protection channel; rebirth grants none
        end
        self.rebirth=true;self.scope=c.scope
        local duration=balance.rebirthAwakeningSeconds
        self.rebirthDeadline=c.now+duration
        local actual=replace(c,duration)
        self.deadline=self.rebirthDeadline;self.total=duration;self.exit=nil
        N.log('REBIRTH awakening applied: '..duration..'s maximum from revival; no automatic Moqi Guard; native cooldown may end early')
    end
    function s:grant(c,route,a)
        if self.scope and self.scope~=c.scope then self:clear('avatar changed')end
        local old=self:remaining(c)
        local normalOld=self.rebirth and math.max(0,(self.normalDeadline or c.now)-c.now)or old
        local normalDuration=route=='Main'and balance.mainSeconds or(normalOld+balance.exitAddSeconds)
        local duration=self.rebirth and math.max(0,self.rebirthDeadline-c.now,normalDuration)or normalDuration
        local actual=replace(c,duration)
        self.scope=c.scope;self.deadline=c.now+duration;self.total=duration
        self.normalDeadline=c.now+normalDuration;self.normalTotal=normalDuration
        self.exit=route=='Exit'and ref(a)or nil
        guard(c,self.rebirth and normalDuration or actual,normalDuration)
        N.log(string.format('ULTIMATE empowerment %s: previous=%.3f added=%.3f duration=%.3f; manual Moqi Guard %.3fs',route,old,route=='Main'and balance.mainSeconds or balance.exitAddSeconds,actual,normalDuration))
    end
    function s:endExit(c,a)
        local r=self.exit
        if not r or r.address~=a:GetAddress()or r.activation~=a.ActivationCount then return end
        self.exit=nil
        if self.rebirth then manualGuard(c);N.log('REBIRTH awakening retained after Exit; manual guard uses its own deadline');return end
        local remaining=self.deadline-c.now
        if remaining<=0 then self:clear('Exit finished after deadline')
        elseif self.buff then
            -- If a short hold tail was needed, trim it back to the real timer.
            if math.abs(physical()-remaining)>.1 then replace(c,remaining)end
            guard(c,physical(),self.total)
            N.log(string.format('ULTIMATE Exit finished; empowerment continues %.3fs',remaining))
        end
    end
    function s:update(c)
        if not self.buff then return end
        if not c or not c.alive or(not c.eligible and not self.rebirth)or c.scope~=self.scope then self:clear('weapon/death/world changed');return end
        if self.rebirth then
            local left=self.rebirthDeadline-c.now
            if left<=0 then self:setRebirth(c,false);return end
            local actual=physical()
            -- Reapply native removal using the original deadline, never extend it.
            if actual<=0 then
                local duration=math.max(left,(self.normalDeadline or c.now)-c.now)
                actual=replace(c,duration);self.deadline=c.now+duration
            end
            manualGuard(c)
            return
        end
        local a=resolve(self.exit)
        local playing=a and a.bIsActive and a:IsPlayingTimeline(a.Exit)
        if self.exit and not playing then
            if a then self:endExit(c,a)else self.exit=nil end
        end
        if not self.buff then return end
        local left=self.deadline-c.now;local actual=physical()
        if left<=0 and not playing then self:clear('duration expired');return end
        if playing and left<=.5 and actual<=.5 then
            actual=replace(c,1) -- hold only while the native Exit is still playing
            N.log('ULTIMATE empowerment held through active Exit')
        end
        if actual<=0 then self:clear('native effect ended');return end
        guard(c,actual,self.total)
    end
    return s
end
return M
