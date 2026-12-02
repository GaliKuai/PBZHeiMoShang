-- The native priority updater queries the ability CDO, not the active instance.
-- Scope CDO overrides to our explicit local UpdateActionPriority call only.
local M={value=-6}
local CLASS='GA_Hun_HeiMoShang_SWT_C'
local SWITCHES={
    '/PBZCombatAsset/Prototypes/Abilities/Base/BP_SwitchAttack_Base.BP_SwitchAttack_Base_C:GetActionPriority',
    '/PBZCombatAsset/Prototypes/Abilities/BP_SwitchAttack_Default.BP_SwitchAttack_Default_C:GetActionPriority',
}
local ACTION='/MagCombatAbilities/Abilities/BP_ActionAbilityBase.BP_ActionAbilityBase_C:K2_CanActivateAbility'
function M.new(N,classify)
    local s={callbacks={},installed=false,stopped=false,blocked=0}
    local function same(a,b)return N.valid(a)and N.valid(b)and a:GetAddress()==b:GetAddress()end
    local function own(a,c)
        if not N.valid(a)then return false end
        return same(a:GetAvatarActorFromActorInfo(),c.pawn)
    end
    local function valid(r,c)
        local a=r and r.object
        return c and c.alive and c.eligible and r and r.scope==c.scope and N.valid(a)and a:GetAddress()==r.address and N.path(a)==r.path
            and N.class(a)==CLASS and a.ActivationCount==r.count and a.bIsActive and own(a,c)
    end
    local function remember(a,c,handle,cdo)
        local r=s.current
        if not r or r.address~=a:GetAddress()or r.scope~=c.scope or r.count~=a.ActivationCount then
            r={object=a,address=a:GetAddress(),path=N.path(a),count=a.ActivationCount,scope=c.scope};s.current=r
        end
        if handle then r.handle=handle;r.cdo=cdo;r.component=c.component end
        return r
    end
    local function spec(c)
        if not N.valid(c.asc)then return end
        local items=c.asc.ActivatableAbilities.Items
        local function match(i)
            local p=N.unwrap(items[i]);local base=p and N.unwrap(p.Ability)
            if p and N.valid(base)and N.class(base)==CLASS and not p.PendingRemove and not p.RemoveAfterActivation then return p,base end
        end
        local r=s.spec
        if r and r.scope==c.scope and r.index<=#items then
            local p,base=match(r.index);if p and p.Handle.Handle==r.handle then return p,base end
        end
        for i=1,#items do local p,base=match(i)
            if p then s.spec={scope=c.scope,index=i,handle=p.Handle.Handle};return p,base end
        end
    end
    local function active(c)
        if valid(s.current,c)and s.current.handle then return s.current end
        local p,base=spec(c)
        if p then for _,field in ipairs({'NonReplicatedInstances','ReplicatedInstances'})do local a=p[field]
            for i=1,#a do local o=N.unwrap(a[i])
                if N.valid(o)and o.bIsActive and own(o,c)and classify(o,c)then return remember(o,c,p.Handle.Handle,base)end
            end
        end end
        -- Direct instance queries are also supported without a spec borrow.
        if valid(s.current,c)then return s.current end
        s.current=nil
    end
    local function release(c)
        local r=s.applied;s.applied=nil;s.override=nil
        if r and valid(r,c)and same(r.component,c.component)then
            s.resetting=true
            local ok,err=pcall(function()c.component:UpdateActionPriority({Handle=r.handle},1)end)
            s.resetting=nil;assert(ok,err)
        end
        s.current=nil
    end
    function s:stop()
        self.stopped=true
        local ok,c=pcall(N.context);release(ok and c or nil)
        self.spec=nil
    end
    function s:update(c)
        if self.stopped then return end
        if not c or not c.alive or not c.eligible then release(c);self.spec=nil;return end
        local r=active(c)
        if not r or not r.handle then return end
        if self.applied and self.applied.scope==r.scope and self.applied.address==r.address and self.applied.count==r.count then return end
        -- This call only updates priority; it never activates or retries input.
        local frame={record=r,used=false};self.override=frame
        local ok,err=pcall(function()c.component:UpdateActionPriority({Handle=r.handle},M.value)end)
        self.override=nil
        assert(ok,err);assert(frame.used,'native CDO priority query was not observed')
        self.applied=r
        N.log('MANUAL PRIORITY active=-6; local native CDO query verified; activation='..r.count..'; normal switch priority retained')
    end
    function s:install()
        if self.installed or self.stopped then return end
        local function safe(fn)
            local f=function(...)
                if s.stopped then return end
                local ok,value=pcall(fn,...)
                if not ok then
                    N.log('MANUAL PRIORITY error: '..tostring(value))
                    local clean,why=pcall(function()s:stop()end)
                    if not clean then N.log('MANUAL PRIORITY recovery error: '..tostring(why))end
                    return
                end
                return value
            end
            self.callbacks[#self.callbacks+1]=f;return f
        end
        local priority=safe(function(context)
            local c=N.context();local a=N.unwrap(context)
            if s.resetting or not c or not c.alive or not c.eligible or not N.valid(a)or N.class(a)~=CLASS then return end
            local frame=s.override;local r=frame and frame.record
            if r and same(a,r.cdo)and valid(r,c)and same(r.component,c.component)then frame.used=true;return M.value end
            -- Unscoped CDO requests (including foreign actors) retain defaults.
            if a.bIsActive and own(a,c)and classify(a,c)then remember(a,c);return M.value end
        end)
        local hooks=0
        for _,path in ipairs(SWITCHES)do if N.find(path)then RegisterHook(path,priority);hooks=hooks+1 end end
        assert(hooks>0 and N.find(ACTION),'manual priority hooks unavailable')
        RegisterHook(ACTION,safe(function(context)
            local c=N.context();local a=N.unwrap(context)
            if not c or not c.alive or not c.eligible or not own(a,c)or not active(c)then return end
            local tags=N.read(a,'AbilityTags');local stance=false
            for _,list in ipairs({tags.tags,tags.parents})do for _,name in ipairs(list)do if name=='Ability.Action.Stance'then stance=true end end end
            if not stance then return end
            self.blocked=self.blocked+1
            if self.blocked<=8 then N.log('MANUAL PRIORITY kept incoming dodge over held-LB stance')end
            return false
        end))
        self.installed=true;N.log('MANUAL PRIORITY READY: manual entry -6, native CDO scoped update; LB alone retained')
    end
    return s
end
return M
