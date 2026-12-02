-- Lease only the two original LB+heavy rows in the black weapon's own binding.
-- Preserve every other B/combo row and restore the lease on unequip or failure.
local M={}
local INPUT='/PBZInput/InputActions/IA_AttackH_Press.IA_AttackH_Press'
local ASSET='/PBZCombatAsset/ActorData/Players/Hun/Weapon/HeiMoShang/AIM_HeiMoShang_HeavyAttack.AIM_HeiMoShang_HeavyAttack'
local CLASS='/PBZCombatAsset/ActorData/Players/Hun/Abilities/HeiMoShang/GA_Hun_HeiMoShang_SWT.GA_Hun_HeiMoShang_SWT_C'
local SPECIAL='Ability.Action.Hun.Special.Tang.Buff'
local PRIORITY=-6
local MARK='PBZHeiMoShang priority incoming dodge'
local REQUIRED={'CharacterState.Space.Ground','CharacterState.AbilityState.Stance.HoldingStanceKey'}
local OLD={REQUIRED[1],REQUIRED[2],'CharacterState.WeaponUpgrade.Tang.CanBuff'}
local function equal(a,b)
    if #a~=#b then return false end
    local seen={};for _,v in ipairs(a)do seen[v]=true end
    for _,v in ipairs(b)do if not seen[v]then return false end end;return true
end
function M.new(N)
    local s={}
    local function ref(o)return {object=o,address=o:GetAddress(),path=N.path(o)}end
    local function resolve(r)
        if r and N.valid(r.object)and r.object:GetAddress()==r.address and N.path(r.object)==r.path then return r.object end
    end
    local function row(o,r)
        local x=N.unwrap(N.unwrap(o.Bindings[r.group]).NormalData[r.field][r.index])
        assert(N.text(x.TriggerTag.TagName)==SPECIAL,'manual input row identity changed')
        return x
    end
    local function fill(x,cls,required,ignored,requiredParents,ignoredParents)
        x.DebugAbility=cls;N.write(x,'RequiredTags',required,requiredParents);N.write(x,'IgnoredTags',ignored,ignoredParents)
    end
    local function interruptOff(o,lease)
        local group=N.unwrap(o.Bindings[lease.group]);local a=group.NormalData.InterruptLower;local keep={}
        for i=1,#a do local x=N.unwrap(a[i])
            -- StrProperty is an FString userdata in the installed UE4SS, not
            -- a Lua string. Normalize before comparing or retaining it across
            -- Empty(), which destroys the owning native row.
            local description=N.text(x.Description)
            local owned=description==MARK or(lease.writingInterrupt and i==lease.index)
            if not owned then keep[#keep+1]={description=description,trigger=N.text(x.TriggerTag.TagName),cls=x.DebugAbility,required=N.read(x,'RequiredTags'),ignored=N.read(x,'IgnoredTags')}end
        end
        -- These trigger rows have only scalar/reference fields and two tag
        -- containers. Rebuild foreign rows in two passes to preserve their data.
        a:Empty()
        for i,x in ipairs(keep)do
            a[i]={Description=x.description,TriggerTag={TagName=FName(x.trigger)}}
            fill(N.unwrap(a[i]),x.cls,x.required.tags,x.ignored.tags,x.required.parents,x.ignored.parents)
        end
        assert(#a==#keep,'manual interrupt row removal count mismatch')
        for i=1,#a do assert(N.text(N.unwrap(a[i]).Description)~=MARK,'owned manual interrupt row survived cleanup')end
        assert(group.ActionPriority==PRIORITY or group.ActionPriority==lease.oldPriority,'external manual input priority conflict')
        group.ActionPriority=lease.oldPriority;assert(group.ActionPriority==lease.oldPriority,'manual input priority restore failed')
    end
    function s:remove()
        local lease=self.owned;if not lease then return end
        local o=resolve(lease.binding)
        if o then for _,r in ipairs(lease.rows)do
            local x=row(o,r);local current=N.read(x,'RequiredTags')
            local partial=r.writing and #current.tags<=#REQUIRED
            if partial then for i,v in ipairs(current.tags)do if v~=REQUIRED[i]then partial=false;break end end end
            assert(equal(current.tags,REQUIRED)or equal(current.tags,r.old.tags)or partial,'external manual input condition conflict')
            local p=N.path(x.DebugAbility)
            assert(p==CLASS or p==r.debugPath,'external manual input class conflict')
            x.DebugAbility=r.debugObject;N.write(x,'RequiredTags',r.old.tags,r.old.parents)
            assert(equal(N.read(x,'RequiredTags').tags,r.old.tags)and N.path(x.DebugAbility)==r.debugPath,'manual input restore failed')
        end end
        if o and lease.priority then interruptOff(o,lease.priority)end
        self.owned=nil
    end
    function s:update(c)
        if not c or not c.alive or not c.eligible then self:remove();return false end
        if self.owned and self.owned.scope~=c.scope then self:remove()end
        if self.owned then return true end
        local input,cls=N.find(INPUT),N.find(CLASS)
        if not input or not cls or not c.component.InputBindings:Contains(input)then return false end
        local bindings=N.unwrap(c.component.InputBindings:Find(input)).Bindings
        local o
        for i=1,#bindings do local b=N.unwrap(bindings[i]);if N.path(b)==ASSET then o=b;break end end
        if not o then return false end
        local rows={}
        for group=1,#o.Bindings do local g=N.unwrap(o.Bindings[group])
            for _,field in ipairs({'Actions','Combos'})do local a=g.NormalData[field]
                for index=1,#a do local x=N.unwrap(a[index])
                    if N.text(x.TriggerTag.TagName)==SPECIAL then
                        local old=N.read(x,'RequiredTags');assert(equal(old.tags,OLD),'unexpected original manual input conditions')
                        assert(not N.valid(x.DebugAbility),'unexpected original manual input debug class')
                        rows[#rows+1]={group=group,field=field,index=index,old=old,debugObject=x.DebugAbility,debugPath=N.path(x.DebugAbility)}
                    end
                end
            end
        end
        assert(#rows==2 and rows[1].field=='Actions'and rows[2].field=='Combos','expected exactly two original LB+heavy rows')
        assert(rows[1].group==rows[2].group,'manual input must have a dedicated group')
        local group=N.unwrap(o.Bindings[rows[1].group])
        assert(#group.NormalData.Actions==1 and #group.NormalData.Combos==1 and #group.NormalData.InterruptLower==0 and group.ActionPriority==3,'unexpected original manual input priority/rows')
        -- Record every original before the first write, so partial writes recover.
        self.owned={scope=c.scope,binding=ref(o),rows=rows,priority={group=rows[1].group,oldPriority=group.ActionPriority,index=1,writingInterrupt=false}}
        for _,r in ipairs(rows)do
            r.writing=true
            local x=row(o,r);x.DebugAbility=cls;N.write(x,'RequiredTags',REQUIRED)
            assert(N.path(x.DebugAbility)==CLASS and equal(N.read(x,'RequiredTags').tags,REQUIRED),'manual input readback failed')
            r.writing=false
        end
        group.ActionPriority=PRIORITY
        local p=self.owned.priority;p.writingInterrupt=true
        local a=group.NormalData.InterruptLower
        a[1]={Description=MARK,TriggerTag={TagName=FName(SPECIAL)}}
        fill(N.unwrap(a[1]),cls,REQUIRED,{})
        assert(group.ActionPriority==PRIORITY and #a==1 and N.path(N.unwrap(a[1]).DebugAbility)==CLASS and N.text(N.unwrap(a[1]).Description)==MARK,'manual interrupt priority readback failed')
        assert(equal(N.read(N.unwrap(a[1]),'RequiredTags').tags,REQUIRED),'manual interrupt condition readback failed')
        p.writingInterrupt=false
        N.log('MANUAL INPUT READY: black heavy Actions/Combos/InterruptLower -> SWT; priority=-6; Ground+HoldingStanceKey; other B rows retained')
        return true
    end
    return s
end
return M
