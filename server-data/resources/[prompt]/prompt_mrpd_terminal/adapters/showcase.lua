-- ============================================================================
-- Showcase adapter — scripted mock data for video / dev presentations
-- ============================================================================
-- Active when Config.showcase == true. Wins over qb_policejob so the terminal
-- shows a predictable populated view regardless of whatever the test server
-- has in its DB. Read methods return rich realistic data; writes return ok=true
-- without touching anything.
-- ============================================================================

if not IsDuplicityVersion() then return end

local function detect()
    return Config and Config.showcase == true
end

-- ----------------------------------------------------------------------------
-- Roster (18 officers · 7 on-duty)
-- onDuty=true entries are picked up by getOnDutyOfficers + dashboard at-station
-- split. The "you" callsign 1L-12 is the officer the player logs in as.
-- ----------------------------------------------------------------------------

local ROSTER = {
    -- Chief (4)
    { cid='WLK29384', firstName='Daniel',   lastName='Walker',   callsign='1A-01',  grade=4, gradeLabel='Chief',      onDuty=true,  atStation=true,  online=true,  lastSeen='Now · in-game' },

    -- Lieutenants (3)
    { cid='BNT11045', firstName='Sarah',    lastName='Bennett',  callsign='1L-12',  grade=3, gradeLabel='Lieutenant', onDuty=true,  atStation=false, online=true,  lastSeen='Now · in-game' },
    { cid='MRR58213', firstName='Hank',     lastName='Morrison', callsign='1L-08',  grade=3, gradeLabel='Lieutenant', onDuty=false, atStation=false, online=false, lastSeen='3h ago' },

    -- Sergeants (2)
    { cid='CHN77410', firstName='Marcus',   lastName='Chen',     callsign='2S-04',  grade=2, gradeLabel='Sergeant',   onDuty=true,  atStation=true,  online=true,  lastSeen='Now · in-game' },
    { cid='RDR62091', firstName='Lisa',     lastName='Rodriguez',callsign='2S-07',  grade=2, gradeLabel='Sergeant',   onDuty=true,  atStation=false, online=true,  lastSeen='Now · in-game' },
    { cid='KHN30887', firstName='Aisha',    lastName='Khan',     callsign='2S-11',  grade=2, gradeLabel='Sergeant',   onDuty=false, atStation=false, online=false, lastSeen='1d ago' },
    { cid='OSL84512', firstName='Jonas',    lastName='Becker',   callsign='2S-15',  grade=2, gradeLabel='Sergeant',   onDuty=false, atStation=false, online=false, lastSeen='2d ago' },

    -- Officers (1)
    { cid='BRK13209', firstName='Tyler',    lastName='Brooks',   callsign='3O-21',  grade=1, gradeLabel='Officer',    onDuty=true,  atStation=true,  online=true,  lastSeen='Now · in-game' },
    { cid='LPZ40192', firstName='Maria',    lastName='Lopez',    callsign='3O-23',  grade=1, gradeLabel='Officer',    onDuty=true,  atStation=false, online=true,  lastSeen='Now · in-game' },
    { cid='WLM91775', firstName='Devon',    lastName='Williams', callsign='3O-26',  grade=1, gradeLabel='Officer',    onDuty=true,  atStation=false, online=true,  lastSeen='Now · in-game' },
    { cid='ONL55320', firstName="Ryan",     lastName="O'Neill",  callsign='3O-28',  grade=1, gradeLabel='Officer',    onDuty=false, atStation=false, online=false, lastSeen='5h ago' },
    { cid='PTL17849', firstName='Priya',    lastName='Patel',    callsign='3O-30',  grade=1, gradeLabel='Officer',    onDuty=false, atStation=false, online=false, lastSeen='12h ago' },
    { cid='PRK44091', firstName='James',    lastName='Park',     callsign='3O-32',  grade=1, gradeLabel='Officer',    onDuty=false, atStation=false, online=false, lastSeen='2d ago' },
    { cid='HSS22118', firstName='Khalid',   lastName='Hassan',   callsign='3O-34',  grade=1, gradeLabel='Officer',    onDuty=false, atStation=false, online=false, lastSeen='4d ago' },

    -- Cadets (0)
    { cid='CTR60049', firstName='Vivian',   lastName='Carter',   callsign='4C-41',  grade=0, gradeLabel='Cadet',      onDuty=true,  atStation=false, online=true,  lastSeen='Now · in-game' },
    { cid='RMN09823', firstName='Lucas',    lastName='Romano',   callsign='4C-43',  grade=0, gradeLabel='Cadet',      onDuty=false, atStation=false, online=false, lastSeen='1d ago' },
    { cid='SLV31876', firstName='Eve',      lastName='Sullivan', callsign='4C-44',  grade=0, gradeLabel='Cadet',      onDuty=false, atStation=false, online=false, lastSeen='1d ago' },
    { cid='VSS75132', firstName='Erika',    lastName='Voss',     callsign='4C-46',  grade=0, gradeLabel='Cadet',      onDuty=false, atStation=false, online=false, lastSeen='3d ago' },
}

-- ----------------------------------------------------------------------------
-- Citizens (12 profiles, varied)
-- ----------------------------------------------------------------------------

local CITIZENS = {
    {
        cid='CLW48201', firstName='Frank',  lastName='Calloway',
        dob='1986-03-14', age=39, gender='Male',   nationality='American', phone='555-0142',
        online=true,  jobName='trucker',   jobLabel='Trucker',         jobGrade=2, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=true,  recordDate='2024-11-08',
        licenses={ driver=true,  weapon=false, business=false },
        lastArea='Innocence Blvd',
        vehicles={
            { plate='FRK7240', vehicle='sandking2', hash=886934177,  garage='pillboxgarage', state=1, body=820, engine=910, fuel=68, depotprice=0 },
            { plate='84LSP701', vehicle='futo',     hash=2016857647, garage='legionsquare',  state=2, body=420, engine=580, fuel=22, depotprice=1800 },
        },
    },
    {
        cid='REY77103', firstName='Naomi',  lastName='Reyes',
        dob='1992-07-22', age=33, gender='Female', nationality='Mexican',  phone='555-0188',
        online=true,  jobName='unemployed',jobLabel='Civilian',        jobGrade=0, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=false, recordDate=nil,
        licenses={ driver=true,  weapon=true,  business=false },
        lastArea='Vespucci Beach',
        vehicles={
            { plate='NMR0091',  vehicle='sultanrs', hash=-1733683048, garage='legionsquare', state=1, body=1000, engine=1000, fuel=84, depotprice=0 },
        },
    },
    {
        cid='TRN84902', firstName='Wesley', lastName='Tran',
        dob='1979-12-04', age=46, gender='Male',   nationality='Vietnamese', phone='555-0271',
        online=false, jobName='mechanic',  jobLabel='Mechanic',        jobGrade=3, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=false, recordDate=nil,
        licenses={ driver=true,  weapon=false, business=true },
        lastArea='Mirror Park',
        vehicles={
            { plate='TRN1290',  vehicle='sentinel', hash=915334120, garage='mechanicshop', state=1, body=940, engine=970, fuel=90, depotprice=0 },
        },
    },
    {
        cid='DYL30221', firstName='Bruno',  lastName='Doyle',
        dob='1994-09-30', age=30, gender='Male',   nationality='Irish',     phone='555-0319',
        online=false, jobName='unemployed',jobLabel='Civilian',        jobGrade=0, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=43, tracker=true,  hasFingerprint=true,
        hasRecord=true,  recordDate='2025-04-19',
        licenses={ driver=false, weapon=false, business=false },
        lastArea='Bolingbroke Penitentiary',
        vehicles={
            { plate='MRPD0042', vehicle='blista',   hash=-1284532479, garage='impoundlot', state=2, body=120, engine=240, fuel=0,  depotprice=2400 },
        },
    },
    {
        cid='VSQ12734', firstName='Kira',   lastName='Vasquez',
        dob='1990-01-17', age=35, gender='Female', nationality='Colombian', phone='555-0467',
        online=true,  jobName='realestate',jobLabel='Realtor',         jobGrade=1, jobIsLEO=false, jobOnDuty=true,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=false, recordDate=nil,
        licenses={ driver=true,  weapon=false, business=true },
        lastArea='Rockford Hills',
        vehicles={
            { plate='KVZ7811',  vehicle='comet2',   hash=-810318068, garage='legionsquare', state=1, body=990, engine=1000, fuel=72, depotprice=0 },
        },
    },
    {
        cid='MRS90021', firstName='Theo',   lastName='Marsh',
        dob='1971-05-08', age=54, gender='Male',   nationality='American',  phone='555-0512',
        online=false, jobName='taxi',      jobLabel='Cabbie',          jobGrade=2, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=false, recordDate=nil,
        licenses={ driver=true,  weapon=false, business=false },
        lastArea='Davis Avenue',
        vehicles={
            { plate='TXI9402',  vehicle='taxi',     hash=-956048545, garage='legionsquare', state=1, body=860, engine=900, fuel=44, depotprice=0 },
        },
    },
    {
        cid='HYS54881', firstName='Olivia', lastName='Hayes',
        dob='1998-11-21', age=27, gender='Female', nationality='American',  phone='555-0680',
        online=true,  jobName='unemployed',jobLabel='Civilian',        jobGrade=0, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=false, recordDate=nil,
        licenses={ driver=true,  weapon=false, business=false },
        lastArea='Del Perro Pier',
        vehicles={
            { plate='OLV2237',  vehicle='kuruma',   hash=-1145658881, garage='legionsquare', state=1, body=970, engine=980, fuel=58, depotprice=0 },
        },
    },
    {
        cid='IVN70399', firstName='Dmitri', lastName='Ivanov',
        dob='1983-02-09', age=42, gender='Male',   nationality='Russian',   phone='555-0739',
        online=false, jobName='unemployed',jobLabel='Civilian',        jobGrade=0, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=true,  recordDate='2025-02-02',
        licenses={ driver=true,  weapon=true,  business=false },
        lastArea='Grove Street',
        vehicles={
            { plate='DMT8819',  vehicle='dominator',hash=80636076,   garage='impoundlot',  state=2, body=380, engine=510, fuel=12, depotprice=1500 },
            { plate='IVN0044',  vehicle='dukes',    hash=723973206,  garage='legionsquare', state=1, body=910, engine=940, fuel=66, depotprice=0 },
        },
    },
    {
        cid='KNG28117', firstName='Sasha',  lastName='King',
        dob='1995-08-25', age=30, gender='Female', nationality='American',  phone='555-0814',
        online=true,  jobName='lawyer',    jobLabel='Lawyer',          jobGrade=3, jobIsLEO=false, jobOnDuty=true,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=false, recordDate=nil,
        licenses={ driver=true,  weapon=true,  business=true  },
        lastArea='Pillbox Hill',
        vehicles={
            { plate='SKG0102',  vehicle='oracle',   hash=1348744438, garage='legionsquare', state=1, body=1000, engine=1000, fuel=98, depotprice=0 },
        },
    },
    {
        cid='HLW46992', firstName='Brett',  lastName='Holloway',
        dob='1988-06-12', age=37, gender='Male',   nationality='American',  phone='555-0923',
        online=false, jobName='unemployed',jobLabel='Civilian',        jobGrade=0, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=true,  recordDate='2024-08-30',
        licenses={ driver=false, weapon=false, business=false },
        lastArea='Sandy Shores',
        vehicles={
            { plate='BRT5520',  vehicle='rebel',    hash=479086768,  garage='impoundlot',  state=2, body=620, engine=480, fuel=8,  depotprice=900 },
        },
    },
    {
        cid='YMN02871', firstName='Hiro',   lastName='Yamamoto',
        dob='1991-10-04', age=34, gender='Male',   nationality='Japanese',  phone='555-1024',
        online=false, jobName='unemployed',jobLabel='Civilian',        jobGrade=0, jobIsLEO=false, jobOnDuty=false,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=false, recordDate=nil,
        licenses={ driver=true,  weapon=false, business=false },
        lastArea='Little Seoul',
        vehicles={
            { plate='HRO7741',  vehicle='elegy2',   hash=196747873,  garage='legionsquare', state=1, body=980, engine=990, fuel=71, depotprice=0 },
        },
    },
    {
        cid='BLN64210', firstName='Camila', lastName='Belmonte',
        dob='1996-04-30', age=29, gender='Female', nationality='Brazilian', phone='555-1156',
        online=true,  jobName='ambulance', jobLabel='EMS',             jobGrade=2, jobIsLEO=false, jobOnDuty=true,
        ishandcuffed=false, isdead=false, jailMinutes=0,  tracker=false, hasFingerprint=true,
        hasRecord=false, recordDate=nil,
        licenses={ driver=true,  weapon=false, business=false },
        lastArea='Pillbox Medical',
        vehicles={
            { plate='CMB9382',  vehicle='ambulance',hash=1171614426, garage='emsdepot',     state=1, body=1000, engine=1000, fuel=88, depotprice=0 },
        },
    },
}

-- ----------------------------------------------------------------------------
-- Flagged plates (4) & impounded vehicles (5) & cameras (8) & radars (4)
-- ----------------------------------------------------------------------------

local FLAGGED = {
    { plate='FRK7240', model='sandking2', ownerName='Frank Calloway', reason='Hit-and-run · pending warrant',           at=os.time()-1820 },
    { plate='DMT8819', model='dominator', ownerName='Dmitri Ivanov',  reason='Reckless driving · armed suspect inside', at=os.time()-7200 },
    { plate='84LSP701',model='futo',      ownerName='Frank Calloway', reason='Stolen vehicle report',                   at=os.time()-86400 },
    { plate='BRT5520', model='rebel',     ownerName='Brett Holloway', reason='Drug trafficking · BOLO',                 at=os.time()-172800 },
}

local IMPOUND = {
    { plate='MRPD0042', model='blista',    modelName='blista',    ownerName='Bruno Doyle',     body=12, engine=24, fuel=0,  depotPrice=2400, garage='impoundlot' },
    { plate='DMT8819',  model='dominator', modelName='dominator', ownerName='Dmitri Ivanov',   body=38, engine=51, fuel=12, depotPrice=1500, garage='impoundlot' },
    { plate='84LSP701', model='futo',      modelName='futo',      ownerName='Frank Calloway',  body=42, engine=58, fuel=22, depotPrice=1800, garage='impoundlot' },
    { plate='BRT5520',  model='rebel',     modelName='rebel',     ownerName='Brett Holloway',  body=62, engine=48, fuel=8,  depotPrice=900,  garage='impoundlot' },
    { plate='RST0099',  model='ruiner',    modelName='ruiner',    ownerName='Unknown',         body=18, engine=33, fuel=0,  depotPrice=600,  garage='impoundlot' },
}

local CAMERAS = {
    { id=1, label='MRPD · Lobby',        online=true  },
    { id=2, label='MRPD · Garage',       online=true  },
    { id=3, label='MRPD · Holding Cell', online=true  },
    { id=4, label='MRPD · Briefing Rm',  online=true  },
    { id=5, label='Vespucci · Pier',     online=true  },
    { id=6, label='Davis · 7-Eleven',    online=false },
    { id=7, label='Sandy · Bank',        online=true  },
    { id=8, label='Paleto · Diner',      online=true  },
}

local RADARS = {
    { id=1, location='Innocence Blvd · NB',   on=true, fines=12 },
    { id=2, location='Great Ocean Hwy · SB',  on=true, fines=7  },
    { id=3, location='Senora Fwy · N',        on=true, fines=4  },
    { id=4, location='Eclipse Blvd · E',      on=false,fines=0  },
}

local JAILED = {
    { cid='DYL30221', firstName='Bruno',  lastName='Doyle',     minutesLeft=43 },
    { cid='ANN77001', firstName='Anton',  lastName='Vance',     minutesLeft=11 },
}

-- ----------------------------------------------------------------------------
-- Capabilities — pretend everything is supported so all UI surfaces light up
-- ----------------------------------------------------------------------------

local capabilities = {
    criminalRecords = true,
    mugshots        = false,
    fingerprints    = true,
    cameras         = true,
    -- anklet/impound/anpr/jail now gate the ENFORCEMENT NAV PAGES (explicit
    -- true = page shown); showcase has no mock data for them yet.
    anklet          = false,
    flagPlates      = true,
    impound         = false,
    fines           = true,
    licenses        = true,
    dispatch        = true,
    anpr            = false,
    jail            = false,
}

local Adapter = {
    id           = 'showcase',
    label        = 'Showcase (scripted mock data)',
    priority     = 1,             -- beats qb (10), null (999)
    detect       = detect,
    capabilities = capabilities,
}

-- ----------------------------------------------------------------------------
-- Helper: clone a roster entry into the "officer info" shape used by login
-- ----------------------------------------------------------------------------

local function cloneAsOfficerInfo(r)
    return {
        cid        = r.cid,
        firstName  = r.firstName,
        lastName   = r.lastName,
        callsign   = r.callsign,
        grade      = r.grade,
        gradeLabel = r.gradeLabel,
        jobName    = 'police',
        onDuty     = r.onDuty,
    }
end

-- ----------------------------------------------------------------------------
-- Read methods
-- ----------------------------------------------------------------------------

-- Whoever opens the terminal becomes "Lt. Bennett" for the demo
function Adapter.getOfficerInfo(_) return cloneAsOfficerInfo(ROSTER[2]) end

function Adapter.getOnDutyOfficers()
    local list = {}
    for _, r in ipairs(ROSTER) do
        if r.onDuty then
            table.insert(list, {
                source     = 0,
                cid        = r.cid,
                firstName  = r.firstName,
                lastName   = r.lastName,
                callsign   = r.callsign,
                grade      = r.grade,
                gradeLabel = r.gradeLabel,
                atStation  = r.atStation,
                onDuty     = true,
            })
        end
    end
    return list
end

function Adapter.getRoster()
    local list = {}
    for _, r in ipairs(ROSTER) do
        table.insert(list, {
            source     = r.onDuty and 0 or nil,
            cid        = r.cid,
            firstName  = r.firstName,
            lastName   = r.lastName,
            callsign   = r.callsign,
            grade      = r.grade,
            gradeLabel = r.gradeLabel,
            onDuty     = r.onDuty,
            online     = r.online,
            lastSeen   = r.lastSeen,
        })
    end
    return list
end

function Adapter.searchCitizens(query)
    if not query or #query < 2 then return {} end
    local q = query:lower()
    local out = {}
    for _, c in ipairs(CITIZENS) do
        local hay = ((c.firstName or '') .. ' ' .. (c.lastName or '') .. ' '
                  .. (c.cid or '') .. ' ' .. (c.phone or '')):lower()
        if hay:find(q, 1, true) then
            table.insert(out, {
                cid       = c.cid,
                firstName = c.firstName,
                lastName  = c.lastName,
                phone     = c.phone,
                online    = c.online,
            })
        end
    end
    return out
end

function Adapter.getCitizenByCid(cid)
    if not cid or cid == '' then return nil end
    cid = tostring(cid):upper()
    for _, c in ipairs(CITIZENS) do
        if c.cid == cid then return c end
    end
    -- For the jailed-but-not-in-CITIZENS edge (Anton Vance), synthesize a stub
    if cid == 'ANN77001' then
        return {
            cid='ANN77001', firstName='Anton', lastName='Vance',
            dob='1989-06-15', age=36, gender='Male', nationality='American', phone='555-1410',
            online=false, jobName='unemployed', jobLabel='Civilian', jobGrade=0,
            jobIsLEO=false, jobOnDuty=false,
            ishandcuffed=true, isdead=false, jailMinutes=11, tracker=false,
            hasFingerprint=true, hasRecord=true, recordDate='2025-05-21',
            licenses={ driver=false, weapon=false, business=false },
            lastArea='Bolingbroke Penitentiary',
            vehicles={},
        }
    end
    return nil
end

function Adapter.lookupPlate(plate)
    if not plate or plate == '' then return nil end
    plate = plate:upper()
    -- Scan all citizen-owned vehicles + impound list
    for _, c in ipairs(CITIZENS) do
        for _, v in ipairs(c.vehicles or {}) do
            if v.plate == plate then
                local flagInfo
                for _, f in ipairs(FLAGGED) do
                    if f.plate == plate then flagInfo = f; break end
                end
                return {
                    plate      = v.plate,
                    model      = v.vehicle,
                    modelName  = v.vehicle,
                    hash       = v.hash,
                    ownerCid   = c.cid,
                    ownerName  = c.firstName .. ' ' .. c.lastName,
                    state      = v.state,
                    garage     = v.garage,
                    body       = math.floor((v.body or 0) / 10),
                    engine     = math.floor((v.engine or 0) / 10),
                    fuel       = v.fuel or 0,
                    depotPrice = v.depotprice,
                    isFlagged  = flagInfo ~= nil,
                    flagReason = flagInfo and flagInfo.reason or nil,
                }
            end
        end
    end
    return nil
end

function Adapter.getFlaggedPlates()     return FLAGGED end
function Adapter.getImpoundedVehicles() return IMPOUND end
function Adapter.getJailed()            return JAILED end
function Adapter.getVehicleStats()      return { registered = 187, policeFleet = 14 } end

-- ----------------------------------------------------------------------------
-- Fleet kiosk mock — sorted by grade asc, then label asc (matches qb adapter)
-- ----------------------------------------------------------------------------

local FLEET = {
    -- Grade 0 (any cop)
    { model = 'police',    label = 'LSPD Cruiser',         gradeReq = 0 },
    { model = 'police2',   label = 'LSPD Buffalo',         gradeReq = 0 },
    { model = 'policeb',   label = 'Police Bike',          gradeReq = 0 },
    { model = 'pranger',   label = 'Park Ranger',          gradeReq = 0 },
    { model = 'sheriff',   label = 'Sheriff Cruiser',      gradeReq = 0 },
    { model = 'sheriff2',  label = 'Sheriff SUV',          gradeReq = 0 },
    -- Grade 1 (Officer+)
    { model = 'police3',   label = 'LSPD Interceptor',     gradeReq = 1 },
    { model = 'police4',   label = 'Unmarked Cruiser',     gradeReq = 1 },
    -- Grade 2 (Sergeant+)
    { model = 'policet',   label = 'Police Transporter',   gradeReq = 2 },
    { model = 'riot',      label = 'Riot Van',             gradeReq = 2 },
    -- Grade 3 (Lieutenant+)
    { model = 'fbi2',      label = 'FBI SUV',              gradeReq = 3 },
    { model = 'polmav',    label = 'Police Maverick',      gradeReq = 3 },
}

-- ROSTER[2] is Lt Bennett (grade 3), the showcase login persona, so the fleet
-- list naturally includes every tier up to grade 3 (no rank-locked rows).
-- Spawn slots come from Config.showcase_fleet_spawns (the qb-policejob coords).
function Adapter.getFleetData(_)
    return {
        ok           = true,
        fleet        = FLEET,
        spawns       = Config.showcase_fleet_spawns or {},
        officerGrade = 3,
    }
end

-- Cameras + radars — server/views.lua reads these via Config.cameras / .radars
-- so we expose them by populating Config at load time. Done in the bootstrap
-- block at the bottom.

-- ----------------------------------------------------------------------------
-- Write methods — all succeed silently. Audit logs in views.lua will show the
-- recorded action; nothing actually changes.
-- ----------------------------------------------------------------------------

function Adapter.issueFine(_, _, _, _)         return true, 'bank'    end
function Adapter.flagPlate(_, _, _)            return true            end
function Adapter.unflagPlate(_, _)             return true            end
function Adapter.grantLicense(_, _, _)         return true            end
function Adapter.revokeLicense(_, _, _)        return true            end
function Adapter.broadcastAlert(_, _)          return true            end
function Adapter.requestAnkletLoc(_, _)        return true, 'Sandy Shores · Marina Dr' end
function Adapter.unjailPlayer(_, _)            return true, 'showcase' end

RegisterPoliceAdapter(Adapter)

-- ----------------------------------------------------------------------------
-- Inject cameras + radars into Config so the existing views.lua reader picks
-- them up automatically. Only when showcase wins detect.
-- ----------------------------------------------------------------------------

CreateThread(function()
    Wait(0)
    if detect() then
        if not Config.cameras or #Config.cameras == 0 then Config.cameras = CAMERAS end
        if not Config.radars  or #Config.radars  == 0 then Config.radars  = RADARS  end
    end
end)
