-- Checked against CL-302256_JKS-17280 loaded defaults; no generated tag names.
return {
    ["GA_HeiMoShang_RebornPassive"]={id="reborn_passive",observeOnly=true,optional=true,tags={},blocked={}},
    ["GA_Hun_HeiMoShang_AA_C"]={id="aa",tags={"Ability.Action.Hun.Light.AA"},blocked={"CharacterState.Hitreact.Phase.Combo"}},
    ["GA_Hun_HeiMoShang_AAA_C"]={id="third",optional=true,tags={"Ability.Action.Hun.Light.AAA"},blocked={"CharacterState.Hitreact.Phase.Combo"}},
    ["GA_Hun_HeiMoShang_AAABB_C"]={id="extra",optional=true,tags={"Ability.Action.Hun.Heavy.ComboAtk_N3H2"},blocked={"CharacterState.Hitreact.Phase.Combo"}},
    ["GA_Hun_HeiMoShang_AAAAA_C"]={id="first",tags={"Ability.Action.Hun.Light.AAAAA"},blocked={"CharacterState.Hitreact.Phase.Combo"}},
    ["GA_Hun_HeiMoShang_AAAAAA_C"]={id="six",tags={"Ability.Action.Hun.Light.Tang.AAAAAA"},blocked={"CharacterState.Hitreact.Phase.Combo"}},
    ["GA_Hun_HeiMoShang_AAAAAB_C"]={id="second",tags={"Ability.Action.Hun.Heavy.Tang.AAAAAB"},blocked={"CharacterState.Hitreact.Phase.Combo"}},
    ["GA_Hun_HeiMoShang_SWT_C"]={id="switch",tags={"Ability.Action.Hun.Weapon.Switch.Normal","Ability.Action.Hun.Weapon.Switch.Dash"},blocked={}},
    ["GA_Hun_Tang_Buff_C"]={id="buff",tags={"Ability.Action.Hun.Special.Tang.Buff"},blocked={}},
}
