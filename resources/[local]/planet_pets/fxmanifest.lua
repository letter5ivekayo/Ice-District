fx_version 'cerulean'
game 'gta5'

name 'planet_pets'
description 'A golden planet that gently bobs above the player’s shoulder.'
dependency '/onesync'

files { 'stream/meshy_hover_planet.ytyp' }
data_file 'DLC_ITYP_REQUEST' 'stream/meshy_hover_planet.ytyp'

server_script 'server.lua'
client_script 'client.lua'
