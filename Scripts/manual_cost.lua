-- Ordinary Shachi only. Native remote GameplayAttribute stays inside its map callback.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local plan=dofile(dir..'balance_plan.lua')
local CONFIG='/PBZCombatAsset/Config/GlobalConfig_Combined_Normal.GlobalConfig_Combined_Normal'
local EVENT='/PBZCombatAsset/ActorData/Players/Hun/Abilities/HeiMoShang/GA_Hun_HeiMoShang_SWT.GA_Hun_HeiMoShang_SWT_C:EventReceived_9D3643E74809765B510F079850780FE7'
function M.new(N)
    local s={records={},callbacks={},stopped=false}
    local function finite(v)return type(v)=='number'and v==v and math.abs(v)<math.huge end
    local function same(a,b)return N.valid(a)and N.valid(b)and a:GetAddress()==b:GetAddress()end
    local function key(a,c)return c.scope..'/'..N.path(a)..'@'..a:GetAddress()..'#'..a.ActivationCount end
    local function current(c)return c.pawn.AttributeSetBase.Shachi.CurrentValue end
    local function maximum(c)return c.pawn.AttributeSetBase.Shachi_Max.CurrentValue end
    local function context(a,c)
        return c and c.alive and N.valid(a)and N.class(a)=='GA_Hun_HeiMoShang_SWT_C'
            and same(a:GetAvatarActorFromActorInfo(),c.pawn)
    end
    local function withAttribute(fn)
        local cfg=N.find(CONFIG)
        if not N.valid(cfg)and type(LoadAsset)=='function'then cfg=LoadAsset(CONFIG)end
        assert(N.valid(cfg),'ordinary Shachi attribute config unavailable')
        local mechanic=cfg['Mechanic Config'];assert(N.valid(mechanic),'mechanic config unavailable')
        local done=false
        -- Same remote-struct route used by the installed training-dummy adapter;
        -- a Lua name table would lose GameplayAttribute.FieldPathProperty.
        for _,field in ipairs({'Percentage Preserved Attributes','Default Attributes'})do
            if not done then mechanic[field]:ForEach(function(k)
                local attribute=k:get()
                if N.text(attribute.AttributeName)=='Shachi'then
                    assert(not done and attribute:type()=='UScriptStruct','Shachi descriptor is not a native remote struct')
                    fn(attribute);done=true
                end
            end)end
        end
        assert(done,'ordinary Shachi remote descriptor missing')
    end
    local function change(c,delta)
        assert(finite(delta),'non-finite resource change')
        local helper=assert(N.find('/Script/SGameAttributes.Default__AttributeUtils'),'native attribute helper unavailable')
        withAttribute(function(attribute)helper:ModifyCharacterAttributeValue(c.pawn,attribute,0,delta)end)
    end
    function s:cost(c,max)
        local base=plan.manualCostFixed
        if plan.manualCostMode=='percent'then
            max=max or maximum(c);assert(finite(max)and max>=0,'invalid Shachi maximum')
            base=max*plan.manualCostPercent/100
        end
        local function has(name)return c.asc:GetGameplayTagCount({TagName=FName(name)})>0 end
        local factor=has('CharacterState.Accessory.HeavyAttackCost.Lv2')and .7
            or has('CharacterState.Accessory.HeavyAttackCost.Lv1')and .85 or 1
        return base*factor
    end
    function s:stop(reason)
        if not self.stopped then N.log('MANUAL COST stopped; future manual activation denied: '..tostring(reason))end
        self.stopped=true;self.readyScope=nil
        -- Keep already paid records so a confirmed success can still refund.
    end
    local function affordableCost(c)
        if s.stopped or s.readyScope~=c.scope then return end
        local value,max=current(c),maximum(c)
        if not finite(value)or not finite(max)or max<=0 or value<0 or value>max+.001 then return end
        local cost=s:cost(c,max)
        if value+.0001>=cost then return cost,value end
    end
    function s:allowed(a,c)
        if self.stopped or not context(a,c)or not c.eligible then return false end
        return affordableCost(c)~=nil
    end
    function s:begin(a,c)
        if not context(a,c)or not c.eligible or not N.isManualEntry(a,c)then return true end
        local id=key(a,c);if self.records[id]then return self.records[id].completed==true end
        local cost,before=affordableCost(c)
        if cost==nil then
            N.log('MANUAL COST denied activation: insufficient Shachi or adapter not ready')
            a:K2_CancelAbility();return false
        end
        local r={time=c.now,scope=c.scope,spent=0,attempted=true};self.records[id]=r
        if cost==0 then r.completed=true;return true end
        local ok,err=pcall(function()change(c,-cost)end)
        local after=current(c);r.spent=math.max(0,before-after)
        if not ok or math.abs(r.spent-cost)>.01 then
            self:stop(err or 'native spend readback mismatch');a:K2_CancelAbility();return false
        end
        r.completed=true
        N.log(string.format('MANUAL COST paid: %.3f; Shachi %.3f -> %.3f; activation=%s',r.spent,before,after,a.ActivationCount))
        return true
    end
    function s:refund(a,c)
        if not context(a,c)or not c.success then return end
        local r=self.records[key(a,c)]
        if not r or r.spent<=0 or r.refundAttempted then return end
        r.refundAttempted=true -- before the call: no replay after partial native failure
        local before=current(c);local amount=math.min(r.spent*plan.manualRefund,math.max(0,maximum(c)-before))
        if amount>0 then change(c,amount)end
        local actual=current(c)-before
        assert(math.abs(actual-amount)<.01,'manual success refund readback mismatch; not retried')
        N.log(string.format('MANUAL COST success refund: %.3f of paid %.3f; requested %g%%; activation=%s',actual,r.spent,plan.manualRefund*100,a.ActivationCount))
    end
    function s:update(c)
        if not c or not c.alive or self.scope~=c.scope then
            self.records={};self.readyScope=nil;self.scope=c and c.scope
        end
        if not c or not c.alive then return end
        for id,r in pairs(self.records)do if c.now-r.time>30 then self.records[id]=nil end end
        if not self.stopped and not self.installed and N.find(EVENT)then
            local callback=function(context)
                local ok,err=pcall(function()local a=N.unwrap(context);local now=N.context();s:refund(a,now)end)
                if not ok then s:stop(err)end
            end
            self.callbacks[#self.callbacks+1]=callback;RegisterHook(EVENT,callback);self.installed=true
        end
        if self.stopped or not self.installed or not c.eligible then return end
        if self.readyScope~=c.scope then
            local before=current(c);local base=c.pawn.AttributeSetBase.Shachi.BaseValue
            local max=maximum(c)
            -- Equipment attributes can settle later than Health. Never run an
            -- additive-zero probe while the resource would be clamped to0.
            if not finite(before)or not finite(base)or not finite(max)or max<=0 or before<0 or before>max+.001 then return end
            change(c,0) -- no spend; verifies preserved native FieldPath and helper routing
            assert(math.abs(current(c)-before)<.001 and math.abs(c.pawn.AttributeSetBase.Shachi.BaseValue-base)<.001,'zero resource preflight changed Shachi')
            self.readyScope=c.scope
            local configuredCost=plan.manualCostMode=='percent' and string.format('%g%% maximum',plan.manualCostPercent)
                or string.format('%g fixed',plan.manualCostFixed)
            N.log(string.format('MANUAL COST READY: ordinary Shachi %s; native accessory discount; success refund %g%%; zero preflight passed',configuredCost,plan.manualRefund*100))
        end
    end
    return s
end
return M
