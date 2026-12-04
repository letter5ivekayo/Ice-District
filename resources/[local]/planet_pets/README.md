# Hovering Planet — FiveM head-orbit pet

A golden, ringed planet with a friendly face. It is cosmetic, has no collision, and slowly orbits the character’s head with a gentle bob.

## Install

1. Put the `planet_pets` folder into your FiveM server’s `resources` folder (a category such as `[local]` is fine). Keep the `stream` folder in place.
2. With OneSync enabled, add `ensure planet_pets` to `server.cfg` and start the resource.
3. In game, type `/planet` to toggle the pet. Nearby players on the same server can see it. The pet hides in vehicles and while the character is dead.

The settings at the top of `client.lua` control the orbit and facing. By default, the planet circles 38 cm from the head centre and 18 cm above the head bone, takes 7 seconds per lap, and bobs 1.5 cm up and down from center every 3.2 seconds. Its face points outward. Set `faceYawOffset` to `90` to make it face along its path, or set `orbitDirection` to `-1` to reverse the orbit. If the ring clips a hat or hair, increase `orbitRadius` or `orbitUp`.

The prop files in `stream` keep their internal model name, `meshy_hover_planet`; do not rename them.

Standalone resource: no ESX or QBCore required. The native assets are GTA V Legacy / Gen8. The YDR embeds its own color texture, so there is no separate YTD. The orbit and hover are performed by the runtime script, not a baked model animation. Live FiveM placement and multiplayer behavior still need an in-game check.
