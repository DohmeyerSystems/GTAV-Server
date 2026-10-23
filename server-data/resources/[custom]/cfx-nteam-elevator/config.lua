Config = {}

Config.Brand = 'NTeam Development'
Config.InteractKey = 'E'
Config.InteractDistance = 1.5
Config.DrawDistance = 12.0
Config.FadeDuration = 300
Config.CollisionTimeout = 8000
Config.Marker = { enabled = true, type = 2, scale = 0.22, red = 135, green = 206, blue = 253, alpha = 180 }

-- Original coordinates. Optional heading = 90.0 may be added to any location.
Config.AppartmentLobby = { x = -165.4616, y = -991.3012, z = 29.5126 }
Config.AppartmentIcon = 'home'
Config.AppartmentOne = { x = -151.4349, y = -954.3071, z = 239.2305 }
Config.AppartmentTwo = { x = -160.5766, y = -994.4111, z = 252.4352 }

Config.SpaLobby = { x = -163.9335, y = -987.6642, z = 29.5126 }
Config.SpaLoc = { x = -146.7868, y = -990.8665, z = 189.1334 }

Config.OfficeLobby = { x = -162.6670, y = -983.8533, z = 29.5126 }
Config.OfficeIcon = 'building'
Config.OfficeOne = { x = -153.6317, y = -963.6077, z = 227.0400 }
Config.OfficeTwo = { x = -153.1949, y = -979.0076, z = 219.8272 }

-- Each elevator is independent; every stop can reach the other stops in its group.
Config.Elevators = {
    {
        id = 'apartments', label = 'Apartments', icon = Config.AppartmentIcon,
        stops = {
            { label = 'Apartment Lobby', badge = 'G', coords = Config.AppartmentLobby },
            { label = 'Apartment One', badge = '01', coords = Config.AppartmentOne },
            { label = 'Apartment Two', badge = '02', coords = Config.AppartmentTwo }
        }
    },
    {
        id = 'spa', label = 'Spa', icon = 'spa',
        stops = {
            { label = 'Spa Lobby', badge = 'G', coords = Config.SpaLobby },
            { label = 'Spa', badge = '01', coords = Config.SpaLoc }
        }
    },
    {
        id = 'offices', label = 'Offices', icon = Config.OfficeIcon,
        stops = {
            { label = 'Office Lobby', badge = 'G', coords = Config.OfficeLobby },
            { label = 'Office One', badge = '01', coords = Config.OfficeOne },
            { label = 'Office Two', badge = '02', coords = Config.OfficeTwo }
        }
    }
}
