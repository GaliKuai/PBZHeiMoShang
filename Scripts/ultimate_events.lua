-- Native success callbacks and per-frame auto-defense. No global RNG/tag patches.
local E={}
-- Startup snapshot shared with the rest of the mod; the two auto-defense
-- switches are user settings, so read them once instead of polling files.
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local balance=dofile(dir..'balance_plan.lua')
function E.install(s,N,hook,touch,object,own,tag,tagText,bulletOf,typeOf,idOf,award,buffed,identity,cleanLease)
    local function get(o,k)local ok,v=pcall(function()return o[k]end);if ok then return v end end
    local function ownerId(b)
        local o=object(b and get(b,'BulletOwnerAvatar'))
        if not o and b then local ok,v=pcall(function()return b:GetOwnerAvatar()end);if ok then o=object(v)end end
        return o and o:GetAddress()
    end
    local function marker(f,c,handle,kind)
        local b=bulletOf(f);if not b then return end
        local key=idOf(f,c,handle);if not key then return end
        local m={key=key,kind=kind,hit=get(f,'HitGameTime')or 0,untilTime=c.now+.6,bullet=b:GetAddress()}
        s.markers[m.bullet]=m;return m
    end
    local function matching(f,c,kind)
        local b=bulletOf(f);local m=b and s.markers[b:GetAddress()]
        local hit=get(f,'HitGameTime')or 0
        if m and m.kind==kind and c.now<=m.untilTime and math.abs(hit-m.hit)<.05 then return m end
    end
    local function nearHit(f,c)
        local hit=get(f,'HitGameTime')
        return type(hit)=='number'and(hit<0 or get(f,'IsHit')==true or(hit<=c.now+.04 and hit>=c.now-.1))
    end
    local function safeState(c)
        return s.ready and c and c.eligible and c.alive and buffed(c)
            and c.asc:GetGameplayTagCount(tag('CharacterState.Immortal.Execution'))==0
            and c.asc:GetGameplayTagCount(tag('CharacterState.AbilityState.InSpecialPerform'))==0
    end
    local function retry(f,c,handle,kind)
        local key=idOf(f,c,handle);if not key then return end
        local r=s.tried[key]
        if r and(r.done or c.now-r.time<.02)then return end
        r={time=c.now};s.tried[key]=r;return r
    end
    hook('/PBZDeflectSystem/Abilities/BP_PlayerPerfectDodge_Base.BP_PlayerPerfectDodge_Base_C:Do Perfect Dodge',function(context,handle,data)
        local a=object(context);local c=touch();local f=N.unwrap(data)
        if not c or not c.eligible or not c.alive or not a or not own(a,c)or not a.bIsActive or typeOf(f,'red')~=3 then return end
        local current=a['Current Frame'];local last=object(a['Last Timeline'])
        if not last or tagText(current.DeflectResult)~='Deflect.Result.Perfect'or not object(current.SourceBullet)then return end
        if N.manualDodgeNoReward and N.manualDodgeNoReward(a,c,f)then return end
        -- One confirmed dodge action, shared with deferred success-event route.
        local key='dodge/'..identity(a,c);local b=bulletOf(f)
        award(c,'perfect_dodge',key,'red',matching(f,c,'red')~=nil,ownerId(b))
    end)
    local specialHooked=false
    local function setupSpecialDodge()
        if specialHooked then return end
        specialHooked=hook('/PBZDeflectSystem/Abilities/BP_Hun_PerfectDodge_ExecutionBase.BP_Hun_PerfectDodge_ExecutionBase_C:Do Perfect Dodge',function(context,handle,data)
            local a=object(context);local c=touch()
            if not c or not c.eligible or not c.alive or not a or not own(a,c)then return end
            local f=get(a,'Current Frame');local b=bulletOf(f);local expected=bulletOf(N.unwrap(data))
            if not b or not expected or b:GetAddress()~=expected:GetAddress()then return end
            if tagText(get(f,'DeflectResult'))~='Deflect.Result.Perfect'or typeOf(f,'red')~=3 then return end
            if N.manualDodgeNoReward and N.manualDodgeNoReward(a,c,f)then return end
            award(c,'perfect_dodge','dodge/'..identity(a,c),'red',matching(f,c,'red')~=nil,ownerId(b))
            N.log('ULTIMATE special perfect body CONFIRMED class='..N.class(a)..' activation='..a.ActivationCount)
        end,nil,true)
        if specialHooked then N.log('ULTIMATE special perfect hook ready: shared execution base')end
    end
    setupSpecialDodge() -- may load only when a boss grants its counter ability
    hook('/Script/GameplayAbilities.GameplayAbility:SendGameplayEvent',function(context,event,payload)
        if tagText(N.unwrap(event))~='GameplayEvent.Ability.Action.PerfectDodge.Defender'then return end
        local a=object(context);local c=touch();local data=N.unwrap(payload)
        if not c or not c.eligible or not c.alive or not a or not own(a,c)then return end
        local b=object(get(data,'OptionalObject'));if not b then return end
        local key='dodge/'..identity(a,c)
        -- The common blueprint sends this BEFORE virtual Do Perfect Dodge.
        -- Ordinary and BDEx overrides then populate Current Frame differently.
        -- Retain only UObject identities; verify the finished frame next sample.
        s.pendingDodges[key]={ability=s._ref(a),bullet=s._ref(b),activation=a.ActivationCount,expires=c.now+.5}
    end)
    function s:drainPerfectDodges(c)
        for key,p in pairs(self.pendingDodges)do
            local a=self._resolve(p.ability);local b=self._resolve(p.bullet)
            if c.now>p.expires or not a or not b or a.ActivationCount~=p.activation or not own(a,c)then
                self.pendingDodges[key]=nil
            else
                local f=get(a,'Current Frame');local source=bulletOf(f)
                if source and source:GetAddress()==b:GetAddress()then
                    local result=tagText(get(f,'DeflectResult'))
                    if result=='Deflect.Result.Perfect'and typeOf(f,'red')==3 then
                        if not(N.manualDodgeNoReward and N.manualDodgeNoReward(a,c,f))then award(c,'perfect_dodge',key,'red',matching(f,c,'red')~=nil,ownerId(b))end
                        N.log('ULTIMATE common perfect dodge CONFIRMED class='..N.class(a)..' activation='..p.activation)
                        self.pendingDodges[key]=nil
                    elseif result=='Deflect.Result.Perfect'and typeOf(f)~=nil then
                        self.pendingDodges[key]=nil -- known normal/blue result, no red resource
                    end
                end
            end
        end
    end
    hook('/PBZCombatAsset/ActorData/Players/Hun/Abilities/HeiMoShang/GA_Hun_HeiMoShang_SWT.GA_Hun_HeiMoShang_SWT_C:EventReceived_9D3643E74809765B510F079850780FE7',function(context,payload)
        local a=object(context);local c=touch()
        if not c or not a or not own(a,c)or not c.alive or not c.success then return end
        local p=N.unwrap(payload);local source=object(p.Instigator);local key='switch/'..identity(a,c)
        if N.isManualEntry and N.isManualEntry(a,c)then
            if N.markManualEntryHit then N.markManualEntryHit(a,c,object(p.OptionalObject))end
            N.log('BLACK SHACHI no gain: manual entry perfect activation='..a.ActivationCount)
            return
        end
        if c.eligible then award(c,'switch_perfect',key,nil,false,source and source:GetAddress())
        else s.pendingSWT={scope=c.scope,key=key,source=source and source:GetAddress(),untilTime=c.now+.6}end
    end)
    hook('/SGameExecution/GA/GA_ExecutionAbilityBase.GA_ExecutionAbilityBase_C:Stop Execution Invulnerable',function(context)
        local a=object(context);local c=touch()
        if not c or not a or not own(a,c)or not a.bIsActive then return end
        local info=a['Execution Info'];local executor=object(info.Executor)
        if info.IsTarget==true or not executor or executor:GetAddress()~=c.pawn:GetAddress()then return end
        award(c,'execution','execution/'..identity(a,c))
    end)
    hook('/PBZCombatAsset/Prototypes/Abilities/Base/GA_SimpleExecution_Base.GA_SimpleExecution_Base_C:K2_OnEndAbility',function(context,cancelled)
        local a=object(context);local c=touch()
        if not c or not a or not own(a,c)or N.unwrap(cancelled)==true then return end
        award(c,'execution','simple/'..identity(a,c))
    end)
    hook('/PBZDeflectSystem/BPL_DeflectUtils.BPL_DeflectUtils_C:Play Impact',function(_,ability,handle,data)
        local a=object(ability);local c=touch();local f=N.unwrap(data)
        if not s.ready or not c or not c.eligible or not c.alive or not a or not own(a,c)or typeOf(f)~=2 then return end
        local result=tagText(f.DeflectResult)
        if result~='Deflect.Result.Perfect'and result~='Deflect.Result.PerfectCounter'then return end
        -- The native completed impact is the success proof. An LT marker only
        -- identifies auto defense; it must not exclude a manual perfect parry.
        -- Frame handles can differ between native routes for the same hit.
        local key=idOf(f,c,nil);if not key then return end
        local m=matching(f,c,'blue');local automatic=m~=nil
        local gained=award(c,automatic and'auto_deflect'or'perfect_deflect','blue/'..key,'blue',automatic)
        if m then m.untilTime=c.now+.05 end
        if gained then N.log('ULTIMATE blue Perfect CONFIRMED automatic='..tostring(automatic)..' result='..result..' handle='..tostring(N.unwrap(handle)))end
    end)
    hook('/PBZDeflectSystem/Abilities/BP_PerfectDodgePassive.BP_PerfectDodgePassive_C:Try Auto Dodge',function(context,handle,data)
        if not balance.autoPerfectDodge then return end
        local passive=object(context);local c=touch();local f=N.unwrap(data);local h=N.unwrap(handle)
        if not safeState(c)or not passive or not own(passive,c)or not nearHit(f,c)or typeOf(f,'red')~=3 then return end
        local r=retry(f,c,h,'red');if not r then return end
        local m=marker(f,c,h,'red');if not m then return end
        local input=assert(N.find('/PBZDeflectSystem/Input/IA_Dodge.IA_Dodge'),'native dodge input missing')
        local activated=c.component:TryActivateExternalActionAbilityInterruptLowerByTag(tag('Ability.Action.Hun.PerfectDodge'),input,-5)
        if activated then r.done=true;N.log('ULTIMATE auto red native request accepted handle='..h)
        else s.markers[m.bullet]=nil end
    end)
    hook('/PBZDeflectSystem/Abilities/BP_PlayerDeflectPassive.BP_PlayerDeflectPassive_C:Try Activate Stance Ability On Frame',function(context,handle,data)
        if not balance.autoPerfectBlock then return end
        local passive=object(context);local c=touch();local f=N.unwrap(data);local h=N.unwrap(handle)
        if not safeState(c)or not passive or not own(passive,c)or not nearHit(f,c)or typeOf(f)~=2 then return end
        -- Let an equally imminent native red/Dodge frame take priority.
        local component=object(passive['Deflect Component'])
        if component then local frame={};local red=component:GetNearestValidReceivedFrame(360,.04,true,-1,frame)
            if red>=0 then return end
        end
        local r=retry(f,c,h,'blue');if not r then return end
        local m=marker(f,c,h,'blue');if not m then return end
        passive['Give Perfect Window'](passive)
        local stance=passive['Stance Ability Tag'];local priority=passive['Stance Action Priority']
        local input=assert(N.find('/PBZDeflectSystem/Input/IA_Deflect.IA_Deflect'),'native stance input missing')
        local activated=c.asc:GetGameplayTagCount(stance)>0
        if not activated then
            local phase=tagText(c.component.ActionPhase)
            if phase=='CharacterState.Action.Phase.Cancel'or phase=='CharacterState.Action.Phase.Combo'then
                activated=c.component:ForceActivateExternalActionAbilityByTag(stance,input,priority)
            else activated=c.component:TryActivateExternalActionAbilityInterruptLowerByTag(stance,input,priority)end
        end
        if activated then r.done=true;N.log('ULTIMATE auto blue native stance request accepted handle='..h)
        else s.markers[m.bullet]=nil end
    end)
    hook('/PBZDeflectSystem/Abilities/BP_StanceAction_Base_Player.BP_StanceAction_Base_Player_C:Get Deflect Result',function(context,data)
        if not balance.autoPerfectBlock then return end
        local a=object(context);local c=touch();local f=N.unwrap(data)
        if not s.ready or not c or not c.alive or not c.eligible or not buffed(c)or not a or not own(a,c)or typeOf(f)~=2 then return end
        -- Includes the game's own assist activation and a held stance during the
        -- LT buff. This is a scoped result override, never AlwaysPerfect globally.
        if not matching(f,c,'blue')then marker(f,c,nil,'blue')end
        return tag('Deflect.Result.Perfect')
    end)
    hook('/MagCombatAbilities/Abilities/BP_ActionAbilityBase.BP_ActionAbilityBase_C:K2_OnEndAbility',function(context)
        local a=object(context);local c=touch()
        if not c or not a or not own(a,c)or N.class(a)~='GA_Hun_HeiMoShang_C1_C'then return end
        local p=s.plans[identity(a,c)]
        if p and not p.started then s.model:resolve(p.token,false);p.failed=true end
        if s.effects then s.effects:endExit(c,a)end
    end)
    N.log('ULTIMATE auto defense: dodge='..tostring(balance.autoPerfectDodge)..' block='..tostring(balance.autoPerfectBlock))
    return setupSpecialDodge
end
return E
