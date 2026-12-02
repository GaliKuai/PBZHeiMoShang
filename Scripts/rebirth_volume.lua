-- The dedicated combat music RTPC is independent of the player's Music slider.
local M={}
M.path='/Game/Wwise/Game_Parameters/Mus/Mus_BattleVolumeModifier.Mus_BattleVolumeModifier'
local apiPath='/Script/AkAudio.Default__AkGameplayStatics'
local global,default=1,0 -- ERTPCValueType, read from the game's AkAudio reflection.
local function resolve(N)
    -- Wwise assets may be collected between game ticks. Resolve the object by its
    -- exact path for each operation, without keeping a UE4SS wrapper in the lease.
    local rtpc=N.find(M.path) or LoadAsset(M.path)
    local api=N.find(apiPath)
    assert(N.valid(api)and N.valid(rtpc)and N.class(rtpc)=='AkRtpc','battle volume RTPC unavailable')
    return api,rtpc
end
local function read(api,rtpc)
    local value,kind={},{}
    api:GetRTPCValue(rtpc,0,global,value,kind,nil)
    if (kind.OutputValueType==global or kind.OutputValueType==default) and
        type(value.Value)=='number' and math.abs(value.Value)<math.huge then
        return value.Value,kind.OutputValueType
    end
end
local function near(a,b)return a and math.abs(a-b)<.01 end
function M.new(N,percent)
    local s={}
    function s:release()
        local l=self.lease
        if not l then return end
        local ok,done=pcall(function()
            local api,rtpc=resolve(N)
            local value,kind=read(api,rtpc)
            if l.restoring then
                return value~=nil and (kind~=global or not near(value,l.target))
            end
            if not value then return false end
            if kind~=global or not near(value,l.target) then
                -- Before read-back the Set and its cleanup may still be queued.
                -- If a different writer is now visible, yield instead of restoring over it.
                if l.confirmed or kind~=l.kind or not near(value,l.base)then return true end
            end
            api:SetRTPCValue(rtpc,l.base,0,nil)
            l.restoring=true
            return false
        end)
        l.cleanupChecks=(l.cleanupChecks or 0)+1
        if ok and done then
            self.lease=nil
            N.log('REBIRTH MUSIC volume released: playingID='..l.id)
        elseif l.cleanupChecks>=20 then
            self.lease=nil
            self.disabled=true
            N.log('REBIRTH MUSIC volume restore unconfirmed: '..tostring(done))
        end
    end
    function s:update(id)
        if percent==100 then return end
        local l=self.lease
        if l and (not id or l.id~=id or l.cleanupChecks)then
            self:release()
            if self.lease then return end
            l=nil
        end
        if not id then self.attempted=nil;return end
        if self.disabled then return end
        if l then
            if l.confirmed then return end
            local ok,value,kind=pcall(function()
                return read(resolve(N))
            end)
            if ok and kind==global and near(value,l.target)then
                l.confirmed=true
                N.log(string.format('REBIRTH MUSIC volume applied: %g%%, playingID=%d, %.2f -> %.2f dB',percent,id,l.base,value))
                return
            end
            l.checks=l.checks+1
            if l.checks>=12 then
                self.disabled=true
                N.log('REBIRTH MUSIC volume write unconfirmed; releasing temporary adjustment')
                self:release()
            end
            return
        end
        if self.attempted==id then return end
        self.attempted=id
        local ok,err=pcall(function()
            local api,rtpc=resolve(N)
            local lease={id=id,checks=0}
            local base,kind=read(api,rtpc)
            assert(base,'battle volume baseline unavailable')
            -- This RTPC takes a dB offset. 0% uses the Wwise attenuation floor.
            local target=math.max(-96,base+20*math.log(percent/100,10))
            if near(base,target)then return end
            lease.base=base;lease.kind=kind;lease.target=target
            self.lease=lease
            api:SetRTPCValue(rtpc,target,0,nil)
        end)
        if not ok then
            N.log('REBIRTH MUSIC volume unavailable: '..tostring(err))
            self:release()
        end
    end
    return s
end
return M
