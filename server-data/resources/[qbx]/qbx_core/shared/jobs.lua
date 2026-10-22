---Job names must be lower case (top level table key)
---@type table<string, Job>
-- [ds_wirtschaft] Gehälter laut docs/WIRTSCHAFT.md (Betrag pro Gehaltszahlung alle 10 Minuten)
return {
    ['unemployed'] = {
        label = 'Civilian',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Freelancer',
                payment = 50
            },
        },
    },
    ['police'] = {
        label = 'LSPD',
        type = 'leo',
        defaultDuty = false, -- [ds_wirtschaft] Gehalt nur nach Dienstbeginn auf der Wache
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Recruit',
                payment = 300
            },
            [1] = {
                name = 'Officer',
                payment = 375
            },
            [2] = {
                name = 'Sergeant',
                payment = 450
            },
            [3] = {
                name = 'Lieutenant',
                payment = 525
            },
            [4] = {
                name = 'Chief',
                isboss = true,
                bankAuth = true,
                payment = 600
            },
        },
    },
    ['bcso'] = {
        label = 'BCSO',
        type = 'leo',
        defaultDuty = false, -- [ds_wirtschaft] Gehalt nur nach Dienstbeginn auf der Wache
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Recruit',
                payment = 300
            },
            [1] = {
                name = 'Officer',
                payment = 375
            },
            [2] = {
                name = 'Sergeant',
                payment = 450
            },
            [3] = {
                name = 'Lieutenant',
                payment = 525
            },
            [4] = {
                name = 'Chief',
                isboss = true,
                bankAuth = true,
                payment = 600
            },
        },
    },
    ['sasp'] = {
        label = 'SASP',
        type = 'leo',
        defaultDuty = false, -- [ds_wirtschaft] Gehalt nur nach Dienstbeginn auf der Wache
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Recruit',
                payment = 300
            },
            [1] = {
                name = 'Officer',
                payment = 375
            },
            [2] = {
                name = 'Sergeant',
                payment = 450
            },
            [3] = {
                name = 'Lieutenant',
                payment = 525
            },
            [4] = {
                name = 'Chief',
                isboss = true,
                bankAuth = true,
                payment = 600
            },
        },
    },
    ['ambulance'] = {
        label = 'EMS',
        type = 'ems',
        defaultDuty = false, -- [ds_wirtschaft] Gehalt nur nach Dienstbeginn auf der Wache
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Recruit',
                payment = 300
            },
            [1] = {
                name = 'Paramedic',
                payment = 375
            },
            [2] = {
                name = 'Doctor',
                payment = 450
            },
            [3] = {
                name = 'Surgeon',
                payment = 525
            },
            [4] = {
                name = 'Chief',
                isboss = true,
                bankAuth = true,
                payment = 600
            },
        },
    },
    ['realestate'] = {
        label = 'Real Estate',
        type = 'realestate',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Recruit',
                payment = 150
            },
            [1] = {
                name = 'House Sales',
                payment = 175
            },
            [2] = {
                name = 'Business Sales',
                payment = 200
            },
            [3] = {
                name = 'Broker',
                payment = 225
            },
            [4] = {
                name = 'Manager',
                isboss = true,
                bankAuth = true,
                payment = 250
            },
        },
    },
    ['taxi'] = {
        label = 'Taxi',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Recruit',
                payment = 150
            },
            [1] = {
                name = 'Driver',
                payment = 175
            },
            [2] = {
                name = 'Event Driver',
                payment = 200
            },
            [3] = {
                name = 'Sales',
                payment = 225
            },
            [4] = {
                name = 'Manager',
                isboss = true,
                bankAuth = true,
                payment = 250
            },
        },
    },
    ['bus'] = {
        label = 'Busfahrer',
        defaultDuty = false, -- [ds_arbeitsamt] Dienst = Schicht am Depot
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Fahrer',
                payment = 100
            },
        },
    },
    ['cardealer'] = {
        label = 'Vehicle Dealer',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Recruit',
                payment = 150
            },
            [1] = {
                name = 'Showroom Sales',
                payment = 175
            },
            [2] = {
                name = 'Business Sales',
                payment = 200
            },
            [3] = {
                name = 'Finance',
                payment = 225
            },
            [4] = {
                name = 'Manager',
                isboss = true,
                bankAuth = true,
                payment = 250
            },
        },
    },
    ['mechanic'] = {
        label = 'Mechaniker',
        type = 'mechanic',
        defaultDuty = false, -- [ds_mechaniker] Dienst über die Stempeluhr in der Werkstatt
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Azubi',
                payment = 150
            },
            [1] = {
                name = 'Geselle',
                payment = 175
            },
            [2] = {
                name = 'Mechaniker',
                payment = 200
            },
            [3] = {
                name = 'Meister',
                payment = 225
            },
            [4] = {
                name = 'Werkstattleiter',
                isboss = true,
                bankAuth = true,
                payment = 250
            },
        },
    },
    ['judge'] = {
        label = 'Honorary',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Judge',
                payment = 400
            },
        },
    },
    ['lawyer'] = {
        label = 'Law Firm',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Associate',
                payment = 200
            },
        },
    },
    ['reporter'] = {
        label = 'Reporter',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Journalist',
                payment = 100
            },
        },
    },
    ['trucker'] = {
        label = 'LKW-Fahrer',
        defaultDuty = false, -- [ds_arbeitsamt] Dienst = Schicht am Depot
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Fahrer',
                payment = 100
            },
        },
    },
    ['tow'] = {
        label = 'Towing',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Driver',
                payment = 100
            },
        },
    },
    ['garbage'] = {
        label = 'Müllabfuhr',
        defaultDuty = false, -- [ds_arbeitsamt] Dienst = Schicht am Depot
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Müllwerker',
                payment = 100
            },
        },
    },
    ['paketdienst'] = {
        label = 'Paketdienst',
        defaultDuty = false, -- [ds_arbeitsamt] Dienst = Schicht am Depot
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Zusteller',
                payment = 100
            },
        },
    },
    ['vineyard'] = {
        label = 'Vineyard',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Picker',
                payment = 100
            },
        },
    },
    ['hotdog'] = {
        label = 'Hotdog',
        defaultDuty = true,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Sales',
                payment = 100
            },
        },
    },
}
