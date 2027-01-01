-- camera fixed on the street, over the normal game view
local p=game.Players.LocalPlayer repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
game:GetService("RunService"):BindToRenderStep("T",Enum.RenderPriority.Camera.Value+1.5,function() workspace.CurrentCamera.CFrame=CFrame.lookAt(Vector3.new(-344,7.2,19),Vector3.new(-312,4,-4)) end)
