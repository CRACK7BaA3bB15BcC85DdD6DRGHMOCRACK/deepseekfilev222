local UIS = game:GetService("UserInputService")
local plr = game.Players.LocalPlayer

UIS.InputBegan:Connect(function(inp, gp)
    if gp or inp.KeyCode ~= Enum.KeyCode.X then return end
    local char = plr.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    hrp.CFrame = hrp.CFrame + workspace.CurrentCamera.CFrame.LookVector * 5
end)
