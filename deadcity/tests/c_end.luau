-- die in the siege, respawn, switch it on again, win, play again: is the second campaign clean?
local p=game.Players.LocalPlayer repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled
local R=game.ReplicatedStorage.Remotes local CS=game:GetService("CollectionService") local st R.Objective.OnClientEvent:Connect(function(s) st=s end)
local won R.Victory.OnClientEvent:Connect(function() won=true end)
local t0=os.clock() local function log(w) local t={} for _,x in (st and st.steps or {}) do t[#t+1]=(x.done and "[x]" or "[ ]")..tostring(x.text) end print(string.format("E %.0fs %s | %s | %s | scrap %s stage %s scene %s zombies %d hp %d kills %s",os.clock()-t0,w,st and tostring(st.title) or "-",table.concat(t," "),tostring(p:GetAttribute("Scrap")),tostring(p:GetAttribute("Stage")),tostring(p:GetAttribute("Scene")),#workspace.Zombies:GetChildren(),p.Character and p.Character:FindFirstChild("Humanoid") and p.Character.Humanoid.Health or -1,tostring(p:GetAttribute("Kills")))) end
local radio=CS:GetTagged("Radio")[1] local function use(q) q:InputHoldBegin() task.wait(q.HoldDuration+.3) q:InputHoldEnd() task.wait(.8) end
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(1) end
task.wait(1) go(Vector3.new(-334,4,386)) task.wait(1) R.Craft:FireServer("TestParts") task.wait(1) go(radio.Position+Vector3.new(0,1,4)) use(radio.ProximityPrompt) log("installed") use(radio.ProximityPrompt) log("siege on")
task.wait(5) R.Craft:FireServer("TestDie") task.wait(4) log("died in siege") R.Spawn:FireServer() task.wait(4) log("respawned")
R.Craft:FireServer("Short") go(radio.Position+Vector3.new(0,1,4)) log("back at tower") use(radio.ProximityPrompt) log("siege again") task.wait(14) log("after siege")
go(CS:GetTagged("Extraction")[1].Position+Vector3.new(0,3,0)) local t=os.clock() while not won and os.clock()-t<15 do task.wait(.3) end log("won="..tostring(won)) task.wait(3)
R.Spawn:FireServer() task.wait(5) log("new campaign") go(Vector3.new(-334,4,386)) task.wait(3) log("camp again")
for _,m in workspace.Dynamic:GetChildren() do if m:GetAttribute("Quest") then print("E part on map",m.Name) end if m.Name=="RescueHelicopter" then print("E HELI STILL HERE") end end
