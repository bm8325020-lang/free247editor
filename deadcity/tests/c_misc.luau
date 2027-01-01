local p=game.Players.LocalPlayer local R=game.ReplicatedStorage.Remotes repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
local inv R.Inventory.OnClientEvent:Connect(function(i) inv=i end) R.Notify.OnClientEvent:Connect(function(t,k) print("  notify",t,k) end)
local function items() local s="" for _,x in (inv and inv.slots or {}) do s..=x.id.."x"..x.n.." " end return s end
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.5) end
local function take(name) for _,m in workspace.Dynamic:GetChildren() do if m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) go(m:GetPivot().Position+Vector3.new(0,3,2)) q:InputHoldBegin() task.wait(.3) q:InputHoldEnd() task.wait(.3) return end end print("none",name) end
take("Beans") take("Cloth") take("Cloth") print("inv",items(),"hunger",p:GetAttribute("Hunger"),"thirst",p:GetAttribute("Thirst"))
R.UseItem:FireServer("Beans") task.wait(3.5) R.UseItem:FireServer("Water") task.wait(3) print("after use",items(),"hunger",p:GetAttribute("Hunger"),"thirst",p:GetAttribute("Thirst"))
R.Craft:FireServer("Bandage") task.wait(.6) print("craft bandage",items()) R.Craft:FireServer("NadaDisso") R.UseItem:FireServer(123) R.DropItem:FireServer({}) R.Fire:FireServer("x",5) R.Equip:FireServer(nil) task.wait(.5) print("garbage remotes survived")
-- stairs: climb inside two-storey house by walking up is covered by pathing test
print("WAIT DEATH") repeat task.wait(.2) until p.Character.Humanoid.Health<=0 task.wait(3)
for _,b in p.PlayerGui.Screens:GetDescendants() do if b:IsA("TextButton") and b.Text=="JOGAR DE NOVO" then print("again btn",b.AbsolutePosition+b.AbsoluteSize/2) end end
task.wait(8) print("respawned hp",p.Character and p.Character:FindFirstChild("Humanoid") and p.Character.Humanoid.Health,p:GetAttribute("Hunger"),items(),"hud",p.PlayerGui.Hud.Enabled,"at",p.Character:GetPivot().Position)
-- corpse bag
local n=0 for _,m in workspace.Dynamic:GetChildren() do if m:GetAttribute("Dropped") then n+=1 end end print("END dropped",n)
