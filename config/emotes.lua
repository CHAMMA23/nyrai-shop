local emotes = {
    wave = { label = 'Wave', dict = 'friends@frj@ig_1', anim = 'wave_a', flag = 49 },
    salute = {
        label = 'Salute',
        dict = 'mp_player_int_uppersalute',
        anim = 'mp_player_int_salute',
        flag = 49,
    },
    cheer = { label = 'Cheer', dict = 'amb@world_human_cheering@male_a', anim = 'base', flag = 1 },
    clap = { label = 'Clap', dict = 'amb@world_human_cheering@male_a', anim = 'base', flag = 49 },
    lean = { label = 'Lean', scenario = 'WORLD_HUMAN_LEANING' },
    crossarms = {
        label = 'Cross Arms',
        dict = 'amb@world_human_hang_out_street@female_arms_crossed@base',
        anim = 'base',
        flag = 49,
    },
    dance = {
        label = 'Dance',
        dict = 'anim@amb@nightclub@dancers@podium_dancers@',
        anim = 'hi_dance_facedj_17_v2_male^5',
        flag = 1,
    },
    peace = {
        label = 'Peace',
        dict = 'mp_player_int_upperpeace_sign',
        anim = 'mp_player_int_peace_sign',
        flag = 49,
    },
}

for id, dance in pairs(require 'config.dances') do
    emotes[id] = dance
end
return emotes
