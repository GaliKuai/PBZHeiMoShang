-- Pure state machine. The adapter owns every native effect and reversible edit.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local balance=dofile(dir..'balance_plan.lua')
function M.new(api)
    local s={stage='idle',seen={},stopped=false}
    local GUARD_SECONDS=balance.switchGuardSeconds
    local function log(x) if api.log then api.log(x) end end
    local function status(c,remaining,total)if api.status then api.status(c,remaining,total or GUARD_SECONDS)end end
    local function clearGuard()
        api.unprotect();s.guardUntil=nil;s.guardTotal=nil;s.guardPending=false;s.ultimateGuardUntil=nil;s.ultimateGuardTotal=nil;s.protectedUntil=nil;status(nil,0)
    end
    local function clearChain(reason)
        local changed=s.stage~='idle'
        api.route('normal')
        s.stage='idle';s.source=nil;s.follow=nil;s.ended=nil;s.success=false;s.extra=false
        if changed then log('chain cleared: '..reason) end
    end
    local function detach(reason)
        clearGuard();clearChain(reason);api.removeBuff();s.entry=nil;s.deadline=nil;s.buffPending=false;s.ctx=nil
    end
    local function attach(c)
        if s.ctx and (s.ctx.scope~=c.scope or c.now<s.ctx.now) then detach('avatar/world changed');s.seen={} end
        s.ctx=c
    end
    local function syncBuff(c)
        if s.buffPending and c.eligible and s.deadline and c.now<s.deadline then
            api.buff(s.deadline-c.now);s.buffPending=false
        end
    end
    local function syncGuard(c)
        if s.guardUntil and c.now>=s.guardUntil then s.guardUntil=nil end
        if s.ultimateGuardUntil and c.now>=s.ultimateGuardUntil then s.ultimateGuardUntil=nil;s.ultimateGuardTotal=nil end
        local untilTime=math.max(s.guardUntil or 0,s.ultimateGuardUntil or 0)
        if untilTime<=c.now then
            if s.protectedUntil or s.guardPending then clearGuard();log('Moqi Guard expired')end
            return
        end
        local remaining=untilTime-c.now
        if c.eligible and(not s.protectedUntil or math.abs(s.protectedUntil-untilTime)>.025)then
            api.protect(remaining);s.protectedUntil=untilTime;s.guardPending=false
        end
        if c.eligible and s.protectedUntil then s.guardPending=false end
        local total=(s.ultimateGuardUntil or 0)>=(s.guardUntil or 0)and s.ultimateGuardTotal or(s.guardTotal or GUARD_SECONDS)
        if not s.guardPending then status(c,remaining,total)end
    end
    function s:ultimateGuard(c,remaining,total)
        if self.stopped then return end
        if c then attach(c)end
        c=c or self.ctx
        self.ultimateGuardUntil=c and remaining>0 and(c.now+remaining)or nil
        self.ultimateGuardTotal=self.ultimateGuardUntil and(total or remaining)or nil
        if c and c.alive and c.eligible then syncGuard(c)
        elseif self.protectedUntil then clearGuard()end
    end
    local function success(c)
        if s.stage=='switch' and not s.success and api.active(s.source) and c.success then
            s.success=true;s.deadline=s.entry+s.entrySeconds+s.perfectAdd;s.buffPending=true
            syncBuff(c)
            s.extra=api.extra and api.extra(c,s.source)==true or false
            api.route(s.extra and'entry_extra'or'entry')
            s.guardTotal=s.manual and balance.manualGuardSeconds or balance.switchGuardSeconds
            s.guardUntil=c.now+s.guardTotal;s.guardPending=true;syncGuard(c)
            log('switch perfect dodge: entry deadline +'..s.perfectAdd..'s; A -> '..(s.extra and'AAABB -> AAAAA -> AAAAAB'or'AAAAA (extra not ready)'))
            log('Moqi Guard / 魔气护体: granted once for '..s.guardTotal..'s; manual='..tostring(s.manual))
        end
    end
    function s:begin(c,e)
        if self.stopped then return end
        attach(c)
        if not c.alive then detach('dead');return end
        -- PlayTimeline can be called more than once inside one activation.
        if self.seen[e.identity]==e.count then return end
        self.seen[e.identity]=e.count
        if e.kind=='switch' then
            log('switch activation observed: '..e.identity..' count='..tostring(e.count))
            -- A manual entry dodge may run while the LT buff is still active.
            -- Replace only the entry lease; the longer LT protection survives.
            if self.ultimateGuardUntil then self.guardUntil=nil;self.guardTotal=nil;self.guardPending=false;syncGuard(c)else clearGuard()end
            clearChain('new switch');api.removeBuff()
            self.manual=e.manual==true
            self.entrySeconds=self.manual and balance.manualChiSeconds or balance.switchChiSeconds
            self.perfectAdd=self.manual and balance.manualPerfectChiAdd or balance.switchPerfectChiAdd
            self.entry=c.now;self.deadline=c.now+self.entrySeconds;self.buffPending=true
            self.stage='switch';self.source=e.ref
            syncBuff(c);success(c)
            log('HeiMoShang entry: Chi blade '..self.entrySeconds..'s; manual='..tostring(self.manual))
            return
        end
        success(c)
        local handoff=not self.ended or c.now<=self.ended+0.15
        if c.eligible and handoff and e.kind=='extra' and self.stage=='switch' and self.success and self.extra then
            self.stage='extra';self.follow=e.ref;self.ended=nil
            api.route('extra')
            log('follow-up native AAABB: keeps existing Moqi Guard deadline')
        elseif c.eligible and handoff and e.kind=='first' and self.success
            and(self.stage=='extra'or(self.stage=='switch'and not self.extra))then
            self.stage='first';self.follow=e.ref;self.ended=nil
            api.route('first')
            log('follow-up AAAAA: keeps existing Moqi Guard deadline')
        elseif c.eligible and handoff and e.kind=='second' and self.stage=='first' then
            self.stage='second';self.follow=e.ref;self.ended=nil
            api.route('normal')
            log('follow-up AAAAAB: keeps existing Moqi Guard deadline')
        elseif e.combat and self.stage~='idle' then clearChain('other action') end
    end
    function s:finish(c,ref,cancelled)
        if self.stopped or not self.ctx or self.ctx.scope~=c.scope then return end
        -- GAS can cancel the outgoing ability during a valid combo handoff.
        -- The route has a 150ms handoff window. The five-second guard is an
        -- independent timed buff and survives action endings/cancels.
        if cancelled then log('ability ended via cancel; timed Moqi Guard retained / bounded handoff') end
        if self.stage=='switch' and api.same(ref,self.source) then self.ended=c.now
        elseif (self.stage=='extra' or self.stage=='first' or self.stage=='second') and api.same(ref,self.follow) then
            if self.stage=='second' then clearChain('second ended') else self.ended=c.now end
        end
    end
    function s:tick(c)
        if self.stopped then api.recover();return end
        if not c then if self.ctx then detach('no local avatar') end;return end
        local leftWeapon=self.sampleScope==c.scope and self.sampleEligible and not c.eligible
        self.sampleScope=c.scope;self.sampleEligible=c.eligible
        attach(c)
        if not c.alive then detach('dead');return end
        if leftWeapon then detach('weapon changed');api.refresh();return end
        -- The actual SWT class identifies the incoming weapon before equip tags settle.
        if not c.eligible and (not self.entry or c.now-self.entry>0.5) then
            if self.entry or self.stage~='idle'or self.protectedUntil or self.ultimateGuardUntil then detach('weapon changed') end
            api.refresh()
            return
        end
        syncBuff(c);success(c);syncGuard(c)
        if self.deadline and c.now>=self.deadline then api.removeBuff();self.deadline=nil end
        if self.stage~='idle' then
            local ref=self.stage=='switch' and self.source or self.follow
            if not api.active(ref) and not self.ended then self:finish(c,ref) end
            if self.ended and c.now>self.ended+0.15 then clearChain('combo ended/cancelled') end
        end
        api.refresh()
    end
    function s:stop(reason)
        self.stopped=true
        -- Independent recovery attempts: a failed effect removal must not prevent tags restoring.
        local errors={}
        for _,fn in ipairs({clearGuard,function()status(nil,0)end,api.removeBuff,function()api.route('normal')end,api.recover}) do
            local ok,err=pcall(fn);if not ok then errors[#errors+1]=tostring(err) end
        end
        log('stopped: '..tostring(reason)..'; recovery failures='..table.concat(errors,' | '))
    end
    return s
end
return M
