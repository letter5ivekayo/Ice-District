fx_version 'cerulean'
game 'gta5'
ui_page 'index.html'
files { 'index.html', 'site-cache.json' }
client_script 'client.lua'
server_script 'server.js'


dependency 'qb-inventory'
server_script 'astro_site.js'
dependency 'oxmysql'
server_scripts { '@oxmysql/lib/MySQL.lua', 'autos.lua' }
