-- Consume the native recovery/cooldown tags; never grants or restores a revive charge.
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local balance=dofile(dir..'balance_plan.lua')
local Music=dofile(dir..'rebirth_music.lua')
local Damage=dofile(dir..'rebirth_damage.lua')
local M={}
local COOLDOWN='CharacterState.AbilityState.HeiMoShang.RebornCooldown'
local RECOVERY='CharacterState.AbilityState.HeiMoShang.RebornRecovery'
local SLOT='Weapon.Slot.Main'
local DEATH='/Script/ProjectPBZ.PBZGameSystem:AddDiedTime'
function M.new(N,effects)
    local s={callbacks={},tried={},active=false,stopped=false,music=Music.new(N),damage=Damage.new(N)}
    local function same(a,b)return N.valid(a)and N.valid(b)and a:GetAddress()==b:GetAddress()end
    local function tag(v)return {TagName=FName(v)}end
    local function has(c,name)return c.asc:GetGameplayTagCount(tag(name))>0 end
    local function lockEnabled()return s.active and not s.deathBlocked and not s.stopped and not balance.rebirthAllowWeaponSwitch end
    local function locked(c)return lockEnabled()and c and c.alive and c.scope==s.scope end
    local function resetLife()
        s.lifeScope=nil;s.lifeWorld=nil;s.deathBlocked=false
    end
    local function clearContext(c)
        s.active=false;s.pin=nil;s.scope=nil
        effects:setRebirth(c,false);s.music:release(c);s.damage:release()
    end
    function s:stop(reason,c)
        self.stopped=true;self.active=false;self.pin=nil
        resetLife()
        local failures={}
        local function attempt(fn)local ok,err=pcall(fn);if not ok then failures[#failures+1]=tostring(err)end end
        attempt(function()effects:setRebirth(c,false)end)
        attempt(function()self.music:release(c)end)
        attempt(function()self.damage:release()end)
        assert(#failures==0,table.concat(failures,' | '))
        if reason and not self.reported then self.reported=true;N.log('REBIRTH stopped; other features remain: '..tostring(reason))end
    end
    function s:install()
        local function hook(path,pre,post)
            if self.tried[path]then return self.tried[path]=='ok'end
            if not N.find(path)then return false end
            self.tried[path]='attempted'
            local function safe(fn)
                return function(...)
                    if not lockEnabled()then return end
                    local ok,result=pcall(fn,...)
                    if not ok then
                        local clean,why=pcall(function()s:stop(result,N.context())end)
                        if not clean then N.log('REBIRTH cleanup pending: '..tostring(why))end
                        return
                    end
                    return result
                end
            end
            local a,b=safe(pre),post and safe(post)
            self.callbacks[#self.callbacks+1]=a;if b then self.callbacks[#self.callbacks+1]=b end
            RegisterHook(path,a,b);self.tried[path]='ok';return true
        end
        local pure=hook('/MagCombatAbilities/Abilities/BP_ActionAbilityBase.BP_ActionAbilityBase_C:K2_CanActivateAbility',function(context)
            local c=N.context();if not locked(c)then return end
            local ability=N.unwrap(context)
            if not N.valid(ability)or N.class(ability)=='GA_Hun_HeiMoShang_SWT_C'then return end
            if not same(ability:GetAvatarActorFromActorInfo(),c.pawn)then return end
            local tags=N.read(ability,'AbilityTags')
            for _,list in ipairs({tags.tags,tags.parents})do for _,name in ipairs(list)do
                if name=='Ability.Action.Hun.Weapon.Switch'then return false end
            end end
        end)
        local setReady=true
        for _,name in ipairs({'PendingSetCurrentWeapon','SetCurrentWeapon','ForceSetNextWeapon'})do
            local registered=hook('/Script/SGameCombatSystem.CharacterWeaponsComponent:'..name,function(context,slot,index)
                local c=N.context();local component=N.unwrap(context)
                if locked(c)and s.pin and same(component,s.pin.component)and N.text(N.unwrap(slot).TagName)==SLOT then index:set(s.pin.index)end
            end)
            setReady=setReady and registered
        end
        local slotReady=hook('/Script/SGameCombatSystem.CharacterWeaponsComponent:SetSlotWeapon',function(context,slot,index,config)
            local c=N.context()
            if locked(c)and s.pin and same(N.unwrap(context),s.pin.component)and N.text(N.unwrap(slot).TagName)==SLOT and N.unwrap(index)==s.pin.index then config:set(s.pin.config)end
        end)
        if not self.tried[DEATH] then
            self.tried[DEATH]='attempted'
            local function onDeath(context)
                if self.stopped or not self.lifeWorld or self.deathBlocked then return end
                local ok,matched=pcall(function()
                    local receiver=N.unwrap(context)
                    return N.valid(receiver) and same(receiver:GetWorld(),self.lifeWorld)
                end)
                if ok and matched then self.deathBlocked=true end
            end
            local ok,err=pcall(RegisterHook,DEATH,function()end,onDeath)
            if ok then self.callbacks[#self.callbacks+1]=onDeath
            else N.log('REBIRTH death hook unavailable: '..tostring(err)) end
        end
        self.music:install()
        self.ready=balance.rebirthAllowWeaponSwitch or(pure and setReady and slotReady)
        return self.ready
    end
    function s:update(c)
        if self.stopped then self:stop(nil,c);return end
        if c and self.lifeScope and c.scope~=self.lifeScope then resetLife() end
        if c and not c.alive and self.lifeScope==c.scope then self.deathBlocked=true end
        if not c or not c.alive or self.scope and c.scope~=self.scope then
            clearContext(c)
            if not c or not c.alive then return end
        end
        if not self:install()then return end
        local exhausted=has(c,COOLDOWN)or has(c,RECOVERY)
        -- A checkpoint can briefly expose a living pawn with the previous
        -- life’s tags. Wait for both tags to clear before arming again.
        if self.deathBlocked then
            if self.active then clearContext(c) end
            if exhausted then return end
            resetLife()
        end
        if exhausted and(c.eligible or self.active)then
            if not self.active then
                local config,index=N.currentMainWeapon(c)
                local component=c.pawn:GetComponentByClass(N.find('/Script/SGameCombatSystem.CharacterWeaponsComponent'))
                assert(N.valid(config)and N.valid(component)and type(index)=='number','rebirth main-slot identity unavailable')
                self.pin={config=config,index=index,component=component};self.scope=c.scope
                self.lifeScope=c.scope;self.lifeWorld=c.pawn:GetWorld()
                if balance.rebirthAwakeningEnabled then effects:setRebirth(c,true)end
                self.active=true
                N.log('REBIRTH active: native revive unavailable; awakening='..tostring(balance.rebirthAwakeningEnabled)..'; awakeningSeconds='..balance.rebirthAwakeningSeconds..'; weaponLocked='..tostring(not balance.rebirthAllowWeaponSwitch)..'; owned incoming-damage Debuff checked separately')
            end
        elseif self.active then
            self.active=false;self.pin=nil;effects:setRebirth(c,false)
            resetLife()
            N.log('REBIRTH cleared: native revive charge restored')
        end
        local ok,err=pcall(function()self.damage:update(c,self.active)end)
        if not ok then self.damage:stop(err)end
        if not self.musicStopped then
            local ok,err=pcall(function()self.music:update(c,self.active and balance.rebirthMusicEnabled)end)
            if not ok then
                self.musicStopped=true;pcall(function()self.music:release(c)end)
                N.log('REBIRTH MUSIC stopped; awakening/weapon lock remain active: '..tostring(err))
            end
        else self.music.volume:update(nil)
        end
    end
    return s
end
return M
