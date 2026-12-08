-- Startup-only, bounded JSON configuration. No game hooks, writes or polling.
-- Numeric entries are {default,min,max}; switch entries are {default,'boolean'}.
local M={}
M.schema={
    mainSeconds={20,.1,3600},exitAddSeconds={10,.1,3600},attackMultiplier={1.1,.1,10},
    guardDamageMultiplier={.6,.01,1},guardSuperArmorEnabled={true,'boolean'},
    switchChiSeconds={20,.1,3600},switchPerfectChiAdd={10,0,3600},switchGuardSeconds={5,.1,3600},
    manualChiSeconds={10,.1,3600},manualPerfectChiAdd={5,0,3600},manualGuardSeconds={6.5,.1,3600},
    manualCostMode={'fixed','enum','fixed|percent'},
    manualCostFixed={56,0,100000},manualCostPercent={12,0,100},manualRefund={.5,0,1},
    exitPhysicalMultiplier={.2,0,10},exitElementalMultiplier={.2,0,10},exitAngerMultiplier={4,0,10},
    autoPerfectDodge={false,'boolean'},autoPerfectBlock={false,'boolean'},
    rebirthAllowWeaponSwitch={false,'boolean'},
    rebirthVulnerabilityEnabled={true,'boolean'},rebirthVulnerabilityPercent={400,0,1000},
    rebirthAwakeningEnabled={true,'boolean'},rebirthAwakeningSeconds={999,.1,3600},
    rebirthMusicEnabled={true,'boolean'},
    rebirthMusicFastSwitch={true,'boolean'},rebirthMusicFadeSeconds={.1,0,5},
    rebirthMusicVolumePercent={150,0,200},
    rebirthMusicTrack={'chihei_chuancheng','enum','chihei_chuancheng|chihei_juebie'},
}
local MAX_BYTES=65536
-- Parse JSON as data only. Objects, arrays and wrong-typed values are parsed so
-- one bad setting can fall back without discarding other valid settings.
local function decode(text)
    local i,n=1,#text
    local function fail()error('invalid JSON near byte '..i,0)end
    local function ws()while i<=n and text:sub(i,i):match('[ \t\r\n]')do i=i+1 end end
    local function stringValue()
        if text:sub(i,i)~='"'then fail()end;i=i+1
        local out={}
        while i<=n do
            local c=text:sub(i,i);i=i+1
            if c=='"'then return table.concat(out)end
            if c=='\\'then
                local e=text:sub(i,i);i=i+1
                local escapes={['"']='"',['\\']='\\',['/']='/',b='\b',f='\f',n='\n',r='\r',t='\t'}
                if escapes[e]then c=escapes[e]
                elseif e=='u'then
                    local function hex()
                        local h=text:sub(i,i+3);if #h~=4 or not h:match('^%x%x%x%x$')then fail()end
                        i=i+4;return tonumber(h,16)
                    end
                    local code=hex()
                    if code>=0xD800 and code<=0xDBFF then
                        if text:sub(i,i+1)~='\\u'then fail()end;i=i+2
                        local low=hex();if low<0xDC00 or low>0xDFFF then fail()end
                        code=0x10000+(code-0xD800)*0x400+low-0xDC00
                    elseif code>=0xDC00 and code<=0xDFFF then fail()end
                    c=utf8.char(code)
                else fail()end
            elseif c:byte()<32 then fail()end
            out[#out+1]=c
        end
        fail()
    end
    local value
    value=function(depth)
        if depth>16 then fail()end;ws();local c=text:sub(i,i)
        if c=='{'or c=='['then
            local object=c=='{';local close=object and'}'or']';i=i+1;ws()
            local result,seen={},{}
            if text:sub(i,i)==close then i=i+1;return result,object and'object'or'array'end
            while true do
                local key=#result+1
                if object then ws();key=stringValue();ws();if seen[key]or text:sub(i,i)~=':'then fail()end;seen[key]=true;i=i+1 end
                local v,kind=value(depth+1)
                -- Preserve null as a non-number sentinel for field validation.
                result[key]=kind=='null'and{}or v
                ws();local separator=text:sub(i,i);i=i+1
                if separator==close then break end
                if separator~=','then fail()end
            end
            return result,object and'object'or'array'
        end
        if c=='"'then return stringValue(),'string'end
        for literal,v in pairs({['true']=true,['false']=false,['null']='null'})do
            if text:sub(i,i+#literal-1)==literal then i=i+#literal;return v,literal=='null'and'null'or'boolean'end
        end
        local start=i
        if c=='-'then i=i+1 end
        if text:sub(i,i)=='0'then i=i+1
        elseif text:sub(i,i):match('[1-9]')then repeat i=i+1 until not text:sub(i,i):match('%d')
        else fail()end
        if text:sub(i,i)=='.'then
            i=i+1;if not text:sub(i,i):match('%d')then fail()end
            repeat i=i+1 until not text:sub(i,i):match('%d')
        end
        if text:sub(i,i):match('[eE]')then
            i=i+1;if text:sub(i,i):match('[+-]')then i=i+1 end
            if not text:sub(i,i):match('%d')then fail()end
            repeat i=i+1 until not text:sub(i,i):match('%d')
        end
        local number=tonumber(text:sub(start,i-1));if not number then fail()end
        return number,'number'
    end
    if text:sub(1,3)=='\239\187\191'then i=4 end
    local root,kind=value(0);ws();if i<=n then fail()end
    if kind~='object'then error('config root must be a JSON object',0)end
    return root
end
local function read(path)
    local f=io.open(path,'rb');if not f then return end
    local ok,data=pcall(function()return f:read(MAX_BYTES+1)end);f:close()
    if not ok then error('config file read failed',0)end
    return data
end
M.readText=read -- bounded, read-only text input shared with Mod Menu
function M.load(path,reader,log)
    log=log or function(message)print('[PBZHeiMoShang] CONFIG '..message..'\n')end
    local settings={};for key,r in pairs(M.schema)do settings[key]=r[1]end
    local ok,data=pcall(reader or read,path)
    if not ok or data==nil then log('unavailable; defaults used: '..path);return settings end
    if type(data)~='string'or #data>MAX_BYTES then log('file exceeds 64 KiB or is unreadable; defaults used');return settings end
    local parsed,values=pcall(decode,data)
    if not parsed then log(tostring(values)..'; defaults used');return settings end
    local legacyRatio=values.manualCostRatio
    if values.manualCostPercent==nil and type(legacyRatio)=='number' and legacyRatio>=0 and legacyRatio<=1 then
        values.manualCostPercent=legacyRatio*100
    end
    local accepted,rejected,unknown=0,0,0
    for key,r in pairs(M.schema)do
        local v=values[key]
        if v~=nil then
            if r[2]=='boolean'then
                if type(v)=='boolean'then
                    settings[key]=v;accepted=accepted+1
                else
                    rejected=rejected+1
                    log(key..' must be true or false; default '..tostring(r[1])..' used')
                end
            elseif r[2]=='enum'then
                local allowed=false
                for choice in r[3]:gmatch('[^|]+')do if v==choice then allowed=true end end
                if allowed then settings[key]=v;accepted=accepted+1
                else rejected=rejected+1;log(key..' must be one of '..r[3]..'; default '..r[1]..' used')end
            elseif type(v)=='number'and v==v and math.abs(v)<math.huge and v>=r[2]and v<=r[3]then
                settings[key]=v;accepted=accepted+1
            else
                rejected=rejected+1
                log(key..' must be a finite number in ['..r[2]..', '..r[3]..']; default '..r[1]..' used')
            end
        end
    end
    for key in pairs(values)do
        if not M.schema[key] and key~='manualCostRatio' and key~='manualCostMinimum' then unknown=unknown+1 end
    end
    if unknown>0 then log(unknown..' unknown setting(s) ignored; see config guide')end
    log('loaded once: '..path..'; accepted='..accepted..' rejected='..rejected..'; changes require game restart')
    return settings
end
return M
