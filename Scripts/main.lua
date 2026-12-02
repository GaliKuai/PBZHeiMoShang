local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local N=dofile(dir..'native.lua')
local balance=dofile(dir..'balance_plan.lua')
local status=dofile(dir..'status_ui.lua').new(N,dir..'../Textures/moqi_guard.png')
local uiError
N.status=function(c,remaining,total)
    local ok,err=pcall(function()status:update(c,remaining,total)end)
    if not ok and tostring(err)~=uiError then uiError=tostring(err);N.log('Moqi HUD error (gameplay stays active): '..uiError)end
end
local controller=dofile(dir..'controller.lua').new(N)
local extra=dofile(dir..'perfect_followup.lua').new(N)
local function updateExtra(c,stop)
    local ok,err=pcall(function()if stop then extra:clear()else extra:update(c)end end)
    if not ok then extra:stop(err)end
end
N.extra=function(c,source)
    local ok,value=pcall(function()return extra:arm(c,source)end)
    if not ok then extra:stop(value);return false end
    return value
end
N.extraRoute=function(mode)
    local ok,err=pcall(function()extra:route(mode)end)
    if not ok then extra:stop(err)end
end
N.ultimateGuard=function(c,remaining,total)
    if c then N.bind(c)end
    controller:ultimateGuard(c,remaining,total)
end
local manualEntry=dofile(dir..'manual_entry.lua').new(N)
local manualError
local function updateManual(c,stop)
    local ok,err=pcall(function()if stop then manualEntry:stop()else manualEntry:update(c)end end)
    if not ok then
        if tostring(err)~=manualError then manualError=tostring(err);N.log('MANUAL ENTRY error (other modules stay active): '..manualError)end
        local clean,why=pcall(function()manualEntry:stop()end)
        if not clean then N.log('MANUAL ENTRY recovery pending: '..tostring(why))end
    end
end
N.isManualEntry=function(a,c)return manualEntry:isManual(a,c)end
N.markManualEntryHit=function(a,c,bullet)return manualEntry:markManualHit(a,c,bullet)end
N.manualDodgeNoReward=function(a,c,data)return manualEntry:blocksDodge(a,c,data)end
local manualCost=dofile(dir..'manual_cost.lua').new(N)
N.manualCostAllowed=function(a,c)return manualCost:allowed(a,c)end
N.manualCostBegin=function(a,c)return manualCost:begin(a,c)end
local function updateCost(c)
    local ok,err=pcall(function()manualCost:update(c)end)
    if not ok then manualCost:stop(err)end
end
local exitDamage=dofile(dir..'exit_damage.lua').new(N)
local remoteExecution=dofile(dir..'remote_execution.lua').new(N)
local remoteError
local function updateRemote(c,stop)
    local ok,err=pcall(function()if stop then remoteExecution:stop(stop)else remoteExecution:update(c)end end)
    if not ok then
        if tostring(err)~=remoteError then remoteError=tostring(err);N.log('REMOTE EXECUTION error: '..remoteError)end
        local clean,why=pcall(function()remoteExecution:stop(err)end)
        if not clean then N.log('REMOTE EXECUTION recovery pending: '..tostring(why))end
    end
end
local damageError
local function updateDamage(c)
    local ok,err=pcall(function()exitDamage:update(c)end)
    if not ok then
        exitDamage.stopped=true -- no repeated hook registrations after a setup failure
        if tostring(err)~=damageError then damageError=tostring(err);N.log('EXIT DAMAGE setup error; module stopped: '..damageError)end
    end
end
local black=dofile(dir..'black_shachi.lua').new()
local blackUI=dofile(dir..'black_shachi_ui.lua').new(N,dir..'../Textures/black_shachi.png')
local ultimate=dofile(dir..'ultimate_native.lua').new(N,black)
local rebirth=dofile(dir..'rebirth_native.lua').new(N,ultimate.effects)
local ultimateError,blackUIError
local function updateUltimate(c,stop)
    local ok,err=pcall(function()if stop then ultimate:stop(stop)else ultimate:update(c)end end)
    if not ok then
        if tostring(err)~=ultimateError then ultimateError=tostring(err);N.log('ULTIMATE error: '..ultimateError)end
        pcall(function()ultimate:stop(err)end)
    end
    local good,why=pcall(function()
        if stop or ultimate.stopped then rebirth:stop(stop or 'ultimate stopped',c)else rebirth:update(c)end
    end)
    if not good then
        N.log('REBIRTH error: '..tostring(why))
        local clean,reason=pcall(function()rebirth:stop(why,c)end)
        if not clean then N.log('REBIRTH cleanup pending: '..tostring(reason))end
    end
    local shown,ui=pcall(function()blackUI:update(not ultimate.stopped and c or nil,black.value)end)
    if not shown and tostring(ui)~=blackUIError then blackUIError=tostring(ui);N.log('BLACK SHACHI HUD error (gameplay stays active): '..blackUIError)end
end
local mixed=dofile(dir..'mixed_deflect.lua').new(N,dofile(dir..'mixed_deflect_plan.lua'))
local mixedError
local function updateMixed(c,stop)
    local ok,err=pcall(function()if stop then mixed:stop(stop)else mixed:update(c)end end)
    if not ok then
        if tostring(err)~=mixedError then mixedError=tostring(err);N.log('MIXED DEFLECT error: '..mixedError)end
        pcall(function()mixed:stop(err)end)
    end
end
local ready=false;local hooks=false;local discoverAt=0;local lastScope;local lastRecoveryError
local pinned={}
local function safe(fn)
    local f=function(...)
        if controller.stopped then return end
        local ok,err=pcall(fn,...)
        if not ok then controller:stop(err)end
    end
    pinned[#pinned+1]=f;return f
end
local function hook()
    if hooks then return end
    -- Optional early notification. Cached activation polling below is authoritative.
    RegisterHook('/Script/LegoAbility.LegoAbility:PlayTimeline',safe(function(context)
        if not ready then return end
        local o=N.unwrap(context);if not N.valid(o)then return end
        local c=N.context();local e=N.event(o,c);if not e then return end
        N.bind(c);controller:begin(c,e)
    end))
    -- Every relevant blueprint calls this parent when ending, including cancellation.
    RegisterHook('/MagCombatAbilities/Abilities/BP_ActionAbilityBase.BP_ActionAbilityBase_C:K2_OnEndAbility',safe(function(context,cancelled)
        if not ready then return end
        local o=N.unwrap(context);local c=N.context();local e=N.event(o,c)
        if e then controller:finish(c,e.ref,N.unwrap(cancelled)==true)end
    end))
    hooks=true;N.log('timeline and end hooks registered')
end
LoopInGameThreadWithDelay(50,function()
    if controller.stopped then
        updateExtra(nil,true)
        updateManual(nil,true)
        updateUltimate(nil,'base controller stopped')
        updateMixed(nil,'main controller stopped')
        updateRemote(nil,'main controller stopped')
        pcall(function()status:hide()end)
        local ok,err=pcall(N.recover)
        if not ok and tostring(err)~=lastRecoveryError then lastRecoveryError=tostring(err);N.log('recovery pending: '..lastRecoveryError)end
        return
    end
    local ok,err=pcall(function()
        local c=N.context()
        if not c then controller:tick(nil);updateExtra(nil);updateCost(nil);updateDamage(nil);updateRemote(nil);updateManual(nil);updateMixed(nil);updateUltimate(nil);ready=false;return end
        -- Refresh the native adapter on every sample; equip state may change
        -- between the slower discovery passes.
        N.bind(c)
        if c.scope~=lastScope then updateManual(nil);lastScope=c.scope;ready=false;discoverAt=0 end
        if c.now>=discoverAt then N.discover(c,16);discoverAt=c.now+0.1 end
        updateExtra(c)
        updateCost(c)
        updateDamage(c)
        updateRemote(c)
        local activations=N.activations(c)
        N.observe(c,activations)
        if N.ready()then
            hook()
            local passed=N.preflight()
            if passed and not ready then
                ready=true
                local shown,uiResult=pcall(function()return status:ensure(c)end)
                if not shown then uiError=tostring(uiResult);N.log('Moqi HUD preparation error: '..uiError)end
                N.log(string.format('READY 1.0.2: switch Chi%g+%gs / manual Chi%g+%gs and Guard%gs / LT%gs, Exit+%gs; native validation pending',balance.switchChiSeconds,balance.switchPerfectChiAdd,balance.manualChiSeconds,balance.manualPerfectChiAdd,balance.manualGuardSeconds,balance.mainSeconds,balance.exitAddSeconds))
                -- Startup can run native preflight and create the HUD. Take a
                -- fresh sample for the first controller tick after those calls.
                activations=N.activations(c)
            end
        end
        if ready then
            for _,e in ipairs(activations)do
                if e.kind~='reborn_passive'then controller:begin(c,e)end
            end
        end
        controller:tick(c)
        if ready and not controller.stopped then updateManual(c);updateMixed(c);updateUltimate(c)end
    end)
    if not ok then controller:stop(err)end
end)
N.log(string.format('starting 1.0.2; black shachi4 / native free Exit / paid manual dodge / Main%gs / Exit Physicalx%g Elementx%g Shachix%g; startup config cached; native validation required',balance.mainSeconds,balance.exitPhysicalMultiplier,balance.exitElementalMultiplier,balance.exitAngerMultiplier))
