-- ===================== CANAIS DE BROADCAST =========================
local Network = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Network")
local BroadcastURE = Network:WaitForChild("CombatBroadcastURE")       -- UnreliableRemoteEvent
local ClientRemote = Network:WaitForChild("CombatClientRemoteEvent") -- RemoteEvent

