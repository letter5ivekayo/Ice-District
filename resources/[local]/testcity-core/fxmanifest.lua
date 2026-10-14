fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'testcity-core'
description 'Dev/test helpers for Test City'
version '0.2.0'

shared_script 'config.lua'
client_scripts { 'client/*.lua' }
server_scripts { 'server/*.lua' }

dependency 'qb-core'
