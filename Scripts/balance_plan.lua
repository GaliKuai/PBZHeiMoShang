-- One immutable-by-convention snapshot shared by all dofile consumers in this VM.
-- Fixed native baselines and resource allowlists are never user configurable.
local key='PBZHeiMoShang_ConfigSnapshot_v1'
local cached=rawget(_G,key);if cached then return cached end
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local Config=dofile(dir..'config.lua')
local settings=Config.load(dir..'../config.json')
dofile(dir..'mod_menu.lua').load(Config,settings,dir..'../../../../../../ProjectPBZ/Content/Paks/~mods/PBZHeiMoShang.txt')
settings.originalAttackMultiplier=1.2
settings.exitDamage={['Damage.Attack.Target.PhysicalDamage']=settings.exitPhysicalMultiplier,
    ['Damage.Attack.Target.ElementDamage']=settings.exitElementalMultiplier,
    ['Damage.Attack.Target.AngerDamage']=settings.exitAngerMultiplier}
settings.exitBulletNames={BD_Hun_HeiMoShang_C_01_New=true,BD_Hun_HeiMoShang_C_02_New=true,
    BD_Hun_HeiMoShang_C_03_New=true,BD_Hun_HeiMoShang_C_04_New=true,BD_Hun_HeiMoShang_C_05_New=true}
rawset(_G,key,settings)
return settings
