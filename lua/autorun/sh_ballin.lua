-- sounds registered on both realms so server-side EmitSound works
do
    sound.Add( {
        name = "ballinthrow",
        channel = CHAN_WEAPON,
        volume = 1.0,
        level = 140,
        pitch = {80, 95},
        sound = "weapons/iceaxe/iceaxe_swing1.wav"
    } )
    sound.Add( {
        name = "ballinbounce",
        channel = CHAN_STATIC,
        volume = 0.9,
        level = 75,
        pitch = {80, 110},
        sound = "ballin/bounce.wav"
    } )
    sound.Add( {
        name = "ballindunk",
        channel = CHAN_STATIC,
        volume = 1.0,
        level = 160,
        pitch = {95, 100},
        sound = "ballin/dunk.wav"
    } )
    sound.Add( {
        name = "ballindunkadmin",
        channel = CHAN_STATIC,
        volume = 1.0,
        level = 160,
        pitch = {85, 95},
        sound = "ballin/dunk.wav"
    } )
end

-- Shared
ballin_ballsize     = CreateConVar("ballin_ballsize","1.3",FCVAR_ARCHIVE,"The size multiplier for all balls.",0.1,20)
ballin_ballmass     = CreateConVar("ballin_ballmass_multiplier","1",FCVAR_ARCHIVE,"The mass multiplier for all balls.",0.1,100)
ballin_ballforce_multiplier = CreateConVar("ballin_ballforce_multiplier","1",FCVAR_ARCHIVE,"The force multiplier for all balls.",0.1,150)

ballin_trailcolor  = CreateConVar("ballin_trailcolor","255 255 255",FCVAR_ARCHIVE,"The color of the ball trail.")

ballin_jumpforce_multiplier = CreateConVar("ballin_jumpforce_multiplier","1",FCVAR_ARCHIVE,"The force multiplier for ball jump (kickback on player after throw).",0,150)



MsgC(Color(255,137,52),"[Ballin'] Loaded and ")
MsgC(Color(106,255,52),"READY TO GO!\n")

