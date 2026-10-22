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
                name = 'Polizeimeisteranwärter/in',
                payment = 300
            },
            [1] = {
                name = 'Polizeimeister/in',
                payment = 375
            },
            [2] = {
                name = 'Polizeiobermeister/in',
                payment = 450
            },
            [3] = {
                name = 'Polizeikommissar/in',
                payment = 525
            },
            [4] = {
                name = 'Polizeidirektor/in',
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
                name = 'Deputy-Anwärter/in',
                payment = 300
            },
            [1] = {
                name = 'Deputy',
                payment = 375
            },
            [2] = {
                name = 'Senior Deputy',
                payment = 450
            },
            [3] = {
                name = 'Sergeant',
                payment = 525
            },
            [4] = {
                name = 'Sheriff',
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
                name = 'Trooper-Anwärter/in',
                payment = 300
            },
            [1] = {
                name = 'Trooper',
                payment = 375
            },
            [2] = {
                name = 'Senior Trooper',
                payment = 450
            },
            [3] = {
                name = 'Sergeant',
                payment = 525
            },
            [4] = {
                name = 'Colonel',
                isboss = true,
                bankAuth = true,
                payment = 600
            },
        },
    },
    ['ambulance'] = {
        label = 'Rettungsdienst',
        type = 'ems',
        defaultDuty = false, -- [ds_wirtschaft] Gehalt nur nach Dienstbeginn auf der Wache
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Rettungssanitäter/in in Ausbildung',
                payment = 300
            },
            [1] = {
                name = 'Rettungssanitäter/in',
                payment = 375
            },
            [2] = {
                name = 'Notfallsanitäter/in',
                payment = 450
            },
            [3] = {
                name = 'Notarzt/Notärztin',
                payment = 525
            },
            [4] = {
                name = 'Ärztliche Leitung',
                isboss = true,
                bankAuth = true,
                payment = 600
            },
        },
    },
    ['krankenhaus'] = {
        label = 'Krankenhaus',
        type = 'ems', -- [ds_koerper] gleiche Grundrechte wie Rettungsdienst (Dienst an der Klinik, Wiederbeleben)
        defaultDuty = false,
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'MFA in Ausbildung',
                payment = 250
            },
            [1] = {
                name = 'Medizinische/r Fachangestellte/r',
                payment = 300
            },
            [2] = {
                name = 'Assistenzarzt/-ärztin',
                payment = 425
            },
            [3] = {
                name = 'Facharzt/-ärztin',
                payment = 525
            },
            [4] = {
                name = 'Chefarzt/-ärztin',
                isboss = true,
                bankAuth = true,
                payment = 625
            },
        },
    },
    ['realestate'] = {
        label = 'Immobilien',
        type = 'realestate',
        defaultDuty = false, -- [ds_karriere] Dienst im Karriere-Tablet an/aus
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Auszubildende/r',
                payment = 150
            },
            [1] = {
                name = 'Makler/in',
                payment = 175
            },
            [2] = {
                name = 'Senior-Makler/in',
                payment = 200
            },
            [3] = {
                name = 'Teamleitung',
                payment = 225
            },
            [4] = {
                name = 'Geschäftsführung',
                isboss = true,
                bankAuth = true,
                payment = 250
            },
        },
    },
    ['taxi'] = {
        label = 'Taxi',
        defaultDuty = false, -- [ds_karriere] Dienst im Karriere-Tablet an/aus
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Fahrer/in auf Probe',
                payment = 150
            },
            [1] = {
                name = 'Taxifahrer/in',
                payment = 175
            },
            [2] = {
                name = 'Erfahrene/r Fahrer/in',
                payment = 200
            },
            [3] = {
                name = 'Disponent/in',
                payment = 225
            },
            [4] = {
                name = 'Geschäftsführung',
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
        label = 'Autohaus',
        defaultDuty = false, -- [ds_karriere] Dienst im Karriere-Tablet an/aus
        offDutyPay = false,
        grades = {
            [0] = {
                name = 'Auszubildende/r',
                payment = 150
            },
            [1] = {
                name = 'Verkäufer/in',
                payment = 175
            },
            [2] = {
                name = 'Senior-Verkäufer/in',
                payment = 200
            },
            [3] = {
                name = 'Verkaufsleitung',
                payment = 225
            },
            [4] = {
                name = 'Geschäftsführung',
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
                name = 'Auszubildende/r',
                payment = 150
            },
            [1] = {
                name = 'Geselle/Gesellin',
                payment = 175
            },
            [2] = {
                name = 'Altgeselle/Altgesellin',
                payment = 200
            },
            [3] = {
                name = 'Meister/in',
                payment = 225
            },
            [4] = {
                name = 'Werkstattleitung',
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
