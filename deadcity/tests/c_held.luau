-- every piece of the held weapon must keep its place relative to the hand while the arm moves
local p=game.Players.LocalPlayer repeat task.wait(.2) until p.Character and p.Character:FindFirstChild("HeldWeapon") task.wait(1)
local w=p.Character.HeldWeapon local h=p.Character.RightHand local first,worst={},0
for i=1,300 do task.wait() for _,q in w:GetDescendants() do if q:IsA("BasePart") then local o=h.CFrame:PointToObjectSpace(q.Position) first[q]=first[q] or o worst=math.max(worst,(o-first[q]).Magnitude) end end end
print("HELD pieces",#w:GetChildren(),"worst drift",string.format("%.3f",worst))
