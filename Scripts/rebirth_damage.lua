-- Configurable incoming physical/element vulnerability; owned transient effects.
-- No damage-event sender hooks, AI classification or payload mutation.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local balance=dofile(dir..'balance_plan.lua')
function M.new(N)
    local MULTIPLIER=1+balance.rebirthVulnerabilityPercent/100
    local s={stopped=false,active=false}
    function s:release()
        self.active=false;self.masked=nil
        if self.lease then self.lease:remove();self.lease=nil end
        self.scope=nil
    end
    function s:stop(reason)
        self.stopped=true
        local ok,err=pcall(function()self:release()end)
        if not self.reported then
            self.reported=true
            N.log('REBIRTH DEBUFF stopped; awakening/weapon lock/music remain active: '..tostring(reason)..(ok and ''or'; cleanup pending: '..tostring(err)))
        end
    end
    local function apply(c,duration)
        return N.damageTakenLease(c,MULTIPLIER,duration,function(lease)s.lease=lease end)
    end
    function s:update(c,enabled)
        if self.stopped then
            if self.lease and(self.cleanupAttempts or 0)<3 then
                self.cleanupAttempts=(self.cleanupAttempts or 0)+1
                pcall(function()self:release()end)
            end
            return
        end
        if not c or not c.alive or self.scope and self.scope~=c.scope then self:release()end
        if not c or not c.alive then return end
        if not balance.rebirthVulnerabilityEnabled then
            if self.lease then self:release()end
            return -- disabled means no transient preflight effect either
        end
        if self.preflightScope~=c.scope then
            if not c.eligible and not enabled then return end
            local probe=apply(c,1)
            local a=c.pawn.AttributeSetBase
            local p,e=a.TakenReductionMultiplier_Physical.CurrentValue,a.TakenReductionMultiplier_Elemental.CurrentValue
            probe:remove();self.lease=nil
            N.verifyDamageTakenRestored(c,probe.before)
            self.preflightScope=c.scope
            N.log(string.format('REBIRTH DEBUFF PREFLIGHT PASSED: x%g applied and removed; Physical %.8f -> %.8f; Element %.8f -> %.8f; Base unchanged',MULTIPLIER,
                probe.before.TakenReductionMultiplier_Physical.current,p,probe.before.TakenReductionMultiplier_Elemental.current,e))
        end
        if not enabled then
            if self.lease then self:release();N.log('REBIRTH DEBUFF removed: native revive restored')end
            return
        end
        if self.lease and self.lease:remaining()>120 then
            self.active=true
            local a=c.pawn.AttributeSetBase
            if self.masked and a.TakenReductionMultiplier_Physical.CurrentValue>0 and a.TakenReductionMultiplier_Elemental.CurrentValue>0 then
                self.masked=nil
                N.log(string.format('REBIRTH DEBUFF x%g active after zero-damage protection: Physical %.8f; Element %.8f',MULTIPLIER,
                    a.TakenReductionMultiplier_Physical.CurrentValue,a.TakenReductionMultiplier_Elemental.CurrentValue))
            end
            return
        end
        self:release()
        local lease=apply(c,999)
        self.lease=lease;self.scope=c.scope;self.active=true
        local b=lease.before;local attrs=c.pawn.AttributeSetBase
        self.masked=b.TakenReductionMultiplier_Physical.current<=0 or b.TakenReductionMultiplier_Elemental.current<=0
        N.log(string.format('REBIRTH DEBUFF x%g %s: Physical %.8f -> %.8f; Element %.8f -> %.8f; owned effects=2; lease999s',MULTIPLIER,
            self.masked and 'applied; native zero-damage protection masks the test'or'verified',
            b.TakenReductionMultiplier_Physical.current,attrs.TakenReductionMultiplier_Physical.CurrentValue,
            b.TakenReductionMultiplier_Elemental.current,attrs.TakenReductionMultiplier_Elemental.CurrentValue))
    end
    return s
end
return M
