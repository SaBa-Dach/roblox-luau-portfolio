-- Combat tuning lives in one server-side table. Clients never read these
-- numbers for hit decisions; they only receive feedback after the server
-- has already resolved an attack.

local CombatConfig = {
	-- Distance between root parts. TargetRadius adds leniency for body width.
	MaxRange = 8,
	TargetRadius = 2.5,
	MaxAngleDegrees = 70,
	MaxVerticalOffset = 5,
	-- Minimum time between any two accepted attack requests from one player.
	RequestCooldown = 0.18,
	FriendlyFire = false,
	Combo = {
		Window = 0.85,
		ResetAfterMiss = 0.6,
		Steps = {
			{ Damage = 10, Knockback = 8, HitDelay = 0.08 },
			{ Damage = 12, Knockback = 10, HitDelay = 0.08 },
			{ Damage = 18, Knockback = 28, HitDelay = 0.12 },
		},
	},
}

return CombatConfig
