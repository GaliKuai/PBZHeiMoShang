-- Native per-bullet modifiers. Never edits shared BulletData or ordinary moves.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local plan=dofile(dir..'balance_plan.lua')
local PREFIX='/PBZCombatAsset/ActorData/Players/Hun/BulletData/HeiMoShang/'
function M.new(N)
    local s={rows={},callbacks={},installed={},stopped=false,serial=0}
    local function get(o,k)local ok,v=pcall(function()return o[k]end);if ok then return v end end
    local function object(o)
        o=N.unwrap(o)
        local ok,t=pcall(function()return o:type()end)
        if ok and t=='FWeakObjectPtr'then o=o:Get()end
        if N.valid(o)then return o end
    end
    local function same(a,b)return N.valid(a)and N.valid(b)and a:GetAddress()==b:GetAddress()end
    local function details(module)
        local c=N.context()
        if not c or not c.alive or not module or N.class(module)~='PBZ_BulletAttackModule'then return end
        local bullet=object(get(module,'Bullet'));if not bullet then return end
        local owner=object(get(bullet,'BulletOwnerAvatar'))
        local source=object(get(bullet,'BulletSourceAbility'))
        local data=object(get(module,'BulletData'))or object(get(bullet,'BulletData'))
        if not owner or not same(owner,c.pawn)or not source or N.class(source)~='GA_Hun_HeiMoShang_C1_C'
            or not same(source:GetAvatarActorFromActorInfo(),c.pawn)or not data then return end
        local path=N.path(data);local name=path and path:match('/([^/%.]+)%.[^%.]+$')
        if not name or not plan.exitBulletNames[name]or path~=PREFIX..name..'.'..name then return end
        -- A projectile can outlive its source ability's next activation. Its
        -- existing modifiers must not be multiplied again when that count changes.
        return c.scope..'/'..N.path(module)..'/'..N.path(bullet)..'/'..source:GetAddress()..'/'..path,name
    end
    local function apply(module)
        if s.stopped then return end
        local id,name=details(module);if not id then return end
        local address=module:GetAddress();local old=s.rows[address]
        if old and old.key==id then return end
        local row={key=id,object=module,path=N.path(module),attempted=true};s.rows[address]=row
        -- Record before calls, so partial failure cannot multiply a channel twice.
        for _,channel in ipairs({'Damage.Attack.Target.PhysicalDamage','Damage.Attack.Target.ElementDamage','Damage.Attack.Target.AngerDamage'})do
            module:AddModifier({TagName=FName(channel)},1,plan.exitDamage[channel]) -- EGenericValueModifyType.Multiply
        end
        row.applied=true
        N.log(string.format('EXIT DAMAGE applied: %s; HP Physical x%g Element x%g; enemy Shachi x%g; source/owner verified',name,plan.exitPhysicalMultiplier,plan.exitElementalMultiplier,plan.exitAngerMultiplier))
    end
    local function hook(path,pre,post)
        if s.installed[path]then return true end
        if not N.find(path)then return false end
        local function safe(fn)
            return function(context,...)
                if s.stopped then return end
                local ok,err=pcall(fn,object(context),...)
                if not ok then s.stopped=true;N.log('EXIT DAMAGE stopped (other modules stay active): '..tostring(err))end
            end
        end
        local a,b=safe(pre),post and safe(post)
        s.callbacks[#s.callbacks+1]=a;if b then s.callbacks[#s.callbacks+1]=b end
        RegisterHook(path,a,b);s.installed[path]=true;return true
    end
    function s:update(c)
        if self.stopped then return end
        if c and self.scope~=c.scope then self.rows={};self.scope=c.scope end
        if not c then return end
        -- Initialize establishes a new pooled lifetime. Damage fallbacks cover
        -- reflected calls made before/without the initialization notification.
        hook('/Script/SGameCombatSystem.BulletModuleBase:OnBulletInitialized',function(module)
            if module and N.class(module)=='PBZ_BulletAttackModule'then s.rows[module:GetAddress()]=nil end
        end,apply)
        for _,name in ipairs({'GetModifiedAttackData','DealDamageToAvatar','DealDamageCustom','TryAttack'})do
            hook('/Script/SGameCombatSystem.BulletAttackModule:'..name,apply)
        end
        if not self.ready then
            local n=0;for _ in pairs(self.installed)do n=n+1 end
            if n==5 then self.ready=true;N.log('EXIT DAMAGE READY: five native hook paths; awaiting actual bullet application logs')end
        end
        for address,r in pairs(self.rows)do
            if not N.valid(r.object)or N.path(r.object)~=r.path then self.rows[address]=nil end
        end
    end
    return s
end
return M
