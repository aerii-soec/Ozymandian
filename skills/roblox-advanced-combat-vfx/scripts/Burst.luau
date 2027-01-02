--!strict
local Scope = require(script.Parent.EffectScope)
local Quality = require(script.Parent.Quality)
-- Template must be an authored BasePart containing disabled burst emitters.
return function(template: BasePart, parent: Instance, pose: CFrame, tier: string, count: number, essential: boolean)
 local scope = Scope.new()
 local part = template:Clone()
 part.Anchored = true
 part.CanCollide = false
 part.CanTouch = false
 part.CanQuery = false
 part.CFrame = pose
 local lifetime = 0
 local emitters = {}
 for _, item in part:GetDescendants() do
  if item:IsA('ParticleEmitter') then
   item.Enabled = false
   table.insert(emitters, item)
   lifetime = math.max(lifetime, item.Lifetime.Max)
  end
 end
 scope:own(part)
 part.Parent = parent
 for _, emitter in emitters do
  emitter:Emit(Quality.burst(count, tier, essential))
 end
 scope:expire(lifetime + 0.1)
 return scope
end
