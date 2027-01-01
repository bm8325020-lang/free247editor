-- plays the whole campaign by teleporting between the places the game itself points to
local CS=game:GetService("CollectionService") local p=game.Players.LocalPlayer local RS=game.ReplicatedStorage
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
local st RS.Remotes.Objective.OnClientEvent:Connect(function(s) st=s end)
RS.Remotes.Say.OnClientEvent:Connect(function(l) for _,x in l do print("SAY",x[1],x[2]) end end)
RS.Remotes.Banner.OnClientEvent:Connect(function(a,b) print("BANNER",a,b) end)
local t0=os.clock()
local function log(w) local s="" if st then for _,x in st.steps do s..=(x.done and "[x]" or "[ ]")..x.text.." " end end print(string.format("C %.0fs %s | %s | %s | %s| %s | scrap %s hp %s safe %s",os.clock()-t0,w,st and st.chapter or "?",st and st.title or "?",s,st and st.label or "?",tostring(p:GetAttribute("Scrap")),tostring(math.ceil(p.Character.Humanoid.Health)),tostring(p:GetAttribute("Safe")))) end
local function go(v) p.Character:PivotTo(CFrame.new(v)) p.Character.PrimaryPart.AssemblyLinearVelocity=Vector3.zero task.wait(.5) end
local function use(q,t) q:InputHoldBegin() task.wait((t or q.HoldDuration)+.3) q:InputHoldEnd() task.wait(.5) end
local function person(n) for _,m in workspace.Dynamic:GetChildren() do if m.Name==n and m:FindFirstChild("HumanoidRootPart") and m.HumanoidRootPart:FindFirstChild("ProximityPrompt") and (m.HumanoidRootPart.ProximityPrompt.Enabled or m:GetAttribute("Home")) then return m end end end
log("start")
go(CS:GetTagged("Camp")[1].Position+Vector3.new(0,3,0)) task.wait(1.2) log("camp")
-- shop
go(person("Celia"):GetPivot().Position+Vector3.new(3,1,0)) task.wait(.6) use(person("Celia").HumanoidRootPart.ProximityPrompt) print("C shop open",p.PlayerGui.Shop.Enabled,"bag",p.PlayerGui.Inventory.Enabled)
local function buy(k) local a=p:GetAttribute("Scrap") RS.Remotes.Buy:FireServer(k) task.wait(.4) print("C buy",k,a,"->",p:GetAttribute("Scrap")) end
buy("Bandage") buy("Bat") buy("Pipe")
if _G.SHOTWAIT then task.wait(_G.SHOTWAIT) end
require(p.PlayerScripts:FindFirstChild("State",true)).set("panelOpen",false)
for _,m in require(RS.Shared.Story).Missions do
 for try=1,14 do local x=person(m.who) if x and x:GetAttribute("Home") then break end go(st.target+Vector3.new(2,1,3)) if try==1 then log("at "..m.who) end if x then use(x.HumanoidRootPart.ProximityPrompt) end task.wait(3) end
 log("freed "..m.who)
 for try=1,6 do local had=false for _,s in require(p.PlayerScripts:FindFirstChild("State",true)).data.inventory.slots do had=had or s.id==m.part end if had then break end for _,d in workspace.Dynamic:GetChildren() do if d:GetAttribute("Item")==m.part then go(d:GetPivot().Position+Vector3.new(0,3,2)) local q=d:FindFirstChildWhichIsA("ProximityPrompt",true) if q then use(q) end end end end task.wait(.8)
 log("part "..m.part)
 if m.who=="Neto" then p:SetAttribute("TestDie",true) end
 if m.who=="Rocha" and not _G.nodie then _G.nodie=true print("C dying with the parts at",p.Character:GetPivot().Position) RS.Remotes.Craft:FireServer("TestDie") task.wait(2) print("C bag",p:GetAttribute("BagAt"),"scrap",p:GetAttribute("Scrap")) local old=p.Character RS.Remotes.Spawn:FireServer() repeat task.wait(.2) until p.Character~=old and p.Character and p.Character.PrimaryPart task.wait(2.5) log("respawned") print("C now at",p.Character:GetPivot().Position,"holding",p:GetAttribute("Equipped"))
 for _,id in {"Battery","Antenna"} do for _,d in workspace.Dynamic:GetChildren() do if d:GetAttribute("Item")==id then go(d:GetPivot().Position+Vector3.new(0,3,2)) use(d:FindFirstChildWhichIsA("ProximityPrompt",true)) end end end log("recovered") end
end
go(CS:GetTagged("Camp")[1].Position+Vector3.new(0,3,0)) task.wait(1) buy("Edge") buy("Pistol") buy("PistolAmmo") buy("Vigor") log("restock")
local r=CS:GetTagged("Radio")[1] go(r.Position+Vector3.new(0,1,4)) local q=r.ProximityPrompt use(q) task.wait(.5) log("install") use(q) task.wait(1) log("switch on")
while st.phase=="siege" do task.wait(5) local n=0 for _,z in workspace.Zombies:GetChildren() do if z:GetAttribute("State")~="Dead" then n+=1 end end print("C siege",st.timeLeft,"zombies",n) end
log("heli") task.wait(10) local e=CS:GetTagged("Extraction")[1] go(e.Position+Vector3.new(0,4,0)) task.wait(7.5) local S=p.PlayerGui.Screens for _,x in S:GetDescendants() do if x:IsA("TextLabel") and x.TextSize>17 and x.Text~="" and x.Parent.Visible then print("C end:",x.Text) end end
