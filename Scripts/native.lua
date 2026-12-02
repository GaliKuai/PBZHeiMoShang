local N={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local defs=dofile(dir..'definitions.lua')
local balance=dofile(dir..'balance_plan.lua')
local function valid(o)local ok,v=pcall(function()return o:IsValid()end);return ok and v==true end
N.valid=valid
function N.unwrap(x)local ok,k=pcall(function()return x:type()end);if ok and(k=='RemoteUnrealParam'or k=='LocalUnrealParam')then return x:get()end;return x end
function N.text(x)if type(x)=='string'then return x end;return x:ToString()end
function N.class(o)return N.text(o:GetClass():GetFName())end
function N.path(o)if valid(o)then return o:GetFullName():match('^[^ ]+ (.+)$')end end
function N.find(p)
    local o=StaticFindObject(p);if valid(o)then return o end
    local pre,sub=p:match('^(.-%.[^%.:]+)%.(.+)$');if pre then o=StaticFindObject(pre..':'..sub);if valid(o)then return o end end
end
function N.ref(o)return {object=o,address=o:GetAddress(),path=N.path(o),count=o.ActivationCount}end
function N.resolve(r)
    if r and valid(r.object)and r.object:GetAddress()==r.address and N.path(r.object)==r.path then return r.object end
end
function N.same(a,b)return a and b and a.address==b.address and a.path==b.path and a.count==b.count end
function N.active(r)local o=N.resolve(r);return o and o.bIsActive==true and o.ActivationCount==r.count or false end
function N.log(s)print('[PBZHeiMoShang] '..tostring(s)..'\n')end
local function tag(s)return {TagName=FName(s)}end
local function parents(names)
    local out,seen={},{}
    for _,name in ipairs(names)do local p=name:match('^(.*)%.[^.]+$')
        while p do if not seen[p]then seen[p]=true;out[#out+1]=p end;p=p:match('^(.*)%.[^.]+$')end
    end
    return out
end
function N.read(o,prop)
    local out={tags={},parents={}}
    for _,p in ipairs({{'GameplayTags','tags'},{'ParentTags','parents'}})do local a=o[prop][p[1]]
        for i=1,#a do out[p[2]][i]=N.text(N.unwrap(a[i]).TagName)end
    end
    return out
end
function N.write(o,prop,names,parentNames)
    for _,p in ipairs({{'GameplayTags',names},{'ParentTags',parentNames or parents(names)}})do
        local a=o[prop][p[1]];a:Empty()
        for i,name in ipairs(p[2])do a[i]=tag(name);assert(#a==i,'tag append failed')end
    end
end
local function container(names)
    local a,b={},{};for i,n in ipairs(names)do a[i]=tag(n)end
    for i,n in ipairs(parents(names))do b[i]=tag(n)end
    return {GameplayTags=a,ParentTags=b}
end
local function lib(p)return assert(N.find('/Script/'..p),'native library unavailable: '..p)end
local function gas()return lib('GameplayAbilities.Default__AbilitySystemBlueprintLibrary')end
function N.avatarHas(c,name)
    local fn=assert(N.find('/Script/GameplayTags.GameplayTagAssetInterface:HasMatchingGameplayTag'))
    return fn(c.pawn,tag(name))==true
end
local specBridge=dofile(dir..'spec_bridge.lua').new(N,gas)
local localPlayer
function N.context()
    if not valid(localPlayer)then
        local gi=require('UEHelpers').GetGameInstance();if not valid(gi)or #gi.LocalPlayers<1 then return end
        localPlayer=N.unwrap(gi.LocalPlayers[1])
    end
    local pc=localPlayer.PlayerController;if not valid(pc)or not valid(pc.Pawn)then return end
    local pawn=pc.Pawn;local cls=N.find('/Script/SGameInputSystem.AbilityInputComponent');if not cls then return end
    local component=pawn:GetComponentByClass(cls);if not valid(component)or not valid(component.AbilitySystem)then return end
    local asc=component.AbilitySystem
    local function has(t)return asc:GetGameplayTagCount(tag(t))>0 end
    -- Weapon state is queried through the avatar's tag interface, the same path
    -- already verified by the LuanYing mod. Do not assume it lives in ASC counts.
    local hasAvatarTag=assert(N.find('/Script/GameplayTags.GameplayTagAssetInterface:HasMatchingGameplayTag'))
    return {pc=pc,pawn=pawn,component=component,asc=asc,scope=N.path(pawn)..'@'..pawn:GetAddress()..'/'..asc:GetAddress(),
        now=lib('Engine.Default__GameplayStatics'):GetTimeSeconds(pawn),
        eligible=hasAvatarTag(pawn,tag('Weapon.Type.HeiMoShang'))==true,success=has('CharacterState.AbilityState.HeiMoShang.GpSuccess'),
        alive=pawn.AttributeSetBase.Health.CurrentValue>0}
end
local ledger=dofile(dir..'ledger.lua').new(N)
local music,musicScope
function N.musicSubsystem(c)
    if not c then return end
    if musicScope==c.scope and valid(music)then return music end
    music=nil;musicScope=nil
    local class=N.find('/Script/ProjectPBZ.MusicSubsystem')
    if not class then return end
    local candidate=lib('Engine.Default__SubsystemBlueprintLibrary'):GetWorldSubsystem(c.pawn,class)
    if valid(candidate)and candidate:GetWorld():GetAddress()==c.pawn:GetWorld():GetAddress()then music=candidate;musicScope=c.scope;return music end
end
-- Source-scoped execution registration must verify the active main slot, not
-- just an avatar equip tag that may outlive a switch or describe another slot.
function N.currentMainWeapon(c,expected)
    if not c or not valid(c.pawn)then return end
    local cls=N.find('/Script/SGameCombatSystem.CharacterWeaponsComponent')
    if not valid(cls)then return end
    local weapons=c.pawn:GetComponentByClass(cls)
    if not valid(weapons)then return end
    local config,index
    weapons.RuntimeWeaponData:ForEach(function(key,value)
        local slotTag=N.unwrap(key)
        if N.text(slotTag.TagName)~='Weapon.Slot.Main'then return end
        local slot=N.unwrap(value)
        local current=weapons:GetCurrentWeaponIndex(tag('Weapon.Slot.Main'),false)
        if current>=0 and current<#slot.Weapons then
            local candidate=N.unwrap(slot.Weapons[current+1]).WeaponConfig
            if valid(candidate)and(not expected or N.path(candidate)==expected)then config=candidate;index=current end
        end
    end)
    return config,index
end
local ctx,scope,refs,cursor,passSeen=nil,nil,{},1,{}
local mode='normal';local handles={};local buffHandle;local comboOwned;local preflightPassed=false
local durationEdit;local ruleEdit;local expiryProbe;local protectionTemplates={}
local function saveHandle(h,list,label,owner)
    local copy={Handle=h.Handle,bPassedFiltersAndWasExecuted=h.bPassedFiltersAndWasExecuted}
    assert(type(copy.Handle)=='number'and copy.Handle>=0,'no removable effect handle: '..tostring(label or 'unknown')..' handle='..tostring(copy.Handle)..' (does not imply no side effects)')
    owner=owner or ctx
    local r={asc=owner.asc,pawn=owner.pawn,handle=copy};list[#list+1]=r;return r
end
local function remove(r)
    if valid(r.asc)then
        local removed=r.asc:RemoveActiveGameplayEffect(r.handle,-1)
        if not removed and valid(r.pawn)then
            assert(gas():GetActiveGameplayEffectRemainingDuration(r.pawn,r.handle)<=0,'owned effect removal was rejected')
        end
    end
end
local function removeList(list)
    local failures={}
    for i=#list,1,-1 do local ok,err=pcall(remove,list[i]);if ok then table.remove(list,i)else failures[#failures+1]=tostring(err)end end
    assert(#failures==0,table.concat(failures,' | '))
end
function N.unprotect()
    local n=#handles;removeList(handles)
    if n>0 then N.log('protection removed: '..n..' owned effects')end
end
local function restoreDuration()
    if durationEdit then
        local r=durationEdit
        if valid(r.object)then
            local magnitude=r.object.DurationMagnitude.ScalableFloatMagnitude
            assert(magnitude.Value==r.new or magnitude.Value==r.old,'external Chi duration conflict')
            magnitude.Value=r.old;assert(magnitude.Value==r.old,'Chi template duration restoration failed')
        end
        durationEdit=nil
    end
end
local function restoreRule()
    if ruleEdit then
        local r=ruleEdit
        if valid(r.object)then r.object.bEnabled=r.old;assert(r.object.bEnabled==r.old,'Chi shortening rule restoration failed')end
        ruleEdit=nil
    end
end
function N.removeBuff()
    if buffHandle then remove(buffHandle);buffHandle=nil end
    restoreRule();restoreDuration()
end
local function comboOff()
    if comboOwned then
        if valid(comboOwned.pawn)then assert(gas():RemoveLooseGameplayTags(comboOwned.pawn,container({'CharacterState.WeaponUpgrade.Tang.Combo_01'}),false),'loose tag removal failed')end
        comboOwned=nil
    end
end
local function comboOn()
    if not comboOwned and ctx.asc:GetGameplayTagCount(tag('CharacterState.WeaponUpgrade.Tang.Combo_01'))==0 then
        assert(gas():AddLooseGameplayTags(ctx.pawn,container({'CharacterState.WeaponUpgrade.Tang.Combo_01'}),false),'follow-up route tag unavailable')
        comboOwned={pawn=ctx.pawn}
    end
end
local function applyRoutes()
    for k,r in pairs(refs)do local o=N.resolve(r)
        if not o then refs[k]=nil
        else local d=defs[N.class(o)]
            if d.observeOnly then
                -- Persistent native passive is evidence, never a route mutation.
            elseif d.id=='buff' then
                ledger:write(o,'ActivationBlockedTags',{'Weapon.Type.HeiMoShang'},d.blocked)
                ledger:write(o,'AbilityTags',ctx and ctx.eligible and {}or d.tags,d.tags)
            else
                local names=d.tags
                if d.id=='switch'and ctx and ctx.eligible then
                    names={table.unpack(d.tags)};names[#names+1]='Ability.Action.Hun.Special.Tang.Buff'
                end
                if mode=='entry' then
                    if d.id=='aa'then names={}elseif d.id=='first'then names={'Ability.Action.Hun.Light.AA'}end
                elseif mode=='entry_extra'then
                    if d.id=='aa'then names={}elseif d.id=='extra'then names={'Ability.Action.Hun.Light.AA'}end
                elseif mode=='extra'then
                    if d.id=='third'then names={}elseif d.id=='first'then names={'Ability.Action.Hun.Light.AAA'}end
                elseif mode=='first'then
                    if d.id=='six'then names={}elseif d.id=='second'then names={'Ability.Action.Hun.Light.Tang.AAAAAA'}end
                end
                ledger:write(o,'AbilityTags',names,d.tags)
            end
        end
    end
end
function N.route(value)
    mode=value
    if N.extraRoute then N.extraRoute(value)end
    if value~='first'then comboOff()else comboOn()end
    applyRoutes()
end
function N.refresh()applyRoutes()end
function N.bind(c)
    if not c then return end
    if scope~=c.scope then
        if N.extraRoute then N.extraRoute('normal')end
        N.unprotect();N.removeBuff();comboOff();ledger:restore()
        scope=c.scope;refs={};cursor=1;passSeen={};mode='normal';preflightPassed=false;expiryProbe=nil;protectionTemplates={}
    end
    ctx=c
end
function N.discover(c,budget)
    N.bind(c)
    local items=c.asc.ActivatableAbilities.Items
    if #items==0 then return end
    if cursor>#items then cursor=1 end
    for _=1,math.min(budget or 16,#items)do
        local spec=N.unwrap(items[cursor]);local ability=N.unwrap(spec.Ability)
        if valid(ability)and defs[N.class(ability)]then
            local function add(o)
                if valid(o)and defs[N.class(o)]then local r=N.ref(o);refs[r.path..'@'..r.address]=r;passSeen[N.class(o)]=true end
            end
            add(ability:GetClass():GetCDO())
            for _,field in ipairs({'NonReplicatedInstances','ReplicatedInstances'})do local a=spec[field]
                for j=1,#a do add(N.unwrap(a[j]))end
            end
        end
        cursor=cursor+1;if cursor>#items then cursor=1;ledger:prune();break end
    end
    applyRoutes()
end
function N.ready()
    for name,d in pairs(defs)do if not d.optional and not passSeen[name]then return false end end
    return ctx~=nil
end
function N.extraAvailable(c)
    if not c or not c.alive or not c.eligible or scope~=c.scope then return false end
    local needed={GA_Hun_HeiMoShang_AAABB_C=false,GA_Hun_HeiMoShang_AAA_C=false}
    for _,r in pairs(refs)do local o=N.resolve(r)
        if o and needed[N.class(o)]~=nil then
            local ok,avatar=pcall(function()return o:GetAvatarActorFromActorInfo()end)
            if ok and valid(avatar)and avatar:GetAddress()==c.pawn:GetAddress()then needed[N.class(o)]=true end
        end
    end
    return needed.GA_Hun_HeiMoShang_AAABB_C and needed.GA_Hun_HeiMoShang_AAA_C
end
local observation={}
function N.observe(c,activations)
    if observation.scope~=c.scope then observation={scope=c.scope,counts={}} end
    if observation.eligible~=c.eligible or observation.success~=c.success then
        N.log(string.format('SOURCE t=%.3f equipHeiMoShang=%s successTag=%s',c.now,tostring(c.eligible),tostring(c.success)))
        observation.eligible=c.eligible;observation.success=c.success
    end
    for _,e in ipairs(activations)do
        if (e.kind=='reborn_passive' or e.kind=='switch') and observation.counts[e.identity]~=e.count then
            observation.counts[e.identity]=e.count
            N.log(string.format('SOURCE t=%.3f kind=%s activation=%s equip=%s success=%s identity=%s',c.now,e.kind,tostring(e.count),tostring(c.eligible),tostring(c.success),e.identity))
        end
    end
end
function N.event(o,c,ownedInstance)
    if not valid(o)or not c then return end
    if not ownedInstance then
        local avatar=o:GetAvatarActorFromActorInfo()
        if not valid(avatar)or avatar:GetAddress()~=c.pawn:GetAddress()then return end
    end
    local cls=N.class(o);local d=defs[cls];local kind=d and d.id or 'other'
    if cls=='GA_Hun_HeiMoShang_SWT_C'then kind='switch'end
    local combat=false
    for _,name in ipairs(N.read(o,'AbilityTags').tags)do if name:match('^Ability%.Action[%.]')then combat=true;break end end
    local r=N.ref(o)
    local manual=kind=='switch'and N.isManualEntry and N.isManualEntry(o,c)==true or false
    return {kind=kind,ref=r,identity=r.path..'@'..r.address,count=r.count,combat=combat,manual=manual}
end
local activationOrder={switch=1,extra=2,first=3,second=4}
local function compareActivations(a,b)
    local ap,bp=activationOrder[a.kind]or 5,activationOrder[b.kind]or 5
    if ap~=bp then return ap<bp end
    return a.identity<b.identity
end
function N.activations(c)
    local out={}
    -- Bounded cached player instances, not a world scan. This path is independent
    -- of PlayTimeline's reflected thunk: ordinary native playback can bypass it.
    for key,r in pairs(refs)do
        local o=N.resolve(r)
        if o and o.bIsActive==true then
            local e=N.event(o,c,true)
            if e then out[#out+1]=e end
        elseif not o then refs[key]=nil end
    end
    table.sort(out,compareActivations)
    return out
end
function N.buff(duration)
    assert(ctx and ctx.eligible and duration>0,'invalid buff context')
    N.removeBuff()
    local p='/PBZCombatAsset/ActorData/Players/Hun/Weapon/Tang/UpgradeData/GE_Weapon_Tang_Buff_Lv1.Default__GE_Weapon_Tang_Buff_Lv1_C'
    local original=assert(N.find(p),'Chi blade effect not loaded')
    assert(original.DurationPolicy==2,'Chi duration policy changed')
    assert(original.DurationMagnitude.MagnitudeCalculationType==0,'Chi magnitude calculation changed')
    local found=false
    for i=1,#original.GEComponents do local component=N.unwrap(original.GEComponents[i])
        if N.class(component)=='TagRequirementsDurationGameplayEffectComponent' then
            assert(not found,'multiple Chi shortening rules');found=true
            if component.bEnabled then
                ruleEdit={object=component,old=true};component.bEnabled=false
                assert(component.bEnabled==false,'Chi shortening rule suspension failed')
            end
        end
    end
    assert(found,'Chi shortening rule unavailable')
    local magnitude=original.DurationMagnitude.ScalableFloatMagnitude
    durationEdit={object=original,old=magnitude.Value,new=duration}
    local actual
    local ok,err=pcall(function()
        magnitude.Value=duration
        -- Value is float32 in-engine. Record its rounded value for conflict checks.
        durationEdit.new=magnitude.Value
        assert(math.abs(magnitude.Value-duration)<0.001,'Chi duration write failed')
        local list={}
        buffHandle=saveHandle(ctx.asc:BP_ApplyGameplayEffectToSelf(original:GetClass(),1,ctx.asc:MakeEffectContext()),list,'Chi')
        actual=gas():GetActiveGameplayEffectTotalDuration(buffHandle.handle)
        assert(math.abs(actual-duration)<0.1,'Chi effect duration readback failed')
    end)
    -- Restore the shared duration in this callback, before another game frame.
    local restored,restoreError=pcall(restoreDuration)
    if not ok or not restored then
        local cleaned,cleanupError=pcall(N.removeBuff)
        error(tostring(err or restoreError)..'; cleanup='..tostring(cleaned)..' '..tostring(cleanupError))
    end
    N.log(string.format('Chi applied: %.3fs handle=%d',actual,buffHandle.handle.Handle))
end
local reductionNames={'TakenReductionMultiplier_Physical','TakenReductionMultiplier_Elemental'}
local function protectionEffect(name,owner,templates)
    owner=owner or ctx;templates=templates or protectionTemplates
    local stem='GE_MA_'..name..'_0_Mul'
    local original=assert(N.find('/PBZCombatAsset/Config/AttributesModifyEffect/'..stem..'.'..stem),'duration asset missing: '..name)
    assert(original.DurationPolicy==2 and #original.GEComponents==0 and #original.Modifiers==1,'duration asset contract changed')
    local mod=N.unwrap(original.Modifiers[1])
    assert(N.text(mod.Attribute.AttributeName)==name and mod.ModifierOp==1,'attribute modifier mismatch')
    assert(mod.ModifierMagnitude.MagnitudeCalculationType==3 and N.text(mod.ModifierMagnitude.SetByCallerMagnitude.DataName)=='AttributeOpMagnitude','SetByCaller contract changed')
    local private=templates[name]
    if not valid(private)then
        -- Native Template copying preserves GameplayAttribute.FieldPath, which
        -- cannot be reconstructed from a reflected-field Lua table either.
        private=StaticConstructObject(original:GetClass(),owner.asc,FName('None'),EObjectFlags.RF_Transient,0,false,false,original)
        assert(valid(private) and private:GetAddress()~=original:GetAddress(),'private effect construction failed')
        assert(private:GetOuter():GetAddress()==owner.asc:GetAddress(),'private effect outer mismatch')
        assert(private.DurationPolicy==2 and #private.GEComponents==0 and #private.Modifiers==1,'private duration effect copy failed')
        local own=N.unwrap(private.Modifiers[1])
        assert(own:GetStructAddress()~=mod:GetStructAddress(),'modifier storage is shared')
        -- Engine MultiplyCompound, NOT AddAttributeBuff's unsupported name-table
        -- lookup. Only this private definition is changed; its policy stays 2
        -- throughout active-effect removal and expiration.
        own.ModifierOp=4
        assert(own.ModifierOp==4 and mod.ModifierOp==1,'private compound modifier failed')
        templates[name]=private
    end
    assert(private.DurationPolicy==2 and N.unwrap(private.Modifiers[1]).ModifierOp==4,'private effect changed')
    return private
end
local function attributes(owner)
    owner=owner or ctx
    local out={}
    for _,name in ipairs(reductionNames)do local a=owner.pawn.AttributeSetBase[name]
        out[name]={base=a.BaseValue,current=a.CurrentValue}
    end
    return out
end
local function checkAttributes(before,ratio,owner)
    owner=owner or ctx
    for _,name in ipairs(reductionNames)do local a=owner.pawn.AttributeSetBase[name];local b=before[name]
        assert(math.abs(a.BaseValue-b.base)<0.00001,'BASE VALUE CHANGED: '..name..'; do not retry')
        assert(math.abs(a.CurrentValue-b.current*ratio)<0.0001,string.format('unexpected current multiplier: %s; before=%.8f expected=%.8f actual=%.8f',name,b.current,b.current*ratio,a.CurrentValue))
    end
end
function N.damageTakenLease(c,ratio,duration,onLease)
    assert(c and c.alive and valid(c.pawn)and valid(c.asc),'invalid incoming-damage context')
    assert(type(ratio)=='number'and ratio>=1 and ratio<=11,'invalid incoming-damage multiplier')
    assert(type(duration)=='number'and duration>0 and duration<math.huge,'invalid incoming-damage duration')
    assert(type(onLease)=='function','incoming-damage ownership callback required')
    local lease={scope=c.scope,handles={},templates={},before=attributes(c),ratio=ratio}
    function lease:remove()
        removeList(self.handles)
        self.templates={}
    end
    function lease:remaining()
        if #self.handles~=#reductionNames then return 0 end
        local left=math.huge
        for _,r in ipairs(self.handles)do
            if not valid(r.asc)or not valid(r.pawn)then return 0 end
            left=math.min(left,gas():GetActiveGameplayEffectRemainingDuration(r.pawn,r.handle))
        end
        return math.max(0,left)
    end
    onLease(lease) -- retain ownership before the first native side effect
    local ok,err=pcall(function()
        for _,name in ipairs(reductionNames)do
            -- Separate private definitions and handles from Moqi Guard.
            local ge=protectionEffect(name,c,lease.templates)
            specBridge.apply(ge,c.pawn,c.asc,ratio,duration,function(h)
                local record=saveHandle(h,lease.handles,name,c)
                assert(math.abs(gas():GetActiveGameplayEffectTotalDuration(record.handle)-duration)<.05,'incoming-damage duration readback failed')
            end)
        end
        checkAttributes(lease.before,ratio,c)
    end)
    if not ok then
        local cleaned,why=pcall(function()lease:remove()end)
        error(tostring(err)..'; incoming-damage cleanup='..tostring(cleaned)..' '..tostring(why))
    end
    return lease
end
function N.verifyDamageTakenRestored(c,before)checkAttributes(before,1,c)end
function N.protect(duration)
    assert(ctx and ctx.eligible,'invalid protection context')
    duration=duration or balance.switchGuardSeconds
    N.unprotect()
    local before=attributes()
    local ok,err=pcall(function()
        for _,name in ipairs(reductionNames)do
            local ge=protectionEffect(name)
            specBridge.apply(ge,ctx.pawn,ctx.asc,balance.guardDamageMultiplier,duration,function(h)
                local r=saveHandle(h,handles,name)
                assert(math.abs(gas():GetActiveGameplayEffectTotalDuration(r.handle)-duration)<0.05,'duration readback failed: '..name)
            end)
        end
        checkAttributes(before,balance.guardDamageMultiplier)
        if balance.guardSuperArmorEnabled then
            saveHandle(lib('PBZCombatAsset.Default__PBZCombatUtils'):ApplyAbstractEndure(ctx.pawn,
                tag('CharacterState.Hitreact.Endure.Stand.Abstract.Hun.HeavyWeaponAttack'),duration),handles,'HeavyWeaponAttack endure')
        end
    end)
    if not ok then
        local cleaned,cleanupError=pcall(N.unprotect)
        error(tostring(err)..'; cleanup='..tostring(cleaned)..' '..tostring(cleanupError))
    end
    N.log('protection applied: Base unchanged; Current x'..balance.guardDamageMultiplier..'; owned duration handles='..#handles..'; seconds='..duration..'; superArmor='..tostring(balance.guardSuperArmorEnabled))
end
function N.timedEffect(c,cls,duration,onHandle,allowOffWeapon)
    assert(c and(c.eligible or allowOffWeapon==true)and c.alive and valid(cls),'invalid timed effect context')
    local result
    specBridge.apply(cls:GetCDO(),c.pawn,c.asc,nil,duration,function(h)
        assert(type(h.Handle)=='number'and h.Handle>=0,'timed effect has no removable handle')
        result={Handle=h.Handle,bPassedFiltersAndWasExecuted=h.bPassedFiltersAndWasExecuted}
        -- The effect already exists. Register ownership before any later
        -- readback can throw, so the caller's recovery retains its handle.
        if onHandle then onHandle(result)end
        assert(math.abs(gas():GetActiveGameplayEffectTotalDuration(result)-duration)<.05,'timed effect duration readback failed')
    end)
    return assert(result,'timed effect Spec was not consumed')
end
function N.preflight()
    if preflightPassed then return true end
    if not ctx or not ctx.eligible or not ctx.alive then
        if expiryProbe then N.unprotect();expiryProbe=nil end
        return false
    end
    if expiryProbe then
        if ctx.now<expiryProbe.untilTime then return false end
        for _,r in ipairs(handles)do
            assert(gas():GetActiveGameplayEffectRemainingDuration(r.pawn,r.handle)<=0,'owned effect failed natural expiry')
        end
        checkAttributes(expiryProbe.before,1)
        N.unprotect();expiryProbe=nil;preflightPassed=true
        N.log('NATIVE PREFLIGHT PASSED: Base unchanged; explicit removal and natural expiry verified; no reduction template edits')
        return true
    end
    assert(not buffHandle and #handles==0,'preflight cannot replace an existing owned effect')
    -- One synchronous game-thread callback, with no simulated frame between apply
    -- and removal. Validate real UE4SS marshalling before asking for combat tests.
    local errors={};local before=attributes()
    for _,name in ipairs(reductionNames)do
        N.log(string.format('PREFLIGHT BASELINE %s Base=%.8f Current=%.8f',name,before[name].base,before[name].current))
    end
    for _,test in ipairs({{'Chi',function()N.buff(20)end,N.removeBuff},{'Protection',N.protect,N.unprotect}})do
        local ok,err=pcall(test[2]);local cleaned,cleanupError=pcall(test[3])
        if not ok or not cleaned then
            local message=test[1]..': '..tostring(err)..'; cleanup='..tostring(cleaned)..' '..tostring(cleanupError)
            N.log('NATIVE PREFLIGHT FAILED '..message);errors[#errors+1]=message
        else N.log('NATIVE PREFLIGHT OK '..test[1])end
    end
    assert(#errors==0,table.concat(errors,' | '))
    checkAttributes(before,1)
    N.protect(0.3)
    expiryProbe={before=before,untilTime=ctx.now+0.6}
    N.log('NATIVE PREFLIGHT waiting for engine natural expiry (0.3s)')
    return false
end
function N.recover()
    expiryProbe=nil
    local errors={}
    for _,fn in ipairs({N.unprotect,N.removeBuff,comboOff,function()if N.extraRoute then N.extraRoute('normal')end end,function()ledger:restore()end})do
        local ok,err=pcall(fn);if not ok then errors[#errors+1]=tostring(err)end
    end
    assert(#errors==0,table.concat(errors,' | '))
end
return N
