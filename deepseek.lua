local x = {}

x.lib = "https://raw.githubusercontent.com/gamesaizicin/-ui/refs/heads/main/main"
x.ui = loadstring(game:HttpGet(x.lib))()

x.pl = game:GetService("Players")
x.rs = game:GetService("ReplicatedStorage")
x.ru = game:GetService("RunService")
x.ws = game:GetService("Workspace")
x.lp = x.pl.LocalPlayer

x.gs = x.rs:WaitForChild("Systems"):WaitForChild("GeneratorSystem")
x.gr = x.gs:WaitForChild("Remotes"):WaitForChild("GenRepair")
x.cg = require(x.gs:WaitForChild("Config"))
x.pst = require(x.rs:WaitForChild("Shared"):WaitForChild("PlayerState"))
x.ta = x.rs:WaitForChild("Systems"):WaitForChild("TaserSystem"):WaitForChild("Remotes"):WaitForChild("Action")

x.bpr = nil

x.mgs = {}
for _, nm in ipairs(x.cg.Challenge.Types) do
	local ok, md = pcall(require, x.gs.Minigames[nm])
	if ok then
		x.mgs[nm] = md
	end
end

x.wt = x.cg.Challenge.WarningTime
x.ii = x.cg.Challenge.InputInterval

x.en = false
x.cu = nil
x.sq = 0
x.li = 0
x.lr = 0
x.pi = {}

x.ct = function()
	if not x.cu or not x.cu.challenge then
		return 0
	end
	local ch = x.cu.challenge
	local el = ch.elapsed or 0
	local nw = x.ws:GetServerTimeNow()
	local st = x.cu.stamp or nw
	return el + math.max(0, nw - st) - x.wt
end

x.sd = function(kd, ex, et)
	if not x.cu or not x.cu.challenge then
		return false
	end
	local ch = x.cu.challenge
	local tm = et or x.ct()
	if tm < 0 then
		return false
	end
	if ch.kind == "Matrix" and tm < ((ch.state and ch.state.reveal) or 0) then
		return false
	end
	local rel = kd == "Hold" and ex ~= nil and ex.down == false
	local nw = os.clock()
	local lst = rel and x.lr or x.li
	if nw - lst < x.ii then
		return false
	end
	if rel then
		x.lr = nw
	else
		x.li = nw
	end
	x.sq = x.sq + 1
	local pd = {kind = kd, t = tm, seq = x.sq}
	if ex then
		for k, v in pairs(ex) do
			pd[k] = v
		end
	end
	x.gr:FireServer("Input", x.cu.gene, ch.id, pd)
	table.insert(x.pi, {
		id = ch.id,
		seq = x.sq,
		payload = pd,
		elapsed = tm,
	})
	if #x.pi > 100 then
		table.remove(x.pi, 1)
	end
	local mg = x.mgs[ch.kind]
	if mg and mg.Input then
		local tu = x.cg.Tuned(ch.kind)
		pcall(mg.Input, ch.state, pd, tm, tu)
	end
	return true
end

x.gr.OnClientEvent:Connect(function(ac, dt)
	if type(dt) ~= "table" then
		return
	end
	if ac == "OpenUI" then
		x.cu = dt
		x.sq = 0
		x.li = 0
		x.lr = 0
		x.pi = {}
	elseif ac == "Snapshot" then
		if x.cu and x.cu.gene == dt.gene then
			local nch = dt.challenge
			if nch then
				local ak = dt.ack or 0
				local kp = {}
				for _, p in ipairs(x.pi) do
					if p.id == nch.id and p.seq > ak then
						table.insert(kp, p)
					end
				end
				x.pi = kp
				for _, p in ipairs(x.pi) do
					local mg = x.mgs[nch.kind]
					if mg and mg.Input then
						local tu = x.cg.Tuned(nch.kind)
						pcall(mg.Input, nch.state, table.clone(p.payload), p.elapsed, tu)
					end
				end
			end
			x.cu.challenge = nch
			x.cu.stamp = dt.stamp
			x.cu.progress = dt.progress
		end
	elseif ac == "Paused" or ac == "Complete" then
		if x.cu and x.cu.gene == dt.gene then
			x.cu = nil
			x.pi = {}
		end
	end
end)

x.hd = {}

x.hd["Matrix"] = function()
	local s = x.cu.challenge.state
	if not s then
		return
	end
	if s.step > #s.sequence then
		return
	end
	local t = x.ct()
	x.sd("Cell", {index = s.sequence[s.step]}, t)
end

x.hd["SparkGap"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("SparkGap")
	local t = x.ct()
	local ps = x.mgs.SparkGap.Position(s, t, tu)
	local nt = tu.Notches
	local df = (s.target - ps) % nt
	if df > nt / 2 then
		df = df - nt
	end
	local mr = s.margin or 0
	if math.abs(df) <= mr then
		x.sd("Fire", nil, t)
	else
		x.sd("Dial", {dir = df > 0 and 1 or -1}, t)
	end
end

x.hd["PressureControl"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("PressureControl")
	local t = x.ct()
	x.mgs.PressureControl.Step(s, t, tu)
	local p = s.pressure
	if p > tu.SafeMax and not s.open then
		x.sd("Valve", nil, t)
	elseif p < tu.SafeMin and s.open then
		x.sd("Valve", nil, t)
	end
end

x.hd["PullStart"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("PullStart")
	local t = x.ct()
	if not s.held then
		x.sd("Hold", {down = true}, t)
	else
		local cg = x.mgs.PullStart.Charge(s, t, tu)
		local z1, z2 = x.mgs.PullStart.Window(s, tu)
		if cg >= z1 and cg <= z2 then
			x.sd("Hold", {down = false}, t)
		end
	end
end

x.hd["QuietLever"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("QuietLever")
	local t = x.ct()
	x.mgs.QuietLever.Step(s, t, tu)
	local rt = s.noise / tu.MaxNoise
	if s.held then
		if rt > 0.75 then
			x.sd("Hold", {down = false}, t)
		end
	else
		if rt < 0.4 and s.progress < 1 then
			x.sd("Hold", {down = true}, t)
		end
	end
end

x.hd["Pipes"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("Pipes")
	local sd = tu.Side
	local gd = s.grid
	local n = sd * sd

	local rp, dn = x.mgs.Pipes.Power(gd, sd)
	if dn then
		return
	end

	local dr = {}
	for i = 1, n do
		local v = gd[i]
		dr[i] = {}
		local N, E, S, W = v.N, v.E, v.S, v.W
		for r = 0, 3 do
			dr[i][r] = {N = N, E = E, S = S, W = W}
			local tN, tE, tS, tW = N, E, S, W
			N = tW
			E = tN
			S = tE
			W = tS
		end
	end

	local vs = {}
	local pr = {}
	local q = {}
	local hd = 1

	for r = 0, 3 do
		if dr[1][r].W then
			vs[1] = vs[1] or {}
			if not vs[1][r] then
				vs[1][r] = true
				table.insert(q, {cell = 1, rot = r})
			end
		end
	end

	local tn = nil

	while hd <= #q do
		local cu = q[hd]
		hd = hd + 1
		local u = cu.cell
		local ru = cu.rot
		local cd = dr[u][ru]

		if u == n and cd.E then
			tn = {cell = u, rot = ru}
			break
		end

		local r = math.floor((u - 1) / sd)
		local c = (u - 1) % sd

		local function tnb(v, rd)
			if not v or (v < 1 or v > n) then return end
			for rv = 0, 3 do
				if dr[v][rv][rd] and not (vs[v] and vs[v][rv]) then
					vs[v] = vs[v] or {}
					vs[v][rv] = true
					pr[v] = pr[v] or {}
					pr[v][rv] = {cell = u, rot = ru}
					table.insert(q, {cell = v, rot = rv})
				end
			end
		end

		if cd.N and r > 0 then tnb(u - sd, "S") end
		if cd.E and c < sd - 1 then tnb(u + 1, "W") end
		if cd.S and r < sd - 1 then tnb(u + sd, "N") end
		if cd.W and c > 0 then tnb(u - 1, "E") end
	end

	if tn then
		local u = tn.cell
		local ru = tn.rot
		while u do
			if ru ~= 0 then
				x.sd("Rotate", {index = u})
				return
			end
			local p = pr[u] and pr[u][ru]
			if p then
				u = p.cell
				ru = p.rot
			else
				u = nil
			end
		end
	end

	local gc = {}
	for i, v in pairs(gd) do
		gc[i] = {N = v.N, E = v.E, S = v.S, W = v.W}
	end

	local bc = nil
	local bs = -1
	local dc = nil
	for cell = 1, n do
		if not rp[cell] then continue end
		local N0, E0, S0, W0 = gd[cell].N, gd[cell].E, gd[cell].S, gd[cell].W
		local cc = gc[cell]
		local cdn = false
		for k = 1, 3 do
			local n_, e, s2, w = N0, E0, S0, W0
			for _ = 1, k do
				n_, e, s2, w = w, n_, e, s2
			end
			cc.N, cc.E, cc.S, cc.W = n_, e, s2, w
			local r2, d2 = x.mgs.Pipes.Power(gc, sd)
			if d2 then
				cdn = true
				break
			end
			local sc = 0
			for i = 1, n do
				if r2[i] then sc = sc + 1 end
			end
			if sc > bs then
				bs = sc
				bc = cell
			end
		end
		cc.N, cc.E, cc.S, cc.W = N0, E0, S0, W0
		if cdn then
			dc = cell
			break
		end
	end

	local tg = dc or bc
	if not tg and n > 0 then
		tg = 1
	end
	if tg then
		x.sd("Rotate", {index = tg})
	end
end

x.hd["FuseBalance"] = function()
	local s = x.cu.challenge.state
	local tg = s.target
	local vl = s.values
	local sl = s.selected
	local n = #vl
	local cs = 0
	for i = 1, n do
		if sl[i] then
			cs = cs + vl[i]
		end
	end
	if cs == tg then
		return
	end
	local so = nil
	local ch = {}
	local function dfs(i, sm)
		if so then
			return
		end
		if i > n then
			if sm == tg then
				so = {}
				for j = 1, n do
					so[j] = ch[j] or false
				end
			end
			return
		end
		dfs(i + 1, sm)
		if not so and sm + vl[i] <= tg then
			ch[i] = true
			dfs(i + 1, sm + vl[i])
			ch[i] = false
		end
	end
	dfs(1, 0)
	if so then
		for i = 1, n do
			if so[i] ~= sl[i] then
				x.sd("Fuse", {index = i})
				return
			end
		end
	end
end

x.hd["BreakerSequence"] = function()
	local s = x.cu.challenge.state
	if s.step > #s.sequence then
		return
	end
	local t = x.ct()
	x.sd("Breaker", {index = s.sequence[s.step]}, t)
end

x.hd["Overcharge"] = function()
	x.sd("Tap")
end

x.hd["Slider"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("Slider")
	local t = x.ct()
	local ps = x.mgs.Slider.Position(t, tu)
	local tl = tu.LatencyTolerance / tu.TravelTime
	if ps >= s.target - tl and ps <= s.target + tu.TargetWidth + tl then
		x.sd("Tap", nil, t)
	end
end

x.hd["WirePatch"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("WirePatch")
	for pg = 1, tu.Count do
		if not s.connected[pg] then
			x.sd("Connect", {plug = pg, port = s.targets[pg]})
			return
		end
	end
end

x.hd["ChokeThrottle"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("ChokeThrottle")
	local t = x.ct()
	x.mgs.ChokeThrottle.Step(s, t, tu)

	if s.stable >= tu.StableTime then
		return
	end

	local bs = nil
	local bc = 0
	for i = 1, 2 do
		local v = x.mgs.ChokeThrottle.Value(s, i, t, tu)
		if v < tu.ZoneMin then
			local sc = tu.ZoneMin - v + 1000
			if sc > bc then
				bc = sc
				bs = {lever = i, dir = 1}
			end
		elseif v > tu.ZoneMax then
			local sc = v - tu.ZoneMax + 1000
			if sc > bc then
				bc = sc
				bs = {lever = i, dir = -1}
			end
		end
	end

	if not bs then
		for i = 1, 2 do
			local of = s.offset[i]
			local ds = math.abs(of - 50)
			if ds > 4 then
				local sc = ds
				if sc > bc then
					bc = sc
					bs = {lever = i, dir = of < 50 and 1 or -1}
				end
			end
		end
	end

	if bs then
		x.sd("Lever", {lever = bs.lever, dir = bs.dir}, t)
	end
end

x.hd["FrequencyMatch"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("FrequencyMatch")
	local t = x.ct()
	if s.frequency == s.targetFrequency and s.phase == s.targetPhase then
		x.sd("Lock", nil, t)
		return
	end
	if s.frequency ~= s.targetFrequency then
		x.sd("Knob", {knob = 1, dir = s.frequency < s.targetFrequency and 1 or -1}, t)
		return
	end
	if s.phase ~= s.targetPhase then
		local df = (s.targetPhase - s.phase) % tu.Phases
		if df > tu.Phases / 2 then
			df = df - tu.Phases
		end
		x.sd("Knob", {knob = 2, dir = df > 0 and 1 or -1}, t)
	end
end

x.hd["PrimerBulb"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("PrimerBulb")
	local t = x.ct()
	x.mgs.PrimerBulb.Step(s, t, tu)
	if s.fuel < tu.SafeMin then
		x.sd("Pump", nil, t)
	end
end

x.hd["RustedBolt"] = function()
	local s = x.cu.challenge.state
	local tu = x.cg.Tuned("RustedBolt")
	local t = x.ct()
	if s.lastAt >= 0 and t - s.lastAt < tu.MinGap then
		return
	end
	local sd = s.lastSide == 1 and 2 or 1
	x.sd("Turn", {side = sd}, t)
end

x.ru.RenderStepped:Connect(function()
	if not x.en or not x.cu or not x.cu.challenge then
		return
	end
	if x.pst.Out(x.lp) then
		return
	end
	local h = x.hd[x.cu.challenge.kind]
	if h then
		pcall(h)
	end
end)

x.ie = false
x.inf = false
x.gh = false
x.gp = false
x.be = false
x.bd = false
x.ce = false
x.cf = false
x.cne = false
x.cnf = false
x.ad = false
x.ap = false
x.as = false
x.ac = false
x.sl = false
x.ae = false
x.adb = false

x.tpwalking = false
x.tpwalkSpeed = 5
x.instantInteract = false
x.OriginalHoldTimes = {}
x.promptConnection = nil
x.heartbeatConnection = nil
x.NoclipEnabled = false
x.NoclipConnection = nil
x.playerEspOn = false
x.mapHighlight = false

local function setCharacterCollision(character, state)
	for _, v in ipairs(character:GetDescendants()) do
		if v:IsA("BasePart") then
			v.CanCollide = state
		end
	end
end

local function enableNoclip()
	local character = x.lp.Character
	if not character then return end
	setCharacterCollision(character, false)
	if x.NoclipConnection then
		x.NoclipConnection:Disconnect()
	end
	x.NoclipConnection = x.ru.Stepped:Connect(function()
		if not x.NoclipEnabled then return end
		local char = x.lp.Character
		if char then
			for _, v in ipairs(char:GetDescendants()) do
				if v:IsA("BasePart") then
					v.CanCollide = false
				end
			end
		end
	end)
end

local function disableNoclip()
	if x.NoclipConnection then
		x.NoclipConnection:Disconnect()
		x.NoclipConnection = nil
	end
	local character = x.lp.Character
	if character then
		setCharacterCollision(character, true)
	end
end

x.lp.CharacterAdded:Connect(function()
	if x.NoclipEnabled then
		task.wait(0.2)
		enableNoclip()
	end
end)

local entitiesFolder = x.ws:FindFirstChild("Entities")
local debrisFolder = x.ws:FindFirstChild("Debris")
local monsterEspEnabled = false
local monsterConnections = {}

local function removeESP(entity)
	if entity:FindFirstChild("ESPHighlight") then
		entity.ESPHighlight:Destroy()
	end
end

local function clearAllESP()
	for _, conn in pairs(monsterConnections) do
		conn:Disconnect()
	end
	table.clear(monsterConnections)
	if entitiesFolder then
		for _, entity in ipairs(entitiesFolder:GetChildren()) do
			removeESP(entity)
		end
	end
	if debrisFolder then
		for _, entity in ipairs(debrisFolder:GetChildren()) do
			if entity.Name == "PunchlineBox" then
				removeESP(entity)
			end
		end
	end
end

local function applyESP(entity)
	if not monsterEspEnabled then return end
	if not entity:IsA("Model") then return end
	local highlight = entity:FindFirstChild("ESPHighlight")
	if not highlight then
		highlight = Instance.new("Highlight")
		highlight.Name = "ESPHighlight"
		highlight.FillColor = Color3.fromRGB(255, 0, 0)
		highlight.FillTransparency = 1
		highlight.OutlineColor = Color3.fromRGB(255, 0, 0)
		highlight.OutlineTransparency = 0
		highlight.Adornee = entity
		highlight.Parent = entity
	end
end

local function watchEntity(entity)
	if not entity:IsA("Model") then return end
	applyESP(entity)
	local childConn = entity.ChildAdded:Connect(function()
		task.wait(0.1)
		applyESP(entity)
	end)
	table.insert(monsterConnections, childConn)
end

local function checkAndWatchDebris(child)
	if child.Name == "PunchlineBox" then
		watchEntity(child)
	end
end

local function startESP()
	if entitiesFolder then
		for _, entity in ipairs(entitiesFolder:GetChildren()) do
			watchEntity(entity)
		end
		local addedConn = entitiesFolder.ChildAdded:Connect(function(entity)
			task.wait(0.1)
			watchEntity(entity)
		end)
		table.insert(monsterConnections, addedConn)
	end
	if debrisFolder then
		for _, child in ipairs(debrisFolder:GetChildren()) do
			checkAndWatchDebris(child)
		end
		local debrisConn = debrisFolder.ChildAdded:Connect(function(child)
			task.wait(0.1)
			checkAndWatchDebris(child)
		end)
		table.insert(monsterConnections, debrisConn)
		local debrisRemovedConn = debrisFolder.ChildRemoved:Connect(function(child)
			if child.Name == "PunchlineBox" then
				removeESP(child)
			end
		end)
		table.insert(monsterConnections, debrisRemovedConn)
	end
end

local function applyPlayerHighlight(parent, outlineColor)
	if parent:FindFirstChild("_KanlHL") then return end
	local hl = Instance.new("Highlight")
	hl.Name = "_KanlHL"
	hl.FillTransparency = 1
	hl.OutlineTransparency = 0
	hl.OutlineColor = outlineColor
	hl.FillColor = outlineColor
	hl.Adornee = parent
	hl.Parent = parent
end

local function applyPlayerEsp(plr)
	if plr == x.lp then return end
	local function onChar(char)
		if x.playerEspOn then applyPlayerHighlight(char, Color3.fromRGB(0, 255, 0)) end
	end
	if plr.Character then onChar(plr.Character) end
	plr.CharacterAdded:Connect(onChar)
end

local function enablePlayerEsp()
	for _, plr in ipairs(x.pl:GetPlayers()) do
		applyPlayerEsp(plr)
	end
	x.pl.PlayerAdded:Connect(function(plr)
		if x.playerEspOn then applyPlayerEsp(plr) end
	end)
end

local function disablePlayerEsp()
	for _, plr in ipairs(x.pl:GetPlayers()) do
		if plr ~= x.lp and plr.Character then
			local hl = plr.Character:FindFirstChild("_KanlHL")
			if hl then hl:Destroy() end
		end
	end
end

x.aesp = function(obj, cl)
	if not obj then return end
	local hl = obj:FindFirstChild("CustomESP_Highlight")
	if not hl then
		hl = Instance.new("Highlight")
		hl.Name = "CustomESP_Highlight"
		hl.Adornee = obj
		hl.FillColor = cl
		hl.FillTransparency = 0.5
		hl.OutlineColor = cl
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = obj
	else
		if hl.Adornee ~= obj then
			hl.Adornee = obj
		end
		if hl.FillColor ~= cl then
			hl.FillColor = cl
		end
		if hl.OutlineColor ~= cl then
			hl.OutlineColor = cl
		end
		if hl.Parent ~= obj then
			hl.Parent = obj
		end
	end
end

x.resp = function(obj)
	if not obj then return end
	local hl = obj:FindFirstChild("CustomESP_Highlight")
	if hl then
		hl:Destroy()
	end
end

x.pick = function(ow)
	if not ow then return nil end
	if ow:IsA("BasePart") then return ow end
	if ow:IsA("Model") then
		if ow.PrimaryPart then return ow.PrimaryPart end
		local bs = nil
		local bz = -1
		for _, d in ipairs(ow:GetDescendants()) do
			if d:IsA("BasePart") then
				local sz = d.Size.X * d.Size.Y * d.Size.Z
				if sz > bz then
					bz = sz
					bs = d
				end
			end
		end
		return bs
	end
	return nil
end

x.slbl = function(ow, dt, en, tx, cl, nm)
	if en then
		if not dt.billboard or not dt.billboard.Parent or not dt.label or not dt.label.Parent then
			if dt.billboard and dt.billboard.Parent then
				dt.billboard:Destroy()
			end
			local an = x.pick(ow)
			if an then
				local bb = Instance.new("BillboardGui")
				bb.Name = nm
				bb.Adornee = an
				bb.Size = UDim2.fromOffset(150, 16)
				bb.AlwaysOnTop = true
				bb.LightInfluence = 0
				bb.MaxDistance = 5000
				bb.StudsOffsetWorldSpace = Vector3.new(0, an.Size.Y / 2 - 0.5, 0)
				bb.Parent = ow
				local lb = Instance.new("TextLabel")
				lb.Name = "Label"
				lb.Size = UDim2.fromScale(1, 1)
				lb.BackgroundTransparency = 1
				lb.TextColor3 = cl
				lb.TextSize = 12
				lb.Font = Enum.Font.GothamMedium
				lb.TextStrokeTransparency = 0.6
				lb.Text = tx
				lb.Parent = bb
				dt.billboard = bb
				dt.label = lb
			end
		else
			if dt.label.Text ~= tx then
				dt.label.Text = tx
			end
			if dt.label.TextColor3 ~= cl then
				dt.label.TextColor3 = cl
			end
		end
	else
		if dt.billboard and dt.billboard.Parent then
			dt.billboard:Destroy()
		end
		dt.billboard = nil
		dt.label = nil
	end
end

x.ic = Color3.fromRGB(255, 50, 50)
x.it = {}

x.aies = function(iv)
	if not iv or not iv.Parent then return end
	if not (iv:IsA("Model") or iv:IsA("BasePart")) then return end

	local dt = x.it[iv]
	if not dt then
		dt = {parts = {}, billboard = nil, label = nil}
		x.it[iv] = dt
	end

	local function sp(pt)
		if not pt or not pt.Parent then return end
		x.aesp(pt, x.ic)
		dt.parts[pt] = pt:FindFirstChild("CustomESP_Highlight")
	end

	if iv:IsA("BasePart") then
		sp(iv)
	else
		for _, d in ipairs(iv:GetDescendants()) do
			if d:IsA("BasePart") then
				sp(d)
			end
		end
	end

	local tx = iv.Name or "Intruder"
	x.slbl(iv, dt, x.inf, tx, x.ic, "CustomIntruderESP_Label")
end

x.ries = function(iv)
	if not iv then return end
	local dt = x.it[iv]
	if dt then
		for pt, hl in pairs(dt.parts) do
			if hl and hl.Parent then
				hl:Destroy()
			end
			if pt then
				local lo = pt:FindFirstChild("CustomESP_Highlight")
				if lo then
					lo:Destroy()
				end
			end
		end
		if dt.billboard and dt.billboard.Parent then
			dt.billboard:Destroy()
		end
		x.it[iv] = nil
	end
	x.resp(iv)
	if iv:IsA("Model") then
		for _, d in ipairs(iv:GetDescendants()) do
			if d:IsA("BasePart") then
				x.resp(d)
			end
		end
	end
end

x.cies = function()
	local tk = {}
	for iv in pairs(x.it) do
		table.insert(tk, iv)
	end
	for _, iv in ipairs(tk) do
		x.ries(iv)
	end
end

x.rils = function()
	for iv, dt in pairs(x.it) do
		if iv.Parent then
			local tx = iv.Name or "Intruder"
			x.slbl(iv, dt, x.inf, tx, x.ic, "CustomIntruderESP_Label")
		end
	end
end

x.gc = Color3.fromRGB(170, 50, 255)
x.gtc = Color3.fromRGB(210, 160, 255)
x.gt = {}

x.fcsp = function(gn, nm)
	local ob = gn:FindFirstChild(nm)
	if ob then
		return ob
	end
	local pr = gn.Parent
	if pr and (pr:IsA("Model") or pr:IsA("Folder")) then
		return pr:FindFirstChild(nm)
	end
	return nil
end

x.fasp = function(gn, nm)
	local at = gn:GetAttribute(nm)
	if at ~= nil then
		return at
	end
	local pr = gn.Parent
	if pr and (pr:IsA("Model") or pr:IsA("Folder")) then
		return pr:GetAttribute(nm)
	end
	return nil
end

x.grv = function(gn)
	local ob = x.fcsp(gn, "IsRepaired")
	if ob and ob:IsA("BoolValue") then
		return ob.Value == true
	end
	local at = x.fasp(gn, "IsRepaired")
	if at == true then
		return true
	end
	return false
end

x.gpv = function(gn)
	local ob = x.fcsp(gn, "RepairProgress")
	if ob and (ob:IsA("NumberValue") or ob:IsA("IntValue")) then
		return ob.Value
	end
	local at = x.fasp(gn, "RepairProgress")
	if type(at) == "number" then
		return at
	end
	return 0
end

x.rges = function(gn)
	if not gn then
		return
	end
	local dt = x.gt[gn]
	if dt then
		if dt.highlight and dt.highlight.Parent then
			dt.highlight:Destroy()
		end
		if dt.billboard and dt.billboard.Parent then
			dt.billboard:Destroy()
		end
		x.gt[gn] = nil
	end
	local h = gn:FindFirstChild("CustomESP_Highlight")
	if h then
		h:Destroy()
	end
	local b = gn:FindFirstChild("CustomESP_Progress")
	if b then
		b:Destroy()
	end
end

x.uges = function(gn)
	if not gn or not gn.Parent then
		return
	end
	if x.grv(gn) then
		x.rges(gn)
		return
	end

	local wh = x.gh
	local wt = x.gp

	if not wh and not wt then
		x.rges(gn)
		return
	end

	local dt = x.gt[gn]
	if not dt then
		dt = {highlight = nil, billboard = nil, label = nil, lastProgress = -1}
		x.gt[gn] = dt
	end

	if wh then
		x.aesp(gn, x.gc)
		if not dt.highlight or not dt.highlight.Parent then
			dt.highlight = gn:FindFirstChild("CustomESP_Highlight")
		end
	elseif dt.highlight then
		if dt.highlight.Parent then
			dt.highlight:Destroy()
		end
		dt.highlight = nil
	end

	if wt then
		if not dt.billboard or not dt.billboard.Parent or not dt.label or not dt.label.Parent then
			if dt.billboard and dt.billboard.Parent then
				dt.billboard:Destroy()
			end
			local bb = Instance.new("BillboardGui")
			bb.Name = "CustomESP_Progress"
			bb.Adornee = gn
			bb.Size = UDim2.fromOffset(150, 16)
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.MaxDistance = 5000
			local an = x.pick(gn) or gn
			local yo = -0.5
			if an and an:IsA("BasePart") then
				yo = an.Size.Y / 2 - 0.5
			end
			bb.StudsOffsetWorldSpace = Vector3.new(0, yo, 0)
			bb.Parent = gn

			local lb = Instance.new("TextLabel")
			lb.Name = "ProgressLabel"
			lb.Size = UDim2.fromScale(1, 1)
			lb.BackgroundTransparency = 1
			lb.TextColor3 = x.gtc
			lb.TextSize = 12
			lb.Font = Enum.Font.GothamMedium
			lb.TextStrokeTransparency = 0.6
			lb.Text = "[generator progress = 0]"
			lb.Parent = bb

			dt.billboard = bb
			dt.label = lb
			dt.lastProgress = -1
		end
		local pv = x.gpv(gn)
		local p = math.floor(pv + 0.5)
		if dt.lastProgress ~= p then
			dt.lastProgress = p
			dt.label.Text = string.format("[generator progress = %d]", p)
		end
		if dt.label.TextColor3 ~= x.gtc then
			dt.label.TextColor3 = x.gtc
		end
	elseif dt.billboard then
		if dt.billboard.Parent then
			dt.billboard:Destroy()
		end
		dt.billboard = nil
		dt.label = nil
	end
end

x.rfs = function()
	local gs = x.ws:FindFirstChild("GenesStorage")
	if not gs then
		return
	end
	for _, c in ipairs(gs:GetChildren()) do
		if c:IsA("MeshPart") or c:IsA("Model") then
			x.uges(c)
		end
	end
	local tk = {}
	for gn in pairs(x.gt) do
		table.insert(tk, gn)
	end
	for _, gn in ipairs(tk) do
		if not gn.Parent or gn.Parent ~= gs then
			x.rges(gn)
		end
	end
end

x.cges = function()
	local tk = {}
	for gn in pairs(x.gt) do
		table.insert(tk, gn)
	end
	for _, gn in ipairs(tk) do
		x.rges(gn)
	end
end

x.bc = Color3.fromRGB(255, 50, 50)
x.bl = Color3.fromRGB(255, 130, 130)
x.bt = {}

x.rbes = function(tr)
	if not tr then return end
	local dt = x.bt[tr]
	if dt then
		for pt, hl in pairs(dt.parts) do
			if hl and hl.Parent then
				hl:Destroy()
			end
			if pt then
				local lo = pt:FindFirstChild("CustomBeartrapESP_Highlight")
				if lo then
					lo:Destroy()
				end
			end
		end
		if dt.billboard and dt.billboard.Parent then
			dt.billboard:Destroy()
		end
		x.bt[tr] = nil
	end
	local h = tr:FindFirstChild("CustomBeartrapESP_Highlight")
	if h then h:Destroy() end
	local b = tr:FindFirstChild("CustomBeartrapESP_Label")
	if b then b:Destroy() end
	if tr:IsA("Model") then
		for _, d in ipairs(tr:GetDescendants()) do
			if d:IsA("BasePart") then
				local hh = d:FindFirstChild("CustomBeartrapESP_Highlight")
				if hh then hh:Destroy() end
			end
		end
	end
end

x.abes = function(tr)
	if not tr or not tr.Parent then return end
	if not (tr:IsA("Model") or tr:IsA("BasePart")) then return end

	local dt = x.bt[tr]
	if not dt then
		dt = {parts = {}, billboard = nil, label = nil}
		x.bt[tr] = dt
	end

	local function sp(pt)
		if not pt or not pt.Parent then return end
		local hl = pt:FindFirstChild("CustomBeartrapESP_Highlight")
		if not hl then
			hl = Instance.new("Highlight")
			hl.Name = "CustomBeartrapESP_Highlight"
			hl.Adornee = pt
			hl.FillTransparency = 1
			hl.OutlineColor = x.bc
			hl.OutlineTransparency = 0
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = pt
		end
		dt.parts[pt] = hl
	end

	if tr:IsA("BasePart") then
		sp(tr)
	else
		for _, d in ipairs(tr:GetDescendants()) do
			if d:IsA("BasePart") then
				sp(d)
			end
		end
	end

	if not dt.billboard or not dt.billboard.Parent or not dt.label or not dt.label.Parent then
		if dt.billboard and dt.billboard.Parent then
			dt.billboard:Destroy()
		end
		local an = x.pick(tr)
		if an then
			local bb = Instance.new("BillboardGui")
			bb.Name = "CustomBeartrapESP_Label"
			bb.Adornee = an
			bb.Size = UDim2.fromOffset(150, 16)
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.MaxDistance = 5000
			bb.StudsOffsetWorldSpace = Vector3.new(0, an.Size.Y / 2 - 0.5, 0)
			bb.Parent = tr

			local lb = Instance.new("TextLabel")
			lb.Name = "Label"
			lb.Size = UDim2.fromScale(1, 1)
			lb.BackgroundTransparency = 1
			lb.TextColor3 = x.bl
			lb.TextSize = 12
			lb.Font = Enum.Font.GothamMedium
			lb.TextStrokeTransparency = 0.6
			lb.Text = "Beartrap"
			lb.Parent = bb

			dt.billboard = bb
			dt.label = lb
		end
	end
end

x.rbfs = function()
	local bt = x.ws:FindFirstChild("Beartraps")
	if not bt then return end
	for _, c in ipairs(bt:GetChildren()) do
		if (c:IsA("Model") or c:IsA("BasePart")) and not x.bt[c] then
			x.abes(c)
		end
	end
	for tr in pairs(x.bt) do
		if not tr.Parent or not tr:IsDescendantOf(bt) then
			x.rbes(tr)
		end
	end
end

x.cbes = function()
	local tk = {}
	for tr in pairs(x.bt) do
		table.insert(tk, tr)
	end
	for _, tr in ipairs(tk) do
		x.rbes(tr)
	end
end

x.cc = Color3.fromRGB(150, 255, 150)
x.cl = Color3.fromRGB(180, 255, 180)
x.cet = {}
x.cdac = nil
x.clca = 0

x.isco = function(ob)
	return ob ~= nil
		and (ob:IsA("Model") or ob:IsA("BasePart"))
		and ob.Name == "HidingCloset"
end

x.rces = function(cs)
	if not cs then return end
	local dt = x.cet[cs]
	if dt then
		for pt, hl in pairs(dt.highlights) do
			if hl and hl.Parent then
				hl:Destroy()
			end
			if pt then
				local lo = pt:FindFirstChild("CustomClosetESP_Highlight")
				if lo then
					lo:Destroy()
				end
			end
		end
		if dt.billboard and dt.billboard.Parent then
			dt.billboard:Destroy()
		end
		x.cet[cs] = nil
	end
end

x.aces = function(cs)
	if not cs or not cs.Parent then return end
	if not (cs:IsA("Model") or cs:IsA("BasePart")) then return end

	local dt = x.cet[cs]
	if not dt then
		dt = {highlights = {}, billboard = nil, label = nil}
		x.cet[cs] = dt
	end

	local function sp(pt)
		if not pt or not pt.Parent then return end
		local hl = pt:FindFirstChild("CustomClosetESP_Highlight")
		if not hl then
			hl = Instance.new("Highlight")
			hl.Name = "CustomClosetESP_Highlight"
			hl.Adornee = pt
			hl.FillColor = x.cc
			hl.FillTransparency = 0.85
			hl.OutlineColor = x.cc
			hl.OutlineTransparency = 0
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = pt
		else
			if hl.FillColor ~= x.cc then
				hl.FillColor = x.cc
			end
			if hl.FillTransparency ~= 0.85 then
				hl.FillTransparency = 0.85
			end
			if hl.OutlineColor ~= x.cc then
				hl.OutlineColor = x.cc
			end
		end
		dt.highlights[pt] = hl
	end

	if cs:IsA("BasePart") then
		sp(cs)
	else
		for _, d in ipairs(cs:GetDescendants()) do
			if d:IsA("BasePart") then
				sp(d)
			end
		end
	end

	local tx = cs.Name or "HidingCloset"
	x.slbl(cs, dt, x.cf, tx, x.cl, "CustomClosetESP_Label")
end

x.ocda = function(ob)
	if not x.ce then return end
	if x.isco(ob) and not x.cet[ob] then
		x.aces(ob)
	end
end

x.sctr = function()
	if x.cdac then return end
	for _, ob in ipairs(x.ws:GetDescendants()) do
		if x.isco(ob) then
			x.aces(ob)
		end
	end
	x.cdac = x.ws.DescendantAdded:Connect(x.ocda)
end

x.tctr = function()
	if x.cdac then
		x.cdac:Disconnect()
		x.cdac = nil
	end
	local tk = {}
	for cs in pairs(x.cet) do
		table.insert(tk, cs)
	end
	for _, cs in ipairs(tk) do
		x.rces(cs)
	end
end

x.rcls = function()
	for cs, dt in pairs(x.cet) do
		if cs.Parent then
			local tx = cs.Name or "HidingCloset"
			x.slbl(cs, dt, x.cf, tx, x.cl, "CustomClosetESP_Label")
		end
	end
end

x.cnc = Color3.fromRGB(255, 200, 50)
x.cnl = Color3.fromRGB(255, 220, 120)
x.cnt = {}
x.cndac = nil
x.cndrc = nil
x.cnca = 0

x.dn = {
	SmallDrawer = true,
	MediumDesk = true,
	Dresser = true,
	DoubleDrawer = true,
}

x.icnn = function(nm)
	if type(nm) ~= "string" then return false end
	if string.sub(nm, 1, 8) ~= "CodeNote" then return false end
	local rt = string.sub(nm, 9)
	if rt == "" then return false end
	return string.match(rt, "^%d+$") ~= nil
end

x.hcnd = function(dr, ex)
	if not dr then return false end
	for _, d in ipairs(dr:GetDescendants()) do
		if d ~= ex and x.icnn(d.Name) then
			return true
		end
	end
	return false
end

x.rcne = function(dr)
	if not dr then return end
	local dt = x.cnt[dr]
	if dt then
		for pt, hl in pairs(dt.highlights) do
			if hl and hl.Parent then
				hl:Destroy()
			end
			if pt then
				local lo = pt:FindFirstChild("CustomCodeNoteESP_Highlight")
				if lo then
					lo:Destroy()
				end
			end
		end
		if dt.billboard and dt.billboard.Parent then
			dt.billboard:Destroy()
		end
		x.cnt[dr] = nil
	end
end

x.acne = function(dr)
	if not dr or not dr.Parent then return end
	if not x.dn[dr.Name] then return end

	local dt = x.cnt[dr]
	if not dt then
		dt = {highlights = {}, billboard = nil, label = nil}
		x.cnt[dr] = dt
	end

	local function sp(pt)
		if not pt or not pt.Parent then return end
		local hl = pt:FindFirstChild("CustomCodeNoteESP_Highlight")
		if not hl then
			hl = Instance.new("Highlight")
			hl.Name = "CustomCodeNoteESP_Highlight"
			hl.Adornee = pt
			hl.FillColor = x.cnc
			hl.FillTransparency = 0.85
			hl.OutlineColor = x.cnc
			hl.OutlineTransparency = 0
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = pt
		else
			if hl.FillColor ~= x.cnc then
				hl.FillColor = x.cnc
			end
			if hl.FillTransparency ~= 0.85 then
				hl.FillTransparency = 0.85
			end
			if hl.OutlineColor ~= x.cnc then
				hl.OutlineColor = x.cnc
			end
		end
		dt.highlights[pt] = hl
	end

	if dr:IsA("BasePart") then
		sp(dr)
	else
		for _, d in ipairs(dr:GetDescendants()) do
			if d:IsA("BasePart") then
				sp(d)
			end
		end
	end

	x.slbl(dr, dt, x.cnf, "Code Note", x.cnl, "CustomCodeNoteESP_Label")
end

x.fdda = function(ob)
	local cu = ob.Parent
	while cu and cu ~= x.ws do
		if x.dn[cu.Name] then
			return cu
		end
		cu = cu.Parent
	end
	return nil
end

x.ocna = function(ob)
	if not x.cne then return end
	if not x.icnn(ob.Name) then return end
	local dr = x.fdda(ob)
	if dr then
		if not x.cnt[dr] then
			x.acne(dr)
		end
	end
end

x.ocrn = function(ob)
	if not x.icnn(ob.Name) then return end
	task.defer(function()
		local dr = x.fdda(ob)
		if not dr then return end
		if x.cnt[dr] and not x.hcnd(dr) then
			x.rcne(dr)
		end
	end)
end

x.scnt = function()
	if x.cndac then return end
	for _, ob in ipairs(x.ws:GetDescendants()) do
		if x.dn[ob.Name] and x.hcnd(ob) then
			x.acne(ob)
		end
	end
	x.cndac = x.ws.DescendantAdded:Connect(x.ocna)
	x.cndrc = x.ws.DescendantRemoving:Connect(x.ocrn)
end

x.tcnt = function()
	if x.cndac then
		x.cndac:Disconnect()
		x.cndac = nil
	end
	if x.cndrc then
		x.cndrc:Disconnect()
		x.cndrc = nil
	end
	local tk = {}
	for dr in pairs(x.cnt) do
		table.insert(tk, dr)
	end
	for _, dr in ipairs(tk) do
		x.rcne(dr)
	end
end

x.rcnl = function()
	for dr, dt in pairs(x.cnt) do
		if dr.Parent then
			x.slbl(dr, dt, x.cnf, "Code Note", x.cnl, "CustomCodeNoteESP_Label")
		end
	end
end

x.bh = {}

x.ctps = function(tr)
	local ps = {}
	if not tr then return ps end
	if tr:IsA("BasePart") then
		table.insert(ps, tr)
	elseif tr:IsA("Model") then
		for _, d in ipairs(tr:GetDescendants()) do
			if d:IsA("BasePart") then
				table.insert(ps, d)
			end
		end
	end
	return ps
end

x.hbt = function(tr)
	if not tr or not tr.Parent then return end
	for _, pt in ipairs(x.ctps(tr)) do
		if not x.bh[pt] then
			x.bh[pt] = {
				Transparency = pt.Transparency,
				CanCollide = pt.CanCollide,
				CanTouch = pt.CanTouch,
				CanQuery = pt.CanQuery,
			}
		end
		pt.Transparency = 1
		pt.CanCollide = false
		pt.CanTouch = false
		pt.CanQuery = false
	end
end

x.rsp = function(pt)
	local sv = x.bh[pt]
	if not sv then return end
	if pt.Parent then
		pt.Transparency = sv.Transparency
		pt.CanCollide = sv.CanCollide
		pt.CanTouch = sv.CanTouch
		pt.CanQuery = sv.CanQuery
	end
	x.bh[pt] = nil
end

x.rab = function()
	local ps = {}
	for pt in pairs(x.bh) do
		table.insert(ps, pt)
	end
	for _, pt in ipairs(ps) do
		x.rsp(pt)
	end
end

x.rbd = function()
	if not x.bd then return end
	local bt = x.ws:FindFirstChild("Beartraps")
	if not bt then return end
	for _, c in ipairs(bt:GetChildren()) do
		if c:IsA("Model") or c:IsA("BasePart") then
			x.hbt(c)
		end
	end
end

x.dpc = {}
x.dpa = 0

x.idpn = function(nm)
	if type(nm) ~= "string" then return false end
	local lw = string.lower(nm)
	return string.find(lw, "destroy") ~= nil
		or string.find(lw, "disarm") ~= nil
		or string.find(lw, "remove") ~= nil
		or string.find(lw, "dismantle") ~= nil
		or string.find(lw, "defuse") ~= nil
end

x.adbt = function()
	if not x.adb then return end
	local bt = x.ws:FindFirstChild("Beartraps")
	if not bt then return end
	local ch = x.lp.Character
	if not ch then return end
	local hp = ch:FindFirstChild("HumanoidRootPart")
	if not hp then return end
	local nw = os.clock()
	for _, ds in ipairs(bt:GetDescendants()) do
		if ds:IsA("ProximityPrompt") and ds.Enabled then
			local mt = x.idpn(ds.Name)
				or x.idpn(ds.ActionText)
				or x.idpn(ds.ObjectText)
			if mt then
				local pr = ds.Parent
				local wp = nil
				if pr and pr:IsA("BasePart") then
					wp = pr.Position
				elseif pr and pr:IsA("Attachment") then
					wp = pr.WorldPosition
				elseif pr then
					local pp = pr:FindFirstChildWhichIsA("BasePart", true)
					if pp then
						wp = pp.Position
					end
				end
				if wp and (hp.Position - wp).Magnitude <= 15 then
					local cd = x.dpc[ds] or 0
					if nw - cd > 0.5 then
						x.dpc[ds] = nw
						pcall(function()
							if type(fireproximityprompt) == "function" then
								fireproximityprompt(ds)
							else
								ds:InputHoldBegin()
								task.wait(math.max(0.05, ds.HoldDuration))
								ds:InputHoldEnd()
							end
						end)
					end
				end
			end
		end
	end
end

x.dd = {}
x.dc = {}
x.pc = {}
x.wac = nil
x.wrc = nil

x.hcsi = function(ob)
	if not ob then return false end
	if ob:GetAttribute("CodeSlot") ~= nil then
		return true
	end
	if ob:FindFirstChild("CodeSlot") then
		return true
	end
	if ob:FindFirstChild("CodeSlot", true) then
		return true
	end
	return false
end

x.iitl = function(ob)
	if not ob then return false end
	if ob:IsA("ProximityPrompt") or ob:IsA("ClickDetector") or ob:IsA("Attachment") then
		return false
	end
	return true
end

x.icio = function(ob)
	if not x.iitl(ob) then return false end
	if x.icnn(ob.Name) then
		return true
	end
	if ob:GetAttribute("CodeSlot") ~= nil then
		return true
	end
	if ob:FindFirstChild("CodeSlot") then
		return true
	end
	return false
end

x.filo = function(ob)
	local cu = ob
	while cu and cu ~= x.ws do
		local ac = cu:GetAttribute("CabinetLoot")
		local ao = cu:GetAttribute("Consumable")
		if ac == true or ao ~= nil then
			return cu
		end
		local vc = cu:FindFirstChild("CabinetLoot")
		if vc and (vc:IsA("BoolValue") or vc:IsA("ObjectValue")) and vc.Value == true then
			return cu
		end
		local vv = cu:FindFirstChild("Consumable")
		if vv then
			return cu
		end
		if cu ~= ob and x.icio(cu) then
			return cu
		end
		cu = cu.Parent
	end
	return nil
end

x.idpr = function(ob, dr)
	if ob.Parent == dr then return true end
	local cu = ob.Parent
	while cu and cu ~= dr do
		if cu:FindFirstChild("IsOpen") then return true end
		if cu:GetAttribute("IsOpen") ~= nil then return true end
		cu = cu.Parent
	end
	if ob:IsA("ProximityPrompt") then
		if ob.ActionText == "Open" or ob.ActionText == "Toggle" or ob.ObjectText == dr.Name then
			return true
		end
	end
	return false
end

x.adpr = function(dr, d)
	local dt = x.dd[dr]
	if not dt then return end
	if not (d:IsA("ProximityPrompt") or d:IsA("ClickDetector")) then return end

	local lo = x.filo(d)
	if lo then
		for _, it in ipairs(dt.items) do
			if it.prompt == d then return end
		end
		table.insert(dt.items, {prompt = d, owner = lo})
		return
	end

	if x.idpr(d, dr) then
		for _, op in ipairs(dt.openers) do
			if op == d then return end
		end
		table.insert(dt.openers, d)
	end
end

x.scdr = function(dr)
	if not x.dn[dr.Name] then return end
	if x.dd[dr] then return end

	local dt = {openers = {}, items = {}}
	x.dd[dr] = dt

	for _, d in ipairs(dr:GetDescendants()) do
		x.adpr(dr, d)
	end

	dt.descAdded = dr.DescendantAdded:Connect(function(d)
		x.adpr(dr, d)
	end)

	dt.descRemoving = dr.DescendantRemoving:Connect(function(d)
		if not (d:IsA("ProximityPrompt") or d:IsA("ClickDetector")) then return end
		for i, op in ipairs(dt.openers) do
			if op == d then
				x.dc[op] = nil
				table.remove(dt.openers, i)
				break
			end
		end
		for i, it in ipairs(dt.items) do
			if it.prompt == d then
				x.pc[it.prompt] = nil
				table.remove(dt.items, i)
				break
			end
		end
	end)
end

x.rmdr = function(dr)
	local dt = x.dd[dr]
	if dt then
		if dt.descAdded then dt.descAdded:Disconnect() end
		if dt.descRemoving then dt.descRemoving:Disconnect() end
		for _, op in ipairs(dt.openers) do
			x.dc[op] = nil
		end
		for _, it in ipairs(dt.items) do
			x.pc[it.prompt] = nil
		end
		x.dd[dr] = nil
	end
end

x.intr = function()
	if x.wac then return end
	for _, ob in ipairs(x.ws:GetDescendants()) do
		if x.dn[ob.Name] then
			x.scdr(ob)
		end
	end
	x.wac = x.ws.DescendantAdded:Connect(function(ob)
		if x.dn[ob.Name] then
			x.scdr(ob)
		end
	end)
	x.wrc = x.ws.DescendantRemoving:Connect(function(ob)
		if x.dd[ob] then
			x.rmdr(ob)
		end
	end)
end

x.std = function()
	if x.wac then
		x.wac:Disconnect()
		x.wac = nil
	end
	if x.wrc then
		x.wrc:Disconnect()
		x.wrc = nil
	end
	local tk = {}
	for dr in pairs(x.dd) do
		table.insert(tk, dr)
	end
	for _, dr in ipairs(tk) do
		x.rmdr(dr)
	end
end

x.gop = function(ob, dr)
	local po = ob.Parent
	if not po then return nil end
	local wp = nil
	if po:IsA("BasePart") then
		wp = po.Position
	elseif po:IsA("Attachment") then
		wp = po.WorldPosition
	end
	if not wp then
		local p = po:FindFirstChildWhichIsA("BasePart", true)
		if p then
			wp = p.Position
		else
			local dp = dr:FindFirstChildWhichIsA("BasePart", true)
			if dp then
				wp = dp.Position
			end
		end
	end
	return wp
end

x.ckdr = function(dr)
	if not x.ad then return end
	if not dr.Parent then return end
	local dt = x.dd[dr]
	if not dt or #dt.openers == 0 then return end

	local ch = x.lp.Character
	if not ch then return end
	local hp = ch:FindFirstChild("HumanoidRootPart")
	if not hp then return end
	local hpp = hp.Position

	for _, op in ipairs(dt.openers) do
		if op.Parent then
			local en = false
			if op:IsA("ProximityPrompt") then
				en = op.Enabled
			elseif op:IsA("ClickDetector") then
				en = true
			end

			if en then
				local io = false
				local cu = op.Parent
				while cu and cu ~= x.ws do
					local oo = cu:FindFirstChild("IsOpen")
					if oo and (oo:IsA("BoolValue") or oo:IsA("IntValue")) then
						if oo.Value == true or oo.Value == 1 then
							io = true
							break
						end
					end
					local at = cu:GetAttribute("IsOpen")
					if at ~= nil then
						if at == true or at == 1 then
							io = true
							break
						end
					end
					if cu == dr then break end
					cu = cu.Parent
				end

				if not io then
					local nw = os.clock()
					local cd = x.dc[op]
					if not cd or nw - cd > 0.2 then
						local wp = x.gop(op, dr)
						if wp and (hpp - wp).Magnitude <= 10 then
							x.dc[op] = nw
							pcall(function()
								if op:IsA("ProximityPrompt") then
									if type(fireproximityprompt) == "function" then
										fireproximityprompt(op)
									else
										op:InputHoldBegin()
										task.wait(math.max(0.05, op.HoldDuration))
										op:InputHoldEnd()
									end
								elseif op:IsA("ClickDetector") then
									fireclickdetector(op)
								end
							end)
						end
					end
				end
			end
		end
	end
end

x.bpc = 0
x.bpn = {}
x.bpd = true
x.bpe = {}

x.refreshBackpack = function()
	local ct = 0
	local nm = {}
	local bp = x.lp:FindFirstChild("Backpack")
	if bp then
		for _, c in ipairs(bp:GetChildren()) do
			if c:IsA("Tool") then
				ct = ct + 1
				nm[c.Name] = (nm[c.Name] or 0) + 1
			end
		end
	end
	local ch = x.lp.Character
	if ch then
		for _, c in ipairs(ch:GetChildren()) do
			if c:IsA("Tool") then
				ct = ct + 1
				nm[c.Name] = (nm[c.Name] or 0) + 1
			end
		end
	end
	x.bpc = ct
	x.bpn = nm
	x.bpd = false
end

x.gbca = function()
	if x.bpd then
		x.refreshBackpack()
	end
	return x.bpc, x.bpn
end

x.connBackpack = function()
	local bp = x.lp:FindFirstChild("Backpack")
	if not bp or x.bpe.bp == bp then return end
	for _, c in ipairs(x.bpe) do
		c:Disconnect()
	end
	table.clear(x.bpe)
	x.bpe.bp = bp
	table.insert(x.bpe, bp.ChildAdded:Connect(function() x.bpd = true end))
	table.insert(x.bpe, bp.ChildRemoved:Connect(function() x.bpd = true end))
	x.bpd = true
end

x.connChar = function(ch)
	x.bpd = true
	ch.ChildAdded:Connect(function(c) if c:IsA("Tool") then x.bpd = true end end)
	ch.ChildRemoved:Connect(function(c) if c:IsA("Tool") then x.bpd = true end end)
end

x.lp.ChildAdded:Connect(function(c)
	if c.Name == "Backpack" then
		x.connBackpack()
	end
end)

x.lp.CharacterAdded:Connect(x.connChar)

if x.lp.Character then
	task.spawn(x.connChar, x.lp.Character)
end

x.connBackpack()

x.ssbt = function()
	local ts = nil
	local bp = x.lp:FindFirstChild("Backpack")
	if bp then
		ts = bp:FindFirstChild("Taser")
	end
	local ch = x.lp.Character
	if not ts and ch then
		ts = ch:FindFirstChild("Taser")
	end
	if not ts then
		return false
	end
	local ro = ts:FindFirstChild("Reserve")
	if ro and (ro:IsA("IntValue") or ro:IsA("NumberValue")) then
		if ro.Value == 1 then
			return true
		end
	end
	local ra = ts:GetAttribute("Reserve")
	if ra ~= nil then
		if ra == 1 then
			return true
		end
	end
	return false
end

x.pcp = function(dr)
	if not x.ap then return end
	local dt = x.dd[dr]
	if not dt or #dt.items == 0 then return end

	local ch = x.lp.Character
	if not ch then return end
	local hp = ch:FindFirstChild("HumanoidRootPart")
	if not hp then return end
	local hpp = hp.Position

	local ct, nm = x.gbca()
	local sb = x.ssbt()
	local nw = os.clock()

	for _, it in ipairs(dt.items) do
		local pr = it.prompt
		local ow = it.owner
		if pr.Parent and ow.Parent then
			local en = false
			if pr:IsA("ProximityPrompt") then
				en = pr.Enabled
			elseif pr:IsA("ClickDetector") then
				en = true
			end

			if en then
				local ib = (ow.Name == "DrawerBattery")
				local is = false
				if not ib then
					if x.icnn(ow.Name) then
						is = true
					elseif x.hcsi(ow) then
						is = true
					end
				end

				local al = false
				if ib then
					if not sb then
						al = true
					end
				elseif is then
					al = true
				else
					if ct < 2 then
						al = true
					end
				end

				if al then
					if not (nm[ow.Name] and nm[ow.Name] > 0) then
						local cd = x.pc[pr]
						if not cd or nw - cd > 0.3 then
							local wp = x.gop(pr, dr)
							if wp and (hpp - wp).Magnitude <= 15 then
								x.pc[pr] = nw
								pcall(function()
									if pr:IsA("ProximityPrompt") then
										if type(fireproximityprompt) == "function" then
											fireproximityprompt(pr)
										else
											pr:InputHoldBegin()
											task.wait(math.max(0.05, pr.HoldDuration))
											pr:InputHoldEnd()
										end
									elseif pr:IsA("ClickDetector") then
										fireclickdetector(pr)
									end
								end)
								return
							end
						end
					end
				end
			end
		end
	end
end

x.rp2 = RaycastParams.new()
x.rp2.FilterType = Enum.RaycastFilterType.Exclude
x.rp2.IgnoreWater = true

x.irg = function(iv)
	local hm = iv:FindFirstChildWhichIsA("Humanoid")
	if hm and hm.PlatformStand then
		return true
	end
	if iv:GetAttribute("Ragdoll") == true then
		return true
	end
	local rv = iv:FindFirstChild("Ragdoll")
	if rv and (rv:IsA("BoolValue") or rv:IsA("IntValue")) and rv.Value == true then
		return true
	end
	return false
end

x.ivs = function(org, tp, im)
	x.rp2.FilterDescendantsInstances = {x.lp.Character, im}
	local dr = tp.Position - org
	local rs = x.ws:Raycast(org, dr, x.rp2)
	if rs then
		return false
	end
	return true
end

x.ccc = nil
x.cac = nil
x.cpt = 0
x.cld = 0
x.crc = ""
x.crp = nil
x.clp = -999
x.clk = -999

x.fccc = function()
	if x.ccc then
		return x.ccc
	end
	local sy = x.rs:FindFirstChild("Systems")
	if not sy then return nil end
	local cs = sy:FindFirstChild("ComputerSystem")
	if not cs then return nil end
	local cm = cs:FindFirstChild("Config")
	if not cm then return nil end
	local ok, cfg = pcall(require, cm)
	if not ok or type(cfg) ~= "table" then
		return nil
	end
	x.ccc = cfg
	return cfg
end

x.fcac = function()
	if x.cac then
		return x.cac
	end
	local sy = x.rs:FindFirstChild("Systems")
	if not sy then return nil end
	local cs = sy:FindFirstChild("ComputerSystem")
	if not cs then return nil end
	local rm = cs:FindFirstChild("Remotes")
	if not rm then return nil end
	local ar = rm:FindFirstChild("Action")
	if not ar then return nil end
	x.cac = ar
	return ar
end

x.incp = function(md)
	local ch = x.lp.Character
	if not ch then return false end
	local hp = ch:FindFirstChild("HumanoidRootPart")
	if not hp then return false end
	local sc = md:FindFirstChild("Screen")
	local sp
	if sc and sc:IsA("BasePart") then
		sp = sc.Position
	else
		local ok, pv = pcall(function()
			return md:GetPivot().Position
		end)
		if ok and pv then
			sp = pv
		else
			local pp = md:FindFirstChildWhichIsA("BasePart", true)
			if not pp then return false end
			sp = pp.Position
		end
	end
	return (hp.Position - sp).Magnitude <= 60
end

x.accp = function()
	if not x.ac then return end
	if x.pst.Out(x.lp) then return end
	local cfg = x.fccc()
	if not cfg then return end
	local ar = x.fcac()
	if not ar then return end
	local md = x.ws:FindFirstChild(cfg.ModelName)
	if not md then return end
	if not x.incp(md) then return end
	if md:GetAttribute("Powered") ~= true then return end
	local ph = md:GetAttribute("Phase") or "Off"

	if x.crp ~= ph then
		x.crp = ph
		if ph == "Sequence" then
			x.crc = ""
			x.clp = -999
		elseif ph == "Keypad" then
			x.clk = -999
		end
	end

	if ph ~= "Keypad" and ph ~= "Sequence" then return end

	local lu = md:GetAttribute("LockedUntil") or 0
	if lu > x.ws:GetServerTimeNow() then return end
	local bn = md:GetAttribute("Banner") or ""

	if ph == "Keypad" then
		if bn == "Denied" then
			if os.clock() - x.cld > 1.0 then
				x.cld = os.clock()
				ar:FireServer("Clear")
			end
			return
		end
		local pl = tonumber(cfg.PinLength) or 0
		if pl <= 0 then return end
		local kn = md:GetAttribute("Known") or ""
		local en = md:GetAttribute("Entered") or ""

		local pslot = md:GetAttribute("PingSlot") or 0
		local phold = md:GetAttribute("PingHold") or 1
		local pstart = md:GetAttribute("PingStart") or 0
		if pslot > 0 then
			local el = x.ws:GetServerTimeNow() - pstart
			if el >= phold + 0.1 then
				ar:FireServer("PingStop")
			end
			return
		end

		local hu = false
		for i = 1, pl do
			local ch = string.sub(kn, i, i)
			if ch == "" or ch == "_" then
				hu = true
				break
			end
		end

		if hu then
			local gs = x.ws:FindFirstChild("GenesStorage")
			if not gs then return end
			local ds = x.rs:FindFirstChild("Systems")
			ds = ds and ds:FindFirstChild("DifficultySystem")
			local dm = ds and ds:FindFirstChild("Config")
			if not dm then return end
			local ok, dc = pcall(require, dm)
			if not ok or type(dc) ~= "table" then return end
			local ok2, df = pcall(function()
				return dc.For()
			end)
			if not ok2 or not df or df.NoteWaypoints ~= "Computer" then return end
			for i = 1, pl do
				local ch = string.sub(kn, i, i)
				if ch == "" or ch == "_" then
					if not gs:GetAttribute("NotePing" .. i) then
						if x.cpt ~= i then
							x.cpt = i
						end
						ar:FireServer("PingStart", i)
						return
					end
				end
			end
			return
		end

		x.cpt = 0
		local el = string.len(en)
		if el < pl then
			local nc = string.sub(kn, el + 1, el + 1)
			local dg = tonumber(nc)
			if dg then
				if os.clock() - x.clk >= 0.15 then
					x.clk = os.clock()
					ar:FireServer("Key", dg)
				end
			end
		end
		return
	end

	if ph == "Sequence" then
		local rt = md:GetAttribute("Route") or ""
		if rt ~= "" then
			x.crc = rt
		end
		local rs = md:GetAttribute("RouteStep") or 0
		local fr = x.crc
		if fr == "" then return end
		local st = {}
		for sp in string.gmatch(fr, "%S+") do
			table.insert(st, sp)
		end
		if rs < #st then
			local nl = st[rs + 1]
			if nl and nl ~= "" then
				if os.clock() - x.clp >= 0.2 then
					x.clp = os.clock()
					ar:FireServer("Proxy", nl)
				end
			end
		end
	end
end

x.stv = nil
x.stc = nil
x.sca = 0

x.fstv = function()
	local ch = x.lp.Character
	if ch then
		local s = ch:FindFirstChild("Stamina")
		if s and (s:IsA("NumberValue") or s:IsA("IntValue")) then
			return s
		end
	end
	local wo = x.ws:FindFirstChild(x.lp.Name)
	if wo then
		local s = wo:FindFirstChild("Stamina")
		if s and (s:IsA("NumberValue") or s:IsA("IntValue")) then
			return s
		end
	end
	if ch then
		for _, d in ipairs(ch:GetDescendants()) do
			if d.Name == "Stamina" and (d:IsA("NumberValue") or d:IsA("IntValue")) then
				return d
			end
		end
	end
	if wo then
		for _, d in ipairs(wo:GetDescendants()) do
			if d.Name == "Stamina" and (d:IsA("NumberValue") or d:IsA("IntValue")) then
				return d
			end
		end
	end
	return nil
end

x.dcst = function()
	if x.stc then
		x.stc:Disconnect()
		x.stc = nil
	end
	x.stv = nil
end

x.aslc = function(v)
	if not v then return end
	if v.Value < 100 then
		v.Value = 100
	end
end

x.tlst = function()
	if x.sl then
		if x.stv and x.stv.Parent then
			x.aslc(x.stv)
			return
		end
		x.dcst()
		local v = x.fstv()
		if v then
			x.stv = v
			x.aslc(v)
			x.stc = v:GetPropertyChangedSignal("Value"):Connect(function()
				if not x.sl then return end
				if x.stv ~= v then return end
				x.aslc(v)
			end)
		end
	else
		if x.stv or x.stc then
			x.dcst()
		end
	end
end

x.gbpr = function()
	if x.bpr and x.bpr.Parent then
		return x.bpr
	end
	local sy = x.rs:FindFirstChild("Systems")
	if not sy then return nil end
	local bt = sy:FindFirstChild("BeartrapSystem")
	if not bt then return nil end
	local rm = bt:FindFirstChild("Remotes")
	if not rm then return nil end
	local r = rm:FindFirstChild("Pry")
	x.bpr = r
	return r
end

x.fprs = function(s)
	local rm = x.gbpr()
	if not rm then return false end
	local ok = pcall(function()
		rm:FireServer(s)
	end)
	return ok
end

x.aep = false
x.aea = 0

x.saep = function()
	if x.aep then
		x.aep = false
		x.fprs(false)
	end
end

x.ipst = function()
	local ch = x.lp.Character
	if not ch then return false end
	if ch:GetAttribute("BeartrapStuck") == true then
		return true
	end
	local bt = x.ws:FindFirstChild("Beartraps")
	if not bt then return false end
	for _, tr in ipairs(bt:GetChildren()) do
		if tr:GetAttribute("VictimUserId") == x.lp.UserId then
			return true
		end
	end
	return false
end

x.aetk = function()
	if not x.ae then
		x.saep()
		return
	end
	if not x.ipst() then
		x.saep()
		return
	end
	if x.aep then
		return
	end
	if x.fprs(true) then
		x.aep = true
	end
end

x.hbd = false
x.hbn = nil
x.hbo = false
x.hbq = {}
x.hbe = {}

x.ghbn = function()
	if x.hbn and type(x.hbn.On) == "function" and type(x.hbn.Fire) == "function" then
		return x.hbn
	end
	local fw = x.rs:FindFirstChild("Framework")
	if not fw then return nil end
	local netM = fw:FindFirstChild("Net")
	if not netM then return nil end
	local ok, mod = pcall(require, netM)
	if not ok or not mod then return nil end
	if type(mod.On) ~= "function" or type(mod.Fire) ~= "function" then return nil end
	x.hbn = mod
	return mod
end

x.rghbh = function()
	if x.hbo then return end
	local net = x.ghbn()
	if not net then return end
	local ok = pcall(function()
		net.On("Locker", function(name, ...)
			if name == "Breath" then
				local beats = ...
				if type(beats) == "table" and #beats > 0 then
					x.hbq = beats
				else
					x.hbq = {}
				end
				x.hbe = {}
			elseif name == "Beat" then
				local idx = ...
				if type(idx) == "number" and idx > 0 then
					x.hbe[idx] = true
				end
			elseif name == "BreathEnd" or name == "Exit" then
				x.hbq = {}
				x.hbe = {}
			end
		end)
	end)
	if ok then
		x.hbo = true
	end
end

x.fbr = function()
	if not x.hbn then return end
	local nw = x.ws:GetServerTimeNow()
	pcall(function()
		x.hbn.Fire("Locker", "Breathe", nw)
	end)
end

x.hbtk = function()
	if not x.hbd then return end
	if #x.hbq == 0 then return end
	local now = x.ws:GetServerTimeNow()
	for i, bt in ipairs(x.hbq) do
		if x.hbe[i] then continue end
		if type(bt) ~= "number" then continue end
		local diff = bt - now
		if diff <= 0.05 and diff >= -0.12 then
			x.hbe[i] = true
			x.fbr()
			break
		end
	end
end

x.lgs = false
x.gea = 0
x.iea = 0
x.bea = 0
x.bda = 0
x.dra = 0
x.asa = 0
x.aca = 0
x.rl = false

x.ru.Heartbeat:Connect(function(dt)
	if x.ie then
		x.iea = x.iea + dt
		if x.iea >= 0.1 then
			x.iea = 0
			for tk in pairs(x.it) do
				if not tk.Parent then
					x.ries(tk)
				end
			end
			local is2 = x.ws:FindFirstChild("IntruderSystem")
			if is2 then
				local iv = is2:FindFirstChild("Intruder")
				if iv then
					x.aies(iv)
				end
			end
		end
	elseif next(x.it) then
		x.cies()
	end

	local ga = x.gh or x.gp
	if ga then
		x.gea = x.gea + dt
		if x.gea >= 0.05 then
			x.gea = 0
			x.rfs()
		end
	elseif x.lgs then
		x.cges()
	end
	x.lgs = ga

	if x.be then
		x.bea = x.bea + dt
		if x.bea >= 0.1 then
			x.bea = 0
			x.rbfs()
		end
	elseif next(x.bt) then
		x.cbes()
	end

	if x.bd then
		x.bda = x.bda + dt
		if x.bda >= 0.15 then
			x.bda = 0
			x.rbd()
		end
	end

	if x.ce then
		x.clca = x.clca + dt
		if x.clca >= 0.5 then
			x.clca = 0
			for cs in pairs(x.cet) do
				if not cs.Parent then
					x.rces(cs)
				end
			end
		end
	elseif next(x.cet) then
		x.tctr()
	end

	if x.cne then
		x.cnca = x.cnca + dt
		if x.cnca >= 0.5 then
			x.cnca = 0
			for dr in pairs(x.cnt) do
				if not dr.Parent or not x.hcnd(dr) then
					x.rcne(dr)
				end
			end
		end
	elseif next(x.cnt) then
		x.tcnt()
	end

	if x.adb then
		x.dpa = x.dpa + dt
		if x.dpa >= 0.2 then
			x.dpa = 0
			pcall(x.adbt)
		end
	end

	if x.ae then
		x.aea = x.aea + dt
		if x.aea >= 0.3 then
			x.aea = 0
			pcall(x.aetk)
		end
	elseif x.aep then
		x.saep()
	end

	if x.hbd then
		if not x.hbo then
			pcall(x.rghbh)
		end
		pcall(x.hbtk)
	end

	if x.ad or x.ap then
		x.dra = x.dra + dt
		if x.dra >= 0.03 then
			x.dra = 0
			local tr = {}
			for dr in pairs(x.dd) do
				if not dr.Parent then
					table.insert(tr, dr)
				else
					if x.ad then x.ckdr(dr) end
					if x.ap then x.pcp(dr) end
				end
			end
			for _, dr in ipairs(tr) do
				x.rmdr(dr)
			end
		end
	end

	if x.ac then
		x.aca = x.aca + dt
		if x.aca >= 0.1 then
			x.aca = 0
			pcall(x.accp)
		end
	end

	if x.sl then
		x.sca = x.sca + dt
		if x.sca >= 0.5 then
			x.sca = 0
			pcall(x.tlst)
		end
	elseif x.stv then
		x.dcst()
	end

	if x.as then
		x.asa = x.asa + dt
		if x.asa >= 0.1 then
			x.asa = 0
			pcall(function()
				local ch = x.lp.Character
				if not ch then return end
				local hp = ch:FindFirstChild("HumanoidRootPart")
				if not hp then return end

				local ts = ch:FindFirstChild("Taser")
				if not ts then
					local bp = x.lp:FindFirstChild("Backpack")
					if bp then
						ts = bp:FindFirstChild("Taser")
					end
				end
				if not ts then return end

				local ao = ts:FindFirstChild("Ammo")
				local av = nil
				if ao and (ao:IsA("IntValue") or ao:IsA("NumberValue")) then
					av = ao.Value
				else
					av = ts:GetAttribute("Ammo")
				end

				if av ~= nil and av <= 0 then
					if not x.rl then
						x.rl = true
						x.ta:FireServer(ts, "Reload")
						task.delay(1.5, function()
							x.rl = false
						end)
					end
					return
				end

				local is2 = x.ws:FindFirstChild("IntruderSystem")
				if not is2 then return end
				local iv = is2:FindFirstChild("Intruder")
				if not iv then return end

				if x.irg(iv) then return end

				local ih = iv:FindFirstChild("HumanoidRootPart")
				if not ih and iv:IsA("Model") then
					ih = iv.PrimaryPart or iv:FindFirstChildWhichIsA("BasePart")
				end
				if not ih then return end

				local ps = ih.Position
				if (hp.Position - ps).Magnitude > 75 then return end

				if not x.ivs(hp.Position, ih, iv) then return end

				if not x.rl then
					x.ta:FireServer(ts, "Fire", vector.create(ps.X, ps.Y, ps.Z))
				end
			end)
		end
	end
end)

x.lp.CharacterRemoving:Connect(function()
	x.saep()
	x.hbq = {}
	x.hbe = {}
end)

x.lp.CharacterAdded:Connect(function()
	x.saep()
	x.hbq = {}
	x.hbe = {}
end)

x.win = x.ui:CreateWindow({
	Title = "UNFAMILIAR",
	Subtitle = "idk",
	Icon = "eye",
	WindowIcon = "eye",
	WindowIconSize = 26,
	IslandIcon = "eye",
	IslandIconSize = 14,
	ThemePreset = "graphite",
	Transparent = true,
	BackgroundTransparency = 0.3,
	SidebarTransparency = 0.2,
	CardTransparency = 0.3,
	Blur = true,
	BlurSize = 14,
	ToggleKey = Enum.KeyCode.RightShift,
	Scale = 1,
	SaveConfig = true,
	ConfigFolder = "GenAuto_" .. tostring(game.GameId or 0),
	ShowProfile = true,
	AutoOpen = true,
	Island = {
		Enabled = true,
		ShowUser = true,
		ShowGame = true,
		ShowFPS = true,
	},
})

x.localmod = x.win:AddPage({ Name = "local modify", Icon = "user" })

x.gspeed = x.localmod:AddGroup({
	Name = "speed",
	Description = "walking speed boost",
	Toggle = true,
	Default = false,
	Flag = "tpSpeed",
	Callback = function(on)
		x.tpwalking = on
		if on then
			task.spawn(function()
				while x.tpwalking do
					local chr = x.lp.Character or x.lp.CharacterAdded:Wait()
					local hrp = chr:FindFirstChild("HumanoidRootPart")
					local hum = chr:FindFirstChildWhichIsA("Humanoid")
					local delta = x.ru.Heartbeat:Wait()
					if hrp and hum and hum.MoveDirection.Magnitude > 0 then
						hrp.CFrame = hrp.CFrame + (hum.MoveDirection * x.tpwalkSpeed * delta)
					end
				end
			end)
		end
	end,
})

x.gspeed:AddSlider({
	Name = "speed value",
	Min = 0,
	Max = 100,
	Default = 5,
	Flag = "tpSpeedValue",
	Callback = function(value)
		x.tpwalkSpeed = value
	end,
})

x.gnoclip = x.localmod:AddGroup({
	Name = "noclip",
	Description = "walk through walls",
	Toggle = true,
	Default = false,
	Flag = "noclip",
	Callback = function(on)
		x.NoclipEnabled = on
		if on then
			enableNoclip()
		else
			disableNoclip()
		end
	end,
})

x.ginstant = x.localmod:AddGroup({
	Name = "instant interact",
	Description = "zero hold duration on prompts",
	Toggle = true,
	Default = false,
	Flag = "instantInteract",
	Callback = function(on)
		x.instantInteract = on
		if on then
			for _, prompt in pairs(x.ws:GetDescendants()) do
				if prompt:IsA("ProximityPrompt") then
					if not x.OriginalHoldTimes[prompt] then
						x.OriginalHoldTimes[prompt] = prompt.HoldDuration
					end
					prompt.HoldDuration = 0
				end
			end
			x.promptConnection = x.ws.DescendantAdded:Connect(function(obj)
				if obj:IsA("ProximityPrompt") then
					if not x.OriginalHoldTimes[obj] then
						x.OriginalHoldTimes[obj] = obj.HoldDuration
					end
					obj.HoldDuration = 0
				end
			end)
			x.heartbeatConnection = x.ru.Heartbeat:Connect(function()
				for prompt, original in pairs(x.OriginalHoldTimes) do
					if prompt and prompt.Parent then
						prompt.HoldDuration = 0
					end
				end
			end)
		else
			if x.promptConnection then x.promptConnection:Disconnect() end
			if x.heartbeatConnection then x.heartbeatConnection:Disconnect() end
			for prompt, original in pairs(x.OriginalHoldTimes) do
				if prompt and prompt.Parent then
					prompt.HoldDuration = original
				end
			end
		end
	end,
})

x.ghighlight = x.localmod:AddGroup({
	Name = "highlight",
	Description = "map brightness boost",
	Toggle = true,
	Default = false,
	Flag = "mapHighlight",
	Callback = function(on)
		x.mapHighlight = on
		local Lighting = game:GetService("Lighting")
		if on then
			Lighting.Brightness = 5
			Lighting.Ambient = Color3.fromRGB(160, 160, 160)
			Lighting.OutdoorAmbient = Color3.fromRGB(180, 180, 180)
		else
			Lighting.Brightness = 1
			Lighting.Ambient = Color3.fromRGB(70, 70, 70)
			Lighting.OutdoorAmbient = Color3.fromRGB(127, 127, 127)
		end
	end,
})
x.esp = x.win:AddPage({ Name = "esp", Icon = "eye" })

x.gie = x.esp:AddGroup({
	Name = "intruder esp",
	Description = "intruder outline highlight",
	Toggle = true,
	Default = false,
	Flag = "intruderEsp",
	Callback = function(on)
		x.ie = on
		if not on then
			x.cies()
		end
	end,
})

x.ginf = x.gie:AddToggle({
	Name = "intruder name",
	Default = false,
	Flag = "intruderFont",
	Callback = function(on)
		x.inf = on
		if x.ie then
			x.rils()
		end
	end,
})

x.ggh = x.esp:AddGroup({
	Name = "generator highlight",
	Description = "generator outline highlight",
	Toggle = true,
	Default = false,
	Flag = "genEspHighlight",
	Callback = function(on)
		x.gh = on
	end,
})

x.ggp = x.ggh:AddToggle({
	Name = "generator progress",
	Default = false,
	Flag = "genEspProgressText",
	Callback = function(on)
		x.gp = on
	end,
})

x.gbe = x.esp:AddGroup({
	Name = "beartrap esp",
	Description = "beartrap outline and label",
	Toggle = true,
	Default = false,
	Flag = "beartrapEsp",
	Callback = function(on)
		x.be = on
		if not on then
			x.cbes()
		end
	end,
})

x.gce = x.esp:AddGroup({
	Name = "closet esp",
	Description = "closet outline highlight",
	Toggle = true,
	Default = false,
	Flag = "closetEsp",
	Callback = function(on)
		x.ce = on
		if on then
			x.sctr()
		else
			x.tctr()
		end
	end,
})

x.gcf = x.gce:AddToggle({
	Name = "closet name",
	Default = false,
	Flag = "closetFont",
	Callback = function(on)
		x.cf = on
		if x.ce then
			x.rcls()
		end
	end,
})

x.gcne = x.esp:AddGroup({
	Name = "code note esp",
	Description = "drawer outline with code note",
	Toggle = true,
	Default = false,
	Flag = "codeNoteEsp",
	Callback = function(on)
		x.cne = on
		if on then
			x.scnt()
		else
			x.tcnt()
		end
	end,
})

x.gcnf = x.gcne:AddToggle({
	Name = "code note name",
	Default = false,
	Flag = "codeNoteFont",
	Callback = function(on)
		x.cnf = on
		if x.cne then
			x.rcnl()
		end
	end,
})

x.gpesp = x.esp:AddGroup({
	Name = "player esp",
	Description = "player outline highlight",
	Toggle = true,
	Default = false,
	Flag = "playerEsp",
	Callback = function(on)
		x.playerEspOn = on
		if on then
			enablePlayerEsp()
		else
			disablePlayerEsp()
		end
	end,
})

x.autp = x.win:AddPage({ Name = "auto", Icon = "zap" })

x.ggm = x.autp:AddGroup({
	Name = "auto minigame",
	Description = "generator minigame automation,maybe have bug",
	Toggle = true,
	Default = false,
	Flag = "genAutoMinigame",
	Callback = function(on)
		x.en = on
		if not on then
			x.cu = nil
			x.pi = {}
		end
	end,
})

x.gad = x.autp:AddGroup({
	Name = "auto drawer",
	Description = "auto open nearby drawer",
	Toggle = true,
	Default = false,
	Flag = "autoDrawer",
	Callback = function(on)
		x.ad = on
		if on then
			x.intr()
		else
			table.clear(x.dc)
			if not x.ap then
				x.std()
			end
		end
	end,
})

x.gap = x.autp:AddGroup({
	Name = "auto pickup",
	Description = "auto pickup drawer items",
	Toggle = true,
	Default = false,
	Flag = "autoPickup",
	Callback = function(on)
		x.ap = on
		if on then
			x.intr()
		else
			table.clear(x.pc)
			if not x.ad then
				x.std()
			end
		end
	end,
})

x.gas = x.autp:AddGroup({
	Name = "auto taser",
	Description = "auto fire intruder",
	Toggle = true,
	Default = false,
	Flag = "autoShoot",
	Callback = function(on)
		x.as = on
		if on then
			x.asa = 0.1
		else
			x.rl = false
		end
	end,
})

x.gac = x.autp:AddGroup({
	Name = "auto computer",
	Description = "auto computer tasks",
	Toggle = true,
	Default = false,
	Flag = "autoComputer",
	Callback = function(on)
		x.ac = on
		if on then
			x.aca = 0.1
			x.cpt = 0
			x.cld = 0
			x.crc = ""
			x.crp = nil
			x.clp = -999
			x.clk = -999
		else
			x.cpt = 0
			x.crc = ""
			x.crp = nil
		end
	end,
})

x.gsl = x.autp:AddGroup({
	Name = "infinite stamina",
	Description = "lock stamina at max",
	Toggle = true,
	Default = false,
	Flag = "staminaLock",
	Callback = function(on)
		x.sl = on
		if on then
			x.sca = 0
			x.tlst()
		else
			x.dcst()
		end
	end,
})

x.ghb = x.autp:AddGroup({
	Name = "auto heartbeat",
	Description = "idk if it'll work, haven't tested it",
	Toggle = true,
	Default = false,
	Flag = "autoHeartbeat",
	Callback = function(on)
		x.hbd = on
		if on then
			x.rghbh()
		else
			x.hbq = {}
			x.hbe = {}
		end
	end,
})

x.gab = x.autp:AddGroup({
	Name = "beartrap auto",
	Description = "escape and remove beartraps",
})

x.gae = x.gab:AddToggle({
	Name = "auto escape",
	Default = false,
	Flag = "autoEscapeBeartrap",
	Callback = function(on)
		x.ae = on
		if on then
			x.aea = 0.3
			x.aetk()
		else
			x.saep()
		end
	end,
})

x.gadb = x.gab:AddToggle({
	Name = "auto destroy",
	Default = false,
	Flag = "autoDestroyBeartrap",
	Callback = function(on)
		x.adb = on
		if on then
			x.dpa = 0
		else
			table.clear(x.dpc)
		end
	end,
})

x.gbd = x.gab:AddToggle({
	Name = "remove beartrap",
	Default = false,
	Flag = "beartrapDelete",
	Callback = function(on)
		x.bd = on
		if on then
			x.bda = 0
			x.rbd()
		else
			x.rab()
		end
	end,
})

task.delay(2, function()
	if x.gie and x.gie:Get() and not x.ie then
		x.ie = true
	end
	if x.ginf and x.ginf:Get() and not x.inf then
		x.inf = true
		if x.ie then x.rils() end
	end
	if x.ggh and x.ggh:Get() and not x.gh then
		x.gh = true
	end
	if x.ggp and x.ggp:Get() and not x.gp then
		x.gp = true
	end
	if x.gbe and x.gbe:Get() and not x.be then
		x.be = true
	end
	if x.gce and x.gce:Get() and not x.ce then
		x.ce = true
		x.sctr()
	end
	if x.gcf and x.gcf:Get() and not x.cf then
		x.cf = true
		if x.ce then x.rcls() end
	end
	if x.gcne and x.gcne:Get() and not x.cne then
		x.cne = true
		x.scnt()
	end
	if x.gcnf and x.gcnf:Get() and not x.cnf then
		x.cnf = true
		if x.cne then x.rcnl() end
	end
	if x.gbd and x.gbd:Get() and not x.bd then
		x.bd = true
		x.rbd()
	end
	if x.ggm and x.ggm:Get() and not x.en then
		x.en = true
	end
	if x.gad and x.gad:Get() and not x.ad then
		x.ad = true
		x.intr()
	end
	if x.gap and x.gap:Get() and not x.ap then
		x.ap = true
		x.intr()
	end
	if x.gas and x.gas:Get() and not x.as then
		x.as = true
		x.asa = 0.1
	end
	if x.gac and x.gac:Get() and not x.ac then
		x.ac = true
		x.aca = 0.1
	end
	if x.gsl and x.gsl:Get() and not x.sl then
		x.sl = true
		x.tlst()
	end
	if x.ghb and x.ghb:Get() and not x.hbd then
		x.hbd = true
		x.rghbh()
	end
	if x.gae and x.gae:Get() and not x.ae then
		x.ae = true
		x.aetk()
	end
	if x.gadb and x.gadb:Get() and not x.adb then
		x.adb = true
	end
end)
