-- The frame worker's share follows the frame rate.
--
-- Players at high frame rates felt scans as a stutter: a share was 4 ms
-- whatever the frame rate, over half a frame at 144 a second.
--
-- What must hold:
--   1. At 60 frames a second and below a share is 4 ms, as before.
--   2. At a higher frame rate it is a quarter of a frame, never under
--      1.5 ms, so a job takes more frames but still finishes.
--   3. When the game won't say its frame rate the share is 4 ms.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("workershare")

local ns = env.Load()
local Worker = ns.Worker

local now = 0
_G.debugprofilestop = function() return now end
local frames = {}
_G.C_Timer.After = function(_, fn) frames[#frames + 1] = fn end
_G.InCombatLockdown = function() return false end
local rate = 60
_G.GetFramerate = function() return rate end

--- Run a job of `steps` steps of half a millisecond each. Returns how many
--- frames it took and the longest any frame worked.
local function Job(steps)
    local done = false
    Worker:Run(function(pause)
        for _ = 1, steps do
            now = now + 0.5
            pause()
        end
        return true
    end, function() done = true end)
    local used, longest = 0, 0
    while #frames > 0 and used < 2000 do
        local before = now
        table.remove(frames, 1)()
        used = used + 1
        if now - before > longest then longest = now - before end
    end
    return used, longest, done
end

-- 1.
rate = 60
suite.check("at 60 a second a share is 4 ms", Worker.Share() == 4, Worker.Share())
local frames60, longest60, done60 = Job(400)
suite.check("a frame works 4 ms at most", longest60 == 4 and done60, longest60)
rate = 30
suite.check("at 30 a second it is still 4 ms", Worker.Share() == 4, Worker.Share())

-- 2.
rate = 144
local share = Worker.Share()
suite.check("at 144 a second a share is a quarter of a frame", share > 1.7 and share < 1.8, share)
local frames144, longest144, done144 = Job(400)
suite.check("a frame works 2 ms at most", longest144 <= 2 and done144, longest144)
suite.check("the job takes more frames and finishes", frames144 > frames60, frames144 .. " against " .. frames60)
rate = 500
suite.check("never under 1.5 ms", Worker.Share() == 1.5, Worker.Share())
local frames500, longest500, done500 = Job(400)
suite.check("and the job still finishes", done500 and longest500 == 1.5, longest500)

-- 3.
_G.GetFramerate = function() error("no") end
suite.check("a frame rate that can't be read gives 4 ms", Worker.Share() == 4)
_G.GetFramerate = function() return 0 end
suite.check("so does zero", Worker.Share() == 4)
_G.GetFramerate = nil
suite.check("and no call at all", Worker.Share() == 4)

suite.done()
