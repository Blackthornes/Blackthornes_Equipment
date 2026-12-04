-- The frame worker: big jobs done a small share of each frame.
--
-- A job that judges hundreds of items in one go freezes the game for a
-- moment. Handed to the worker, it runs for a few milliseconds a frame and
-- rests until the next. Every job shares the one frame's share, so two at
-- once (the upgrade quest's scan and the finder window's own) never make a
-- frame twice as long. A job marked `calm` rests while the character
-- fights and goes on when the fight ends.
--
-- The finder's scans ran this way before (Logic/Finder.lua); the worker is
-- that code moved here, so the gear list and later screens can use it too.

local _, ns = ...

local Worker = {}
ns.Worker = Worker

-- How long one frame's share may run, in milliseconds, and how many steps a
-- share takes on a client without a timer to measure with.
Worker.SLICE_MS = 4
Worker.SLICE_ITEMS = 40
-- At a high frame rate 4 ms is a big part of a frame (over half of one at
-- 144 a second), and players felt scans as a stutter. So a share is never
-- more than this part of a frame, and never under SLICE_MIN, so scans still
-- finish. At 60 frames a second and below it stays SLICE_MS.
Worker.SLICE_PART = 0.25
Worker.SLICE_MIN = 1.5
-- A job nobody is waiting on (a scan a level-up, a hover or the login
-- started, with no Equipment page open for it) takes a much smaller share:
-- players felt a full share as a stutter that lasted the whole scan. It
-- finishes a little later and nothing on screen waits for it. A job that
-- is not gentle, or one hurried (Worker.Hurry) because a page now waits on
-- it, brings every job back to the full share.
-- A share that took longer than this is counted apart by the speed check.
Worker.LONG_MS = 8
Worker.GENTLE_MS = 1.5
Worker.GENTLE_PART = 0.08
Worker.GENTLE_MIN = 0.5

-- The jobs under way, the one whose turn it is first.
local jobs = {}
-- Jobs that finished, waiting to be handed over at the start of the next
-- frame: what takes a job's answer (a window drawing its rows, the upgrade
-- quest picking) is work of its own, and no share is stacked on top of it.
local finished = {}
local pumping, queued = false, false
local sliceStarted, sliceCount

local function NoClock() return nil end

local function Clock()
    return ns.Perf and ns.Perf.Clock or NoClock
end

--- Is the character in a fight?
function Worker.InCombat()
    local fn = _G.InCombatLockdown
    if type(fn) ~= "function" then return false end
    local ok, fighting = pcall(fn)
    return ok and fighting == true
end

-- This frame's share in milliseconds, worked out once a frame.
local sliceMs

--- How long a frame's share may run right now, in milliseconds: a quarter
--- of a frame at the frame rate the game reports, between SLICE_MIN and
--- SLICE_MS. SLICE_MS when the game won't say.
function Worker.Share()
    local gentle = Worker.AllGentle()
    local most = gentle and math.min(Worker.GENTLE_MS, Worker.SLICE_MS) or Worker.SLICE_MS
    local part = gentle and Worker.GENTLE_PART or Worker.SLICE_PART
    local least = gentle and Worker.GENTLE_MIN or Worker.SLICE_MIN
    local fn = _G.GetFramerate
    if type(fn) ~= "function" then return most end
    local ok, rate = pcall(fn)
    rate = ok and tonumber(rate)
    if not rate or rate <= 0 then return most end
    local share = 1000 / rate * part
    if share >= most then return most end
    return math.max(math.min(least, most), share)
end

--- Is every job under way one nobody waits on? False with no jobs.
function Worker.AllGentle()
    if #jobs == 0 then return false end
    for _, job in ipairs(jobs) do
        if not job.gentle then return false end
    end
    return true
end

--- A page now waits on this job (what Worker:Run gave back): it takes
--- the full share from the next frame on.
function Worker.Hurry(job)
    if type(job) == "table" then job.gentle = nil end
end

local function SliceSpent(clock)
    local now = clock()
    if now and sliceStarted then return now - sliceStarted >= (sliceMs or Worker.SLICE_MS) end
    return (sliceCount or 0) >= Worker.SLICE_ITEMS
end

--- Is there anything to do this frame? Calm jobs wait out a fight.
local function Due()
    if #finished > 0 then return true end
    if #jobs == 0 then return false end
    if not Worker.InCombat() then return true end
    for _, job in ipairs(jobs) do
        if not job.calm then return true end
    end
    return false
end

local Pump

local function PumpSoon()
    if queued or pumping or not Due() then return end
    queued = true
    _G.C_Timer.After(0, Pump)
end

--- One frame's share of the jobs under way.
Pump = function()
    queued = false
    if pumping then return end
    pumping = true
    -- The bags and worn gear are read once for this frame's share
    -- (Items.Scoped): a scan asked for the worn gear thousands of times.
    local items = ns.Items
    if items and items.Open then items.Open() end
    local clock = Clock()
    local started = clock()
    sliceStarted, sliceCount = started, 0
    sliceMs = Worker.Share()
    local handed = #finished > 0
    while finished[1] do
        local job = table.remove(finished, 1)
        local ok, err = pcall(job.finish, job.found, job.why)
        if not ok then ns.Debug("worker:", tostring(err)) end
    end
    local fighting = Worker.InCombat()
    -- Each job gets at most one turn a frame.
    local turns = #jobs
    while turns > 0 and jobs[1] and not handed do
        turns = turns - 1
        local job = table.remove(jobs, 1)
        if fighting and job.calm then
            -- Waits for the fight to end, at the back of the line.
            jobs[#jobs + 1] = job
        else
            local ok, found, why = coroutine.resume(job.worker)
            -- A slice that stopped on an error mid-way may have left the
            -- Off Spec entered (Logic/OffSpec.lua).
            if ns.OffSpec then ns.OffSpec:Settle() end
            if not ok then
                ns.Debug("worker:", tostring(found))
                job.found, job.why = nil, "error"
                finished[#finished + 1] = job
            elseif coroutine.status(job.worker) == "dead" then
                job.found, job.why = found, why
                finished[#finished + 1] = job
            else
                -- It stopped because the frame's share is used: to the back
                -- of the line, and the rest wait for the next frame.
                jobs[#jobs + 1] = job
                break
            end
            if SliceSpent(clock) then break end
        end
    end
    if items and items.Close then items.Close() end
    local ended = clock()
    if ns.Perf and started and ended then
        ns.Perf:Add("Finder:background slice", ended - started)
        -- A share that ran well past its time: one step that could not be
        -- cut short (the speed check counts them).
        if ended - started > Worker.LONG_MS then ns.Perf:Add("Finder:long slice", ended - started) end
    end
    pumping = false
    PumpSoon()
end

--- Run `build(pause)` a share per frame and hand what it returns to
--- `finish(found, why)`. `build` calls `pause()` between its steps; that
--- rests until the next frame once this frame's share is used. With `calm`
--- the job also rests while the character fights. With `gentle` nobody on
--- screen waits for it, and it takes the small share (Worker.GENTLE_MS).
--- Without timers or coroutines it runs at once.
--- @return the job, for Worker.Hurry; nil when it ran at once
function Worker:Run(build, finish, calm, gentle)
    local after = _G.C_Timer and _G.C_Timer.After
    local canYield = type(after) == "function" and type(coroutine) == "table"
    if not canYield then
        finish(build(nil))
        return
    end

    local clock = Clock()
    local function Pause()
        sliceCount = (sliceCount or 0) + 1
        if SliceSpent(clock) then coroutine.yield() end
    end
    local job = {
        worker = coroutine.create(function() return build(Pause) end), finish = finish,
        calm = calm and true or nil, gentle = gentle and true or nil,
    }
    jobs[#jobs + 1] = job
    -- Its first share waits for the next frame: whatever asked for the job
    -- (a bag or gear event, the upgrade quest's own look) has its own work
    -- to do in this one.
    PumpSoon()
    return job
end

--- How many jobs are under way or waiting to be handed over.
function Worker.Count()
    return #jobs + #finished
end

--- The fight is over: calm jobs go on.
function Worker.FightOver()
    if type(_G.C_Timer) == "table" and type(_G.C_Timer.After) == "function" then PumpSoon() end
end

ns.RegisterEvent(Worker, "PLAYER_REGEN_ENABLED", Worker.FightOver)
