Config = {}

-- Commands / default keybinds (players can rebind in Settings > Key Bindings > FiveM)
Config.Command         = 'gapcam'       -- toggle the rear camera on/off
Config.LockCommand     = 'gapcamlock'   -- lock onto / release the closest vehicle
Config.FreeLookCommand = 'gapcamfree'   -- toggle free-look (turn the camera yourself)
Config.ToggleKey       = 'PAGEDOWN'
Config.LockKey         = 'HOME'
Config.FreeLookKey     = 'END'

-- Gap detection (car ahead / car behind)
Config.MaxRange      = 150.0   -- meters, how far ahead/behind to look
Config.MaxLateral    = 20.0    -- meters, ignore cars further than this to the side
Config.PlayersOnly   = false   -- true = ahead/behind panels only count real players
Config.ScanInterval  = 150     -- ms between scans (also how often the lock's line-of-sight is refreshed)

-- Lock to closest vehicle
Config.LockRange        = 100.0  -- meters, closest vehicle must be within this to lock
Config.LockPlayersOnly  = false  -- true = only lock onto real players (skips NPC traffic)
Config.LockLostTime     = 3.0    -- seconds, lock auto-releases if the target stays hidden behind
                                 -- buildings/terrain this long (the arrow hides right away)
Config.LockKeepRange    = 100.0  -- meters, lock auto-releases if the target gets farther than this
                                 -- (should be >= LockRange, otherwise it is raised to LockRange)

-- Display
Config.Units             = 'metric'  -- 'metric' (m / km/h) or 'imperial' (ft / mph)
Config.MinSpeedForTime   = 2.0       -- m/s; below this the time gap shows "--"
Config.ShowHudWithoutCam = false     -- true = gap HUD stays on even when the camera is off
Config.CloseGap          = 0.5       -- seconds, HUD turns red below this
Config.MidGap            = 1.5       -- seconds, HUD turns amber below this

-- Look and feel (the overlay itself lives in html/style.css if you want to move or restyle things)
Config.AccentColor      = '#4da3ff'  -- highlight color (your car on the radar, status dot)
Config.HudBackgroundOpacity = 0.55   -- darkness of the fade behind the top/bottom text and the radar backing: 0 = none, 0.55 = default, 0.85 = very dark
Config.HudUpdateInterval = 50        -- ms between HUD refreshes (50 = ~20 fps, 33 = ~30 fps, raise to save performance)

-- Tracker window (round top-down radar of the locked car, shown while locked)
Config.ShowTracker = true
Config.Tracker = {
    range = 60.0,   -- meters from your car to the edge of the radar
}

-- Camera
Config.Fov = 55.0                -- fixed field of view (lower = tighter, trunk-cam look). The zoom no longer changes this.
Config.CamEase = 0               -- ms of glide when switching to/from the camera. 0 = instant cut (no zoom effect),
                                 -- try 300-500 for a smooth transition from the normal driving view

-- Zoom (mouse wheel while the camera is on). Zoom slides the camera along the way it is looking,
-- so the lens/FOV never changes: scroll up = push the camera forward, scroll down = pull it back.
Config.ZoomEnabled   = true
Config.ZoomMaxIn     = 8.0       -- meters the camera can push forward (zoom in)
Config.ZoomMaxOut    = 15.0      -- meters the camera can pull back (zoom out)
Config.ZoomStep      = 1.5       -- meters moved per scroll notch
Config.ZoomSpeed     = 10.0      -- how quickly it glides to the new position (higher = snappier)
Config.ZoomCollision = true      -- stop the camera pushing through buildings/ground
Config.ZoomCollisionInterval = 50  -- ms between collision checks (async, so it no longer stalls the game; raise to save more)

Config.StartFacing = 'forward'   -- which way the camera points when you turn it on: 'forward' or 'rear'

-- Rear mount. y = offset from the rear edge toward the front (positive = inside the car),
-- z = height above the roof (negative = lower, toward trunk height), pitch = downward tilt in degrees
Config.RearMount = { y = 0.4, z = 0.15, pitch = -4.0 }

-- Free-look
Config.FreeLookDefault = true    -- true = free-look is already on when the camera turns on
Config.LookSensitivity = 8.0     -- degrees per input unit, raise for faster turning
Config.LookPitchMin    = -60.0   -- max look-down angle
Config.LookPitchMax    = 40.0    -- max look-up angle
