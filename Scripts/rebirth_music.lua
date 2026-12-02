-- Both pairs read from fifth-pillar combat on build26936481; titles supplied by player.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local balance=dofile(dir..'balance_plan.lua')
local Volume=dofile(dir..'rebirth_volume.lua')
M.event='/Game/Wwise/Events/Mus/Mus_GamePlay/Mus_GamePlay_XiGu.Mus_GamePlay_XiGu'
M.state='/Game/Wwise/States/Mus/Mus_GamePlay_XiGu/Mus_GamePlay_XiGu-MoYuan_P1.Mus_GamePlay_XiGu-MoYuan_P1'
M.tracks={chihei_juebie={label='赤黑诀别',state=M.state},
    chihei_chuancheng={label='赤黑传承',state='/Game/Wwise/States/Mus/Mus_GamePlay_XiGu/Mus_GamePlay_XiGu-MoYuan_P0.Mus_GamePlay_XiGu-MoYuan_P0'}}
function M.new(N)
    local track=assert(M.tracks[balance.rebirthMusicTrack],'unknown rebirth music choice')
    local s={callbacks={},tried={},active=false,volume=Volume.new(N,balance.rebirthMusicVolumePercent)}
    local function same(a,b)return N.valid(a)and N.valid(b)and a:GetAddress()==b:GetAddress()end
    local function asset(path)
        local o=N.find(path)
        if not o then o=LoadAsset(path)end
        assert(N.valid(o),'rebirth music asset unavailable: '..path)
        return o
    end
    local function quickRestart(c,music)
        if not balance.rebirthMusicFastSwitch then return end
        -- Exact local Gameplay playing-ID only. Never StopAll/ClearMusic here:
        -- ClearMusic also resets native battle bookkeeping, not just audio.
        local previous=music.CurPlayingEvent_Gameplay;local id=music.CurPlayingID_Gameplay
        local story=music.CurPlayingID_Story
        if story and story~=0 and story~=-1 then return end
        if type(id)~='number'or id%1~=0 or id==0 or id==-1 or id< -2147483648 or id>2147483647 then return end
        if not N.valid(previous)or N.class(previous)~='AkAudioEvent'or not N.find('/Script/AkAudio.AkAudioEvent:ExecuteAction')then return end
        if not c.alive or not music.bInBattle or s.scope~=c.scope or not same(music,s.music)then return end
        local ms=math.floor(balance.rebirthMusicFadeSeconds*1000+.5)
        local ok,result=pcall(function()return previous:ExecuteAction(0,nil,id,ms,4)end) -- Stop, exact ID, linear
        if not ok or result~=1 then
            N.log('REBIRTH MUSIC quick stop not confirmed; using native transition: '..tostring(result));return
        end
        local current=music.CurPlayingID_Gameplay
        if not c.alive or c.scope~=s.scope or not music.bInBattle or not same(N.musicSubsystem(c),music)then return false end
        local newStory=music.CurPlayingID_Story
        if newStory and newStory~=0 and newStory~=-1 then return false end
        if not same(music.CurPlayingEvent_Gameplay,previous)or(current~=id and current~=-1)then
            -- Reentrant takeover: do not overwrite the replacement's playing ID.
            return false
        end
        if current==id then
            music.CurPlayingID_Gameplay=-1
            assert(music.CurPlayingID_Gameplay==-1,'music playing-ID invalidation rejected')
        end
        N.log('REBIRTH MUSIC quick restart: previousPlayingID='..id..'; fadeMs='..ms..'; only Gameplay instance stopped')
    end
    function s:release(c)
        self.volume:update(nil)
        local music,wasPlaying=self.music,self.playing;self.playing=false;self.active=false;self.requestedAt=nil;self.playLogged=nil
        -- Never operate on a subsystem from another world or after user/other-mod takeover.
        if wasPlaying and c and self.scope==c.scope and N.valid(music)and same(music.CurPlayingEvent_Gameplay,self.event)then
            music:ClearMusic(.3,true,false)
            music:UpdateGameplayMusic(not music.bInBattle)
        end
    end
    function s:update(c,enabled)
        if not c or not c.alive or (enabled~=true and not self.playing)then self:release(c);return end
        local music=N.musicSubsystem(c)
        if not N.valid(music)then self:release(c);return end
        if self.scope~=c.scope or not same(self.music,music)then
            self.volume:update(nil);self.playing=false;self.scope=c.scope;self.music=music
        end
        self.active=enabled==true and music.bInBattle==true
        if not self.active then self:release(c);return end
        if not N.valid(self.event)or not N.valid(self.state)then self.event=asset(M.event);self.state=asset(track.state)end
        if not self.playing then
            if quickRestart(c,music)==false then return end
            self.requestedAt=c.now;self.playLogged=nil
            self.playing=true -- callbacks can reenter while the original call executes
            local ok,err=pcall(function()music:PlayMusicAndSetState(self.event,self.state,1,true)end)
            if not ok then
                self.playing=false;self.active=false
                pcall(function()music:UpdateGameplayMusic(not music.bInBattle)end)
                error(err)
            end
            N.log('REBIRTH MUSIC active: '..track.label..' / '..balance.rebirthMusicTrack..' / combat only; retained on developer weapon switch')
        end
        local id=music.CurPlayingID_Gameplay
        local story=music.CurPlayingID_Story
        local ownsPlayback=self.playing and type(id)=='number' and id%1==0 and id~=0 and id~=-1
            and (not story or story==0 or story==-1) and same(music.CurPlayingEvent_Gameplay,self.event)
        self.volume:update(ownsPlayback and id or nil)
        if not self.playLogged and self.requestedAt and type(id)=='number'and id~=0 and id~=-1 and same(music.CurPlayingEvent_Gameplay,self.event)then
            self.playLogged=true
            N.log(string.format('REBIRTH MUSIC Gameplay playing-ID observed: %d; request-to-observation %.3fs (not audible-onset measurement)',id,c.now-self.requestedAt))
        end
    end
    function s:install()
        local function hook(path,fn)
            if self.tried[path]then return end
            if not N.find(path)then return end
            self.tried[path]=true
            local callback=function(context,...)
                if not s.active or not s.playing then return end
                local ok,err=pcall(fn,N.unwrap(context),...)
                if not ok then self.active=false;N.log('REBIRTH MUSIC hook error: '..tostring(err))end
            end
            self.callbacks[#self.callbacks+1]=callback;RegisterHook(path,callback)
        end
        local function allowed(music)
            if not same(music,s.music)then return false end
            local c=N.context()
            return c and c.alive and c.scope==s.scope and music.bInBattle==true
        end
        hook('/Script/ProjectPBZ.MusicSubsystem:PlayMusicAndSetState',function(music,event,state,kind)
            if allowed(music)and N.unwrap(kind)==1 then event:set(s.event);state:set(s.state)end
        end)
        hook('/Script/ProjectPBZ.MusicSubsystem:SetMusicState',function(music,state,kind)
            if allowed(music)and N.unwrap(kind)==1 then state:set(s.state)end
        end)
    end
    return s
end
return M
