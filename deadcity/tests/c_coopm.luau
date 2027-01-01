-- three players: does one rescue / one part advance everybody, and do scrap and chapters stay per player
local p=game.Players.LocalPlayer if p.Name~="Player1" then task.wait(3) game.ReplicatedStorage.Remotes.Spawn:FireServer() end repeat task.wait(.2) until p.Character local st game.ReplicatedStorage.Remotes.Objective.OnClientEvent:Connect(function(s) st=s end)
local function log(w) local t={} for _,x in (st and st.steps or {}) do t[#t+1]=(x.done and "[x]" or "[ ]")..tostring(x.text or x[1]) end print("M",p.Name,w,st and st.title or "-",table.concat(t," "),"scrap",p:GetAttribute("Scrap"),"hp",math.floor(p.Character.Humanoid.Health)) end
local function use(q) q:InputHoldBegin() task.wait(q.HoldDuration+.4) q:InputHoldEnd() end
task.wait(2) local i=tonumber(p.Name:match("%d+")) or 1 p.Character:PivotTo(CFrame.new(-338+i*4,4,386)) task.wait(4) log("camp")
if i==2 then for _,m in workspace.Dynamic:GetChildren() do if m.Name=="Neto" then local h=m:FindFirstChild("HumanoidRootPart") local q=h and h:FindFirstChild("ProximityPrompt") if q and q.Enabled then p.Character:PivotTo(CFrame.new(h.Position+Vector3.new(0,1,4))) task.wait(1) use(q) end end end end
task.wait(4) log("after P2 reached Neto") for _=1,6 do task.wait(4) log("t") end
