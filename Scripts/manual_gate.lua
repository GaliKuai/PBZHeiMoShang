-- SGameLegoAbility::CanActivateAbility rejects ForbidActive in the SPEC's
-- DynamicAbilityTags before GAS/Blueprint checks. The current weapon's incoming
-- ability is normally disabled this way. Lease only this local black SWT spec.
local M={}
local FORBID='Ability.Property.ForbidActive'
local CLASS='GA_Hun_HeiMoShang_SWT_C'
local function has(names,name)for _,v in ipairs(names)do if v==name then return true end end;return false end
local function equal(a,b)if #a~=#b then return false end;for i,v in ipairs(a)do if v~=b[i]then return false end end;return true end
function M.new(N)
    local s={}
    local function ref(o)return {object=o,address=o:GetAddress(),path=N.path(o)}end
    local function resolve(r)
        if r and N.valid(r.object)and r.object:GetAddress()==r.address and N.path(r.object)==r.path then return r.object end
    end
    local function find(asc,handle,index)
        if not N.valid(asc)then return end
        local a=asc.ActivatableAbilities.Items
        local function match(i)
            local p=N.unwrap(a[i]);local base=p and N.unwrap(p.Ability)
            if p and(not handle or p.Handle.Handle==handle)and N.valid(base)and N.class(base)==CLASS and not p.PendingRemove and not p.RemoveAfterActivation then return p,i end
        end
        if index and index<=#a then local p,i=match(index);if p then return p,i end end
        for i=1,#a do local p,index=match(i);if p then return p,index end end
    end
    function s:release(current)
        local r=self.owned;if not r then return end
        -- The equipment manager owns the next weapon's gate. Re-adding the
        -- saved "current weapon disabled" tag after unequip would break the
        -- next NORMAL switch back to black. Relinquish without a stale write.
        if current and current.scope==r.scope and current.eligible then
            local asc=resolve(r.asc);local p=asc and find(asc,r.handle,r.index)
            if p then local tags=N.read(p,'DynamicAbilityTags').tags
                if r.pending then
                    -- A failed array append may have dropped unrelated tags.
                    -- This write is still inside the same game-thread operation.
                    N.write(p,'DynamicAbilityTags',r.pending.tags,r.pending.parents)
                    assert(has(N.read(p,'DynamicAbilityTags').tags,FORBID),'partial manual spec gate restore failed')
                    r.pending=nil
                elseif not has(tags,FORBID)then
                    tags[#tags+1]=FORBID;N.write(p,'DynamicAbilityTags',tags)
                    assert(has(N.read(p,'DynamicAbilityTags').tags,FORBID),'manual spec gate restore failed')
                    N.log('MANUAL SPEC GATE restored for current black weapon')
                end
            end
        end
        self.owned=nil
    end
    function s:stop()
        local ok,c=pcall(N.context);self:release(ok and c or nil)
    end
    function s:update(c)
        if not c or not c.alive or not c.eligible then self:release(c);return false end
        if self.owned and self.owned.scope~=c.scope then self:release(c)end
        local r=self.owned
        if r and not resolve(r.asc)then self.owned=nil;r=nil end
        local p,index=find(c.asc,r and r.handle,r and r.index)
        if not p then self:release(c);return false end
        local before=N.read(p,'DynamicAbilityTags');local tags=before.tags
        if not has(tags,FORBID)then return true end
        if not r then r={scope=c.scope,asc=ref(c.asc),handle=p.Handle.Handle,index=index};self.owned=r end
        r.index=index
        local filtered={};for _,name in ipairs(tags)do if name~=FORBID then filtered[#filtered+1]=name end end
        r.pending=before
        N.write(p,'DynamicAbilityTags',filtered)
        local after=N.read(p,'DynamicAbilityTags')
        assert(equal(after.tags,filtered)and not has(after.parents,FORBID),'manual spec gate removal failed or inherited forbid retained')
        r.pending=nil
        r.opens=(r.opens or 0)+1
        if not r.logged then r.logged=true;N.log('MANUAL SPEC GATE READY: removed ForbidActive only from local black SWT spec handle='..r.handle..'; native activation checks retained')end
        if r.opens>1 and r.opens<=4 then N.log('MANUAL SPEC GATE native reassertion reopened count='..r.opens)end
        return true
    end
    return s
end
return M
