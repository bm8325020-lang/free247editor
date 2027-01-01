local p=game.Players.LocalPlayer print("touch",game:GetService("UserInputService").TouchEnabled,workspace.CurrentCamera.ViewportSize)
for _,b in p.PlayerGui:GetDescendants() do if b:IsA("TextButton") and b.Text=="JOGAR" then print("T btn",b.AbsolutePosition+b.AbsoluteSize/2) end end
game:GetService("UserInputService").InputBegan:Connect(function(i,g) print("in",i.UserInputType.Name,g,i.Position) end)
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
for _,g in p.PlayerGui:GetChildren() do print(g.Name,g.Enabled) end
local v=workspace.CurrentCamera.ViewportSize
for _,b in p.PlayerGui.TouchControls:GetDescendants() do if b:IsA("GuiButton") and b.Visible then local a,c=b.AbsolutePosition,b.AbsolutePosition+b.AbsoluteSize print(b.Name,(b:IsA("TextButton") and b.Text or ""),math.floor(a.X),math.floor(a.Y),math.floor(b.AbsoluteSize.X),(a.X<0 or c.X>v.X or c.Y>v.Y) and "OFFSCREEN" or "") end end
