--!strict
-- How each character moves. Base cycles are Roblox's own published animations; everything that gives a body its
-- character (limps, dragged legs, postures, attacks, hurt and tired players) is posed here, on top of them.
-- Every function edits joints through the two writers it receives, so nothing here knows about rigs or the network.
local Motion = {}
local rad, sin, cos, clamp = math.rad, math.sin, math.cos, math.clamp
local A = CFrame.Angles

export type Pen = { mix: (string, CFrame, number) -> (), add: (string, CFrame) -> () }
type Keys = { { number } }

Motion.Idle = { 616158929, 616160636, 845397899, 1083195517, 1083214717, 1083445855 }
Motion.Walk = { 616168032, 845403856, 1083178339, 1083473930, 616095330, 616168032 }
Motion.Run = {
	Walker = { 616163682, 845386501, 1083462077, 616163682 },
	Runner = { 1083216690, 2510198475, 507767714, 1083462077, 616163682 },
	Brute = { 3236836670 },
	Listener = { 1083216690, 656118852 },
}
-- Where in each cycle the right foot lands (measured).
Motion.Strike = {
	[507767714] = 0.81,
	[616095330] = 0.88,
	[616163682] = 0.94,
	[616168032] = 0.81,
	[656118852] = 0.75,
	[845386501] = 0.38,
	[845403856] = 0.94,
	[1083178339] = 0.38,
	[1083216690] = 0.31,
	[1083462077] = 0.31,
	[1083473930] = 0.69,
	[2510198475] = 0.50,
	[2510202577] = 0.62,
	[3236836670] = 0.81,
} :: { [number]: number }

local GAITS = {
	Walker = { "limpR", "limpL", "dragR", "dragL", "lurch", "hunch", "deadArm", "stiff" },
	Runner = { "flail", "hunch", "limpR", "flail", "sprint" },
	Brute = { "heavy" },
	Listener = { "crawlish" },
}
local REST = { "stand", "stand", "kneel", "slump", "bow" }
local ATTACKS = { "slam", "swipeR", "swipeL", "bite", "overhead" }

export type Style = { idle: number, walk: number, run: number, gait: string, rest: string, tilt: number, side: number }

-- Same seed, same person: the way one walks does not change halfway down the street.
function Motion.style(kind: string, seed: number): Style
	local rng = Random.new(math.floor(seed * 1000))
	local function pick(list: { any }): any
		return list[rng:NextInteger(1, #list)]
	end
	return {
		idle = pick(Motion.Idle), walk = if kind == "Brute" then 616168032 else pick(Motion.Walk), run = pick(Motion.Run[kind] or Motion.Run.Walker),
		gait = pick(GAITS[kind] or GAITS.Walker), rest = if kind == "Walker" then pick(REST) else "stand",
		tilt = rng:NextNumber(-1, 1), side = if rng:NextNumber() < 0.5 then 1 else -1,
	}
end

function Motion.attack(seed: number, id: number, cramped: number): string
	if cramped > 0.5 then
		return if id % 2 == 0 then "slam" else "overhead" -- at a door: fists on wood, never teeth
	end
	return ATTACKS[(math.floor(seed * 10) + id * 3) % #ATTACKS + 1]
end

local function curve(t: number, keys: Keys): number
	if t <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		if t <= keys[i][1] then
			local a, b = keys[i - 1], keys[i]
			local k = (t - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * k * k * (3 - 2 * k)
		end
	end
	return keys[#keys][2]
end
Motion.curve = curve

local OTHER = { Right = "Left", Left = "Right" }

-- phase: 0..1 through the step cycle. move: 0 standing, 1 moving. fast: 0 walk, 1 run.
function Motion.gait(pen: Pen, style: Style, phase: number, move: number, fast: number, scale: number)
	if move < 0.02 then
		return
	end
	local wave = phase * math.pi * 2
	local gait = style.gait
	local bad = if gait:sub(-1) == "R" then "Right" else "Left"
	local s = if bad == "Right" then 1 else -1
	if gait == "limpR" or gait == "limpL" then
		-- quick, short support on the bad leg: the body falls onto it and hauls itself back up
		local load = math.max(0, sin(wave + (if s == 1 then 0 else math.pi)))
		pen.add("Root", CFrame.new(0, -0.26 * load * scale * move, 0) * A(0, 0, -rad(9) * s * load * move))
		pen.add("Waist", A(-rad(10) * load * move, 0, rad(13) * s * load * move))
		pen.mix(bad .. "Knee", A(-rad(9), 0, 0), 0.65 * move)
		pen.mix(OTHER[bad] .. "Shoulder", A(rad(30) + rad(22) * load, 0, -rad(20) * s), 0.5 * move * (1 - fast))
	elseif gait == "dragR" or gait == "dragL" then
		-- the leg trails behind, foot turned out, and is pulled along
		local pull = 0.5 + 0.5 * sin(wave + (if s == 1 then 0 else math.pi))
		local weight = move * (1 - fast * 0.55)
		pen.mix(bad .. "Hip", A(-rad(20) + rad(16) * pull, -rad(30) * s, 0), 0.85 * weight)
		pen.mix(bad .. "Knee", A(-rad(16), 0, 0), 0.85 * weight)
		pen.add("Root", CFrame.new(0, -0.14 * pull * scale * weight, 0) * A(0, rad(9) * s * pull * weight, rad(7) * s * weight))
		pen.add("Waist", A(-rad(9) * weight, -rad(12) * s * pull * weight, -rad(8) * s * weight))
	elseif gait == "lurch" then
		-- every step is a fall that gets caught
		local fall = math.max(0, sin(wave)) ^ 2
		pen.add("Root", A(-rad(7) * fall * move, 0, rad(6) * sin(wave * 0.5) * move))
		pen.add("Waist", A(-rad(20) * fall * move, rad(10) * sin(wave) * move, rad(9) * cos(wave) * move))
		pen.add("Neck", A(rad(18) * fall * move, 0, rad(14) * style.tilt))
	elseif gait == "hunch" then
		pen.add("Waist", A(-rad(26 - 8 * fast) * move, 0, rad(5) * style.tilt))
		pen.add("Neck", A(rad(28) * move, 0, rad(12) * style.tilt))
		pen.mix("RightShoulder", A(rad(18) + rad(12) * sin(wave), 0, rad(4)), 0.55 * move)
		pen.mix("LeftShoulder", A(rad(18) - rad(12) * sin(wave), 0, -rad(4)), 0.55 * move)
	elseif gait == "deadArm" then
		local dead = if style.side == 1 then "Right" else "Left"
		pen.mix(dead .. "Shoulder", A(-rad(8) + rad(11) * sin(wave + 0.9), 0, rad(3) * style.side), 0.95)
		pen.mix(dead .. "Elbow", A(rad(4) + rad(5) * sin(wave + 1.6), 0, 0), 0.95)
		pen.add("Waist", A(-rad(5) * move, 0, -rad(11) * style.side * move))
	elseif gait == "stiff" then
		pen.mix("RightKnee", A(-rad(5), 0, 0), 0.7 * move)
		pen.mix("LeftKnee", A(-rad(5), 0, 0), 0.7 * move)
		pen.add("Root", A(0, 0, rad(7) * sin(wave) * move))
		pen.add("Neck", A(0, 0, rad(26) * style.tilt))
	elseif gait == "flail" then
		-- arms have been forgotten: they whip behind the run
		pen.add("Waist", A(-rad(15 + 9 * fast) * move, rad(8) * sin(wave) * move, 0))
		pen.add("Neck", A(rad(22) * move, 0, rad(10) * style.tilt))
		pen.mix("RightShoulder", A(-rad(34) + rad(26) * sin(wave * 2), 0, rad(24) + rad(10) * sin(wave)), 0.85 * fast)
		pen.mix("LeftShoulder", A(-rad(30) + rad(26) * cos(wave * 2), 0, -rad(26) + rad(10) * cos(wave)), 0.85 * fast)
		pen.mix("RightElbow", A(rad(22) + rad(20) * sin(wave * 2 + 1), 0, 0), 0.8 * fast)
		pen.mix("LeftElbow", A(rad(22) + rad(20) * cos(wave * 2 + 1), 0, 0), 0.8 * fast)
	elseif gait == "sprint" then
		-- freshly turned: still runs like a person, only the head gives it away
		pen.add("Waist", A(-rad(12) * move, 0, 0))
		pen.add("Neck", A(rad(6), 0, rad(24) * style.tilt))
	elseif gait == "heavy" then
		local stamp = math.abs(sin(wave))
		pen.add("Root", CFrame.new(0, -0.12 * stamp * scale * move, 0) * A(0, rad(9) * sin(wave) * move, rad(7) * sin(wave) * move))
		pen.add("Waist", A(-rad(15) * move, -rad(14) * sin(wave) * move, 0))
		pen.mix("RightShoulder", A(rad(24) * sin(wave), 0, rad(22)), 0.7 * move)
		pen.mix("LeftShoulder", A(-rad(24) * sin(wave), 0, -rad(22)), 0.7 * move)
	elseif gait == "crawlish" then
		pen.add("Root", CFrame.new(0, -0.35 * scale * move, 0))
		pen.add("Waist", A(-rad(30) * move, rad(14) * sin(wave) * move, 0))
		pen.add("Neck", A(rad(38) * move, 0, 0))
		pen.add("RightHip", A(rad(20) * move, 0, 0))
		pen.add("LeftHip", A(rad(20) * move, 0, 0))
		pen.add("RightKnee", A(-rad(26) * move, 0, 0))
		pen.add("LeftKnee", A(-rad(26) * move, 0, 0))
	end
end

-- What a zombie does when it has nothing to hunt. k fades the posture in and out (getting up included).
function Motion.rest(pen: Pen, style: Style, t: number, k: number, scale: number)
	if k < 0.01 then
		return
	end
	if style.rest == "kneel" then
		-- bent over something on the ground, tearing at it
		local tear = math.max(0, sin(t * 3.1)) * (0.5 + 0.5 * sin(t * 0.7))
		pen.add("Root", CFrame.new(0, -1.75 * scale * k, 0))
		pen.mix("RightHip", A(rad(82), 0, rad(8)), k)
		pen.mix("LeftHip", A(rad(20), 0, -rad(8)), k)
		pen.mix("RightKnee", A(-rad(112), 0, 0), k)
		pen.mix("LeftKnee", A(-rad(118), 0, 0), k)
		pen.mix("Waist", A(-rad(44) + rad(9) * tear, rad(7) * sin(t * 1.3), 0), k)
		pen.mix("Neck", A(-rad(12) + rad(16) * tear, rad(12) * sin(t * 2.2), rad(10) * style.tilt), k)
		pen.mix("RightShoulder", A(rad(58) + rad(26) * tear, 0, -rad(10)), k)
		pen.mix("LeftShoulder", A(rad(60) - rad(14) * tear, 0, rad(10)), k)
		pen.mix("RightElbow", A(rad(30) + rad(48) * tear, 0, 0), k)
		pen.mix("LeftElbow", A(rad(38), 0, 0), k)
	elseif style.rest == "slump" then
		-- sitting where it died the first time
		pen.add("Root", CFrame.new(0, -2.35 * scale * k, 0) * A(rad(10) * k, 0, 0))
		pen.mix("RightHip", A(rad(84), 0, rad(13)), k)
		pen.mix("LeftHip", A(rad(80), 0, -rad(16)), k)
		pen.mix("RightKnee", A(-rad(12), 0, 0), k)
		pen.mix("LeftKnee", A(-rad(38), 0, 0), k)
		pen.mix("Waist", A(-rad(20) + rad(2) * sin(t * 1.2), 0, rad(9) * style.tilt), k)
		pen.mix("Neck", A(-rad(34), 0, rad(18) * style.tilt), k)
		pen.mix("RightShoulder", A(rad(14), 0, rad(14)), k)
		pen.mix("LeftShoulder", A(rad(10), 0, -rad(18)), k)
	elseif style.rest == "bow" then
		-- folded at the hips, arms hanging, swaying
		pen.add("Waist", A(-rad(58) * k, rad(6) * sin(t * 0.8) * k, rad(5) * sin(t * 1.1) * k))
		pen.mix("Neck", A(-rad(26), 0, rad(16) * style.tilt), k)
		pen.mix("RightShoulder", A(rad(52) + rad(7) * sin(t * 1.1), 0, 0), k)
		pen.mix("LeftShoulder", A(rad(52) + rad(7) * sin(t * 1.1 + 0.6), 0, 0), k)
		pen.mix("RightElbow", A(rad(6), 0, 0), k)
		pen.mix("LeftElbow", A(rad(6), 0, 0), k)
	end
end

-- It has just seen you: a jolt, then the scream. t runs 0..1.
function Motion.alert(pen: Pen, style: Style, t: number)
	local k = curve(t, { { 0, 0 }, { 0.22, 1 }, { 0.7, 1 }, { 1, 0 } })
	local shake = sin(t * 70) * 0.05 * k
	pen.add("Waist", A(rad(16) * k + shake, 0, 0))
	pen.mix("Neck", A(rad(30) + shake, shake * 2, rad(10) * style.tilt), k * 0.9)
	pen.mix("RightShoulder", A(rad(14), 0, rad(46)), k * 0.85)
	pen.mix("LeftShoulder", A(rad(14), 0, -rad(46)), k * 0.85)
	pen.mix("RightElbow", A(rad(62), 0, 0), k * 0.85)
	pen.mix("LeftElbow", A(rad(62), 0, 0), k * 0.85)
end

-- Lost you: stops, sniffs, sweeps the head from side to side.
function Motion.search(pen: Pen, t: number, k: number)
	local look = clamp(math.noise(t * 0.55, 3.3) * 2.4, -1, 1)
	pen.add("Waist", A(rad(4) * k, rad(24) * look * k, 0))
	pen.mix("Neck", A(rad(14) + rad(5) * sin(t * 9), rad(46) * look, rad(8) * look), 0.8 * k)
end

-- Zombie blows. a runs 0..1; the hit lands around 0.55. cramped bends everything in front of a wall.
function Motion.strike(pen: Pen, name: string, a: number, cramped: number)
	local free = 1 - 0.85 * cramped
	local k = curve(a, { { 0, 0 }, { 0.12, 1 }, { 0.85, 1 }, { 1, 0 } })
	if name == "swipeR" or name == "swipeL" then
		local lead = if name == "swipeR" then "Right" else "Left"
		local s = if lead == "Right" then 1 else -1
		local open = curve(a, { { 0, 20 }, { 0.38, 78 }, { 0.6, -42 }, { 1, 0 } })
		pen.mix(lead .. "Shoulder", A(rad(88), 0, 0) * A(0, -rad(open) * s, 0), k)
		pen.mix(lead .. "Elbow", A(rad(28 + 50 * cramped), 0, 0), k)
		pen.mix(OTHER[lead] .. "Shoulder", A(rad(40), 0, -rad(14) * s), k * 0.7)
		pen.add("Waist", A(-rad(14) * k * free, -rad(open) * 0.55 * s * free, 0))
		pen.add("Neck", A(rad(8) * k, rad(open) * 0.3 * s, 0))
	elseif name == "bite" then
		-- grabs with both hands, then the teeth
		local lunge = curve(a, { { 0, 0 }, { 0.35, -12 }, { 0.58, 34 }, { 0.72, 30 }, { 1, 0 } })
		pen.mix("RightShoulder", A(rad(88), 0, -rad(4)), k)
		pen.mix("LeftShoulder", A(rad(88), 0, rad(4)), k)
		local pull = curve(a, { { 0, 20 }, { 0.35, 8 }, { 0.6, 82 }, { 1, 30 } })
		pen.mix("RightElbow", A(rad(pull), 0, 0), k)
		pen.mix("LeftElbow", A(rad(pull), 0, 0), k)
		pen.add("Waist", A(-rad(lunge) * free, 0, 0))
		pen.add("Neck", A(rad(lunge) * 0.5 + sin(a * 46) * 0.14 * k, sin(a * 38) * 0.16 * k, 0))
	elseif name == "overhead" then
		local lift = curve(a, { { 0, 70 }, { 0.4, 172 }, { 0.6, 44 + 52 * cramped }, { 1, 70 } })
		local lean = curve(a, { { 0, 0 }, { 0.4, 20 }, { 0.6, -40 }, { 1, 0 } })
		pen.mix("RightShoulder", A(rad(lift), 0, -rad(6)), k)
		pen.mix("RightElbow", A(rad(30 + 55 * cramped), 0, 0), k)
		pen.mix("LeftShoulder", A(rad(64), 0, rad(6)), k * 0.8)
		pen.mix("LeftElbow", A(rad(30 + 60 * cramped), 0, 0), k * 0.8)
		pen.add("Waist", A(rad(lean) * free, rad(lean) * 0.6 * free, 0))
	else -- slam: both arms up, everything comes down
		local lift = curve(a, { { 0, 80 }, { 0.38, 165 }, { 0.62, 35 + 60 * cramped }, { 1, 80 } })
		local lean = curve(a, { { 0, 0 }, { 0.38, 16 }, { 0.62, -38 }, { 1, 0 } })
		pen.mix("RightShoulder", A(rad(lift), 0, -rad(8)), 0.95 * k)
		pen.mix("LeftShoulder", A(rad(lift - 8), 0, rad(8)), 0.95 * k)
		pen.mix("RightElbow", A(rad(25 + 60 * cramped), 0, 0), 0.9 * k)
		pen.mix("LeftElbow", A(rad(25 + 60 * cramped), 0, 0), 0.9 * k)
		pen.add("Waist", A(rad(lean) * free, 0, 0))
	end
end

---------------------------------------------------------------- player

export type Self = {
	speed: number, side: number, ahead: number, turn: number, stance: string, tired: number, hurt: number, phase: number, still: number, armed: boolean,
}

-- Whole-body attitude: lean into the run, into turns and sideways steps; breathe; favour a wounded side.
function Motion.carry(pen: Pen, me: Self, t: number)
	local run = clamp((me.speed - 12) / 6, 0, 1)
	local go = clamp(me.speed / 8, 0, 1)
	local wave = me.phase * math.pi * 2
	pen.add("Root", A(-rad(7) * run * me.ahead, 0, -rad(5) * me.side * go - me.turn * 0.07 * go))
	pen.add("Waist", A(-rad(9) * run * me.ahead, rad(6) * sin(wave) * go, -rad(4) * me.side * go))
	pen.add("Neck", A(rad(12) * run * me.ahead, 0, rad(4) * me.side * go))

	local calm = 1 - go
	local pace = 1.5 + 3.6 * me.tired
	local breath = sin(t * pace)
	pen.add("Waist", A(rad(1.1 + 3.4 * me.tired) * breath * (1 - run * 0.5), 0, 0))
	pen.add("Neck", A(-rad(0.8 + 2.4 * me.tired) * breath, 0, 0))
	if calm > 0.05 and me.stance ~= "crouch" and me.stance ~= "aim" then
		-- weight moves from one leg to the other; after a while the eyes start checking the corners
		local shift = math.noise(t * 0.22, 7.7) * 1.6
		pen.add("Root", CFrame.new(0.09 * shift * calm, 0, 0) * A(0, 0, -rad(2.2) * shift * calm))
		pen.add("Waist", A(0, 0, rad(3.2) * shift * calm))
		local wary = clamp((me.still - 3.5) / 1.5, 0, 1) * calm
		pen.add("Neck", A(rad(3) * wary, rad(42) * clamp(math.noise(t * 0.3, 1.9) * 2.4, -1, 1) * wary, 0))
		pen.add("Waist", A(0, rad(12) * clamp(math.noise(t * 0.3, 1.9) * 2.4, -1, 1) * wary, 0))
		-- out of breath: folds over, hand on the knee
		local spent = me.tired * clamp(me.still / 0.6, 0, 1) * calm
		pen.add("Waist", A(-rad(30) * spent, 0, 0))
		pen.add("Neck", A(rad(16) * spent, 0, 0))
		pen.mix("LeftShoulder", A(rad(40), 0, rad(5)), spent * 0.9)
		pen.mix("LeftElbow", A(rad(14), 0, 0), spent * 0.9)
		pen.add("RightKnee", A(-rad(14) * spent, 0, 0))
		pen.add("LeftKnee", A(-rad(14) * spent, 0, 0))
		pen.add("RightHip", A(rad(13) * spent, 0, 0))
		pen.add("LeftHip", A(rad(13) * spent, 0, 0))
	end
	if me.hurt > 0.02 then
		local load = math.max(0, sin(wave)) * go
		pen.add("Root", CFrame.new(0, -0.16 * load * me.hurt, 0) * A(0, 0, -rad(6) * load * me.hurt))
		pen.add("Waist", A(-rad(13) * me.hurt, 0, rad(8) * me.hurt))
		pen.mix("RightKnee", A(-rad(12), 0, 0), 0.5 * me.hurt * go)
		if me.stance ~= "aim" then
			-- hand pressed against the ribs
			pen.mix("LeftShoulder", A(rad(24), 0, 0) * A(0, -rad(30), 0), 0.9 * me.hurt)
			pen.mix("LeftElbow", A(rad(98), 0, 0), 0.9 * me.hurt)
		end
	end
end

function Motion.land(pen: Pen, k: number)
	pen.add("Root", CFrame.new(0, -0.5 * k, 0))
	pen.add("Waist", A(-rad(20) * k, 0, 0))
	for _, side in { "Right", "Left" } do
		pen.add(side .. "Hip", A(rad(34) * k, 0, 0))
		pen.add(side .. "Knee", A(-rad(58) * k, 0, 0))
	end
end

function Motion.flinch(pen: Pen, t: number, side: number)
	local k = curve(t, { { 0, 0 }, { 0.12, 1 }, { 0.35, 0.7 }, { 1, 0 } })
	pen.add("Waist", A(rad(12) * k, rad(20) * side * k, rad(9) * side * k))
	pen.add("Neck", A(-rad(16) * k, rad(18) * side * k, 0))
	pen.mix("LeftShoulder", A(rad(72), 0, 0) * A(0, -rad(20), 0), 0.75 * k)
	pen.mix("LeftElbow", A(rad(96), 0, 0), 0.75 * k)
end

-- t runs 0..1 over the time the item takes.
function Motion.use(pen: Pen, item: string, t: number)
	local k = curve(t, { { 0, 0 }, { 0.14, 1 }, { 0.86, 1 }, { 1, 0 } })
	if item == "wrap" then
		-- left forearm offered, right hand winding round it
		local turn = t * 26
		pen.mix("LeftShoulder", A(rad(48), 0, 0) * A(0, -rad(26), 0), k)
		pen.mix("LeftElbow", A(rad(72), 0, 0), k)
		pen.mix("RightShoulder", A(rad(46) + rad(9) * sin(turn), 0, 0) * A(0, rad(30) + rad(9) * cos(turn), 0), k)
		pen.mix("RightElbow", A(rad(78) + rad(12) * cos(turn), 0, 0), k)
		pen.add("Neck", A(-rad(24) * k, 0, 0))
		pen.add("Waist", A(-rad(10) * k, 0, 0))
	else
		local sip = curve(t, { { 0, 0 }, { 0.3, 1 }, { 0.75, 1 }, { 1, 0 } })
		pen.mix("LeftShoulder", A(rad(52 + 24 * sip), 0, 0) * A(0, -rad(30), 0), k)
		pen.mix("LeftElbow", A(rad(70 + 62 * sip) + rad(3) * sin(t * 30), 0, 0), k)
		pen.add("Neck", A(rad(if item == "drink" then 26 else 4) * sip + (if item == "eat" then rad(3) * sin(t * 40) else 0), 0, 0))
	end
end

function Motion.reach(pen: Pen, t: number, low: number)
	local k = curve(t, { { 0, 0 }, { 0.3, 1 }, { 0.7, 1 }, { 1, 0 } })
	pen.add("Root", CFrame.new(0, -0.75 * low * k, 0))
	pen.add("Waist", A(-rad(14 + 34 * low) * k, rad(14) * k, 0))
	pen.mix("LeftShoulder", A(rad(66 + 8 * sin(t * 24)), 0, rad(6)), k)
	pen.mix("LeftElbow", A(rad(16), 0, 0), k)
	for _, side in { "Right", "Left" } do
		pen.add(side .. "Hip", A(rad(44) * low * k, 0, 0))
		pen.add(side .. "Knee", A(-rad(72) * low * k, 0, 0))
	end
end

-- Melee. step 1 forehand, 2 backhand, 3 the finisher. Each weapon has its own weight.
function Motion.swing(pen: Pen, weapon: string, step: number, a: number)
	local k = curve(a, { { 0, 0.4 }, { 0.1, 1 }, { 0.8, 1 }, { 1, 0.4 } })
	local blade = weapon == "Machete"
	if step == 3 then
		local lift = curve(a, { { 0, 30 }, { 0.34, 176 }, { 0.5, 52 }, { 0.72, 18 }, { 1, 20 } })
		local bend = curve(a, { { 0, 0 }, { 0.34, 20 }, { 0.5, -36 }, { 0.75, -30 }, { 1, 0 } })
		local elbow = curve(a, { { 0, 55 }, { 0.34, 92 }, { 0.5, 6 }, { 1, 50 } })
		pen.mix("RightShoulder", A(rad(lift), 0, -rad(10)), 1)
		pen.mix("RightElbow", A(rad(elbow), 0, 0), 1)
		if not blade then
			pen.mix("LeftShoulder", A(rad(lift - 4), 0, rad(14)), 1)
			pen.mix("LeftElbow", A(rad(elbow + 6), 0, 0), 1)
		end
		local crouch = math.max(0, -bend / 36)
		pen.add("Root", CFrame.new(0, -0.3 * crouch, -0.35 * crouch))
		pen.add("Waist", A(rad(bend), if blade then rad(bend) * 0.5 else 0, 0))
		pen.add("Neck", A(-rad(bend) * 0.6, 0, 0))
		pen.add("RightHip", A(rad(34) * crouch, 0, 0))
		pen.add("RightKnee", A(-rad(46) * crouch, 0, 0))
		pen.add("LeftHip", A(-rad(20) * crouch, 0, 0))
		return
	end
	local s = if step == 1 then 1 else -1
	-- the hips start it, the shoulders follow, the arm arrives last
	local hips = curve(a, { { 0, 0 }, { 0.26, 22 }, { 0.48, -24 }, { 1, 0 } }) * s
	local chest = curve(a, { { 0, 0 }, { 0.3, 38 }, { 0.54, -44 }, { 1, 0 } }) * s
	local across = curve(a, { { 0, 10 }, { 0.32, 62 }, { 0.58, -58 }, { 0.78, -50 }, { 1, 0 } }) * s
	local height = if blade then curve(a, { { 0, 60 }, { 0.32, if s == 1 then 138 else 60 }, { 0.58, if s == 1 then 48 else 112 }, { 1, 40 } })
		else curve(a, { { 0, 40 }, { 0.32, 102 }, { 0.58, 82 }, { 1, 30 } })
	local elbow = curve(a, { { 0, 55 }, { 0.32, 78 }, { 0.54, 8 }, { 0.78, 16 }, { 1, 55 } })
	pen.mix("RightShoulder", A(rad(height), 0, 0) * A(0, -rad(across), 0), k)
	pen.mix("RightElbow", A(rad(elbow), 0, 0), k)
	pen.mix("LeftShoulder", A(rad(36), 0, -rad(16)) * A(0, -rad(across) * 0.3, 0), 0.7 * k)
	pen.mix("LeftElbow", A(rad(64), 0, 0), 0.6 * k)
	pen.add("Root", CFrame.new(0, 0, -0.22 * sin(a * math.pi)) * A(0, -rad(hips), 0))
	pen.add("RightHip", A(0, rad(hips) * 0.8, 0))
	pen.add("LeftHip", A(rad(14) * sin(a * math.pi), rad(hips) * 0.8, 0))
	pen.add("Waist", A(-rad(9) * sin(a * math.pi), -rad(chest - hips), 0))
	pen.add("Neck", A(0, rad(chest) * 0.8, 0))
end

return Motion
