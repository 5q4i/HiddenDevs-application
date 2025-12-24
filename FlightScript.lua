local module = {
	info = {
		flying = false,
		connections = {},
		junk = {},
		current_fov = 70,
		current_velocity = Vector3.zero,
		target_velocity = Vector3.zero,
		actual_speed = 0,
		base_speed = 100,
		base_upward_speed = 150,
		knocked_out = false,
		dead = false,
		revives = 0,
		trail = "None",
		inf_revives = false,
	},
}

--services
local players = game:GetService("Players")
local run_service = game:GetService("RunService")
local tween_service = game:GetService("TweenService")
local marketplace_service = game:GetService("MarketplaceService")
local uis = game:GetService("UserInputService")
--vars
local trail_event = script.trail
local highlight_event = script.highlight
local death_function = script.death
local end_flight = script.end_flight
local trails_table = require(game.ReplicatedStorage.shared.tables.trails_table)

function module.load()
	if run_service:IsServer() then
		local data = require(game.ServerScriptService.server.player_data)

		local function trail(player, state)
			if state == false then
				for i, v in module.info.junk[player] do
					v:Destroy()
				end
			end

			local hrp = player.Character.HumanoidRootPart

			if data.players[player.Name].session.trail == "None" then
				return
			end

			local arg = trails_table[data.players[player.Name].session.trail].info

			local trail_info = { texture = "rbxassetid://2015724", color = Color3.new(1, 1, 1) }

			if arg then
				trail_info = arg
			end

			if not module.info.junk[player] then
				module.info.junk[player] = {}
			end

			if state == true then
				if trail_info.particle then
					local a0 = Instance.new("Attachment")
					table.insert(module.info.junk[player], a0)
					a0.Parent = hrp

					local particle = Instance.new("ParticleEmitter")
					table.insert(module.info.junk[player], particle)
					particle.Parent = a0
					particle.Texture = trail_info.texture
					particle.Size = NumberSequence.new(trail_info.particle.size)
					particle.Lifetime = NumberRange.new(0.3)
					particle.Rate = trail_info.particle.rate
					particle.Rotation = NumberRange.new(0, 360)
					particle.Speed = NumberRange.new(10)
					particle.SpreadAngle = arg.particle.angle
					particle.EmissionDirection = Enum.NormalId.Bottom
				else
					local a0 = Instance.new("Attachment")
					local a1 = Instance.new("Attachment")
					table.insert(module.info.junk[player], a0)
					table.insert(module.info.junk[player], a1)
					a0.Position = Vector3.new(0, 2, 0)
					a1.Position = Vector3.new(0, -2, 0)
					a0.Parent = hrp
					a1.Parent = hrp

					local trail = Instance.new("Trail")
					table.insert(module.info.junk[player], trail)
					trail.Attachment0 = a0
					trail.Attachment1 = a1
					trail.TextureMode = Enum.TextureMode.Stretch
					trail.FaceCamera = true
					trail.Transparency = NumberSequence.new(0, 1)
					trail.Texture = trail_info.texture
					trail.TextureLength = 4
					trail.Color = ColorSequence.new(trail_info.color)
					trail.Parent = hrp
				end
			else
				for i, v in module.info.junk[player] do
					v:Destroy()
				end
				table.clear(module.info.junk[player])
			end
		end

		local function highlight(player)
			local trail_info = { texture = "rbxassetid://2015724", color = Color3.new(1, 1, 1) }

			local arg = trails_table[data.players[player.Name].session.trail].info

			if arg then
				trail_info = arg
			end

			local character = player.character

			local highlight = Instance.new("Highlight")
			highlight.FillColor = trail_info.color
			highlight.FillTransparency = 0
			highlight.OutlineTransparency = 1
			highlight.Parent = character

			local tween = tween_service:Create(highlight, TweenInfo.new(3), { FillTransparency = 1 })
			tween:Play()
			tween.Completed:Wait()
			highlight:Destroy()
		end

		local function death(player)
			local character = player.character

			local highlight = Instance.new("Highlight")
			highlight.FillColor = Color3.new(0.372549, 0.0627451, 0.0666667)
			highlight.FillTransparency = 0
			highlight.OutlineTransparency = 1
			highlight.Parent = character
			local function delete_trail()
				if module.info.junk[player] then
					for i, v in module.info.junk[player] do
						if v:IsA("Trail") then
							v:Destroy()
						end
					end
				end
			end
			delete_trail()
			task.delay(3, function()
				highlight:Destroy()
			end)
			return highlight
		end

		trail_event.OnServerEvent:Connect(function(player, state)
			trail(player, state)
		end)

		highlight_event.OnServerEvent:Connect(function(player, color)
			highlight(player, color)
		end)

		death_function.OnServerInvoke = function(player)
			return death(player)
		end

		print("flight controller loaded! (server) 🎈")
		-- server
	else
		-- client

		--modules
		--vars
		local player = players.LocalPlayer
		local camera = workspace.CurrentCamera
		local screen_gui = player.PlayerGui:WaitForChild("ScreenGui")
		local stop_button_frame = screen_gui.center.leave_flight_button_frame
		local stop_button = screen_gui.center.leave_flight_button_frame.ImageButton

		local revive_thread

		--Events
		local flight_ended = Instance.new("BindableEvent")

		local track = nil

		function module.enter_flight()
			if module.info.flying == true then
				return
			end

			module.info.flying = true

			game.ReplicatedStorage.remotes.gui.progress_bar_event:Fire(true)

			local character = player.Character
			local humanoid: Humanoid = character.Humanoid
			local animator: Animator = humanoid.Animator
			local hrp: BasePart = character.HumanoidRootPart

			task.delay(1, function()
				humanoid:ChangeState(Enum.HumanoidStateType.Flying)
			end)

			stop_button_frame.Visible = true

			camera.FieldOfView = 70
			humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
			humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)

			hrp.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10), math.random(-10, 10), math.random(-10, 10))

			trail_event:FireServer(true)

			local animation = Instance.new("Animation")
			animation.AnimationId = "rbxassetid://10921079380"

			track = animator:LoadAnimation(animation)
			track.Priority = 4
			track.Looped = true

			local speedlines_part = game.ReplicatedStorage.speedlines_part:Clone()
			speedlines_part.CanCollide = false
			speedlines_part.CanTouch = false
			speedlines_part.Parent = workspace
			table.insert(module.info.junk, speedlines_part)

			local base_fov = 70
			local max_fov = 120
			local min_speed = 20
			local max_speed = 100
			local smoothness = 0.15

			module.info.current_velocity = Vector3.new(
				hrp.AssemblyLinearVelocity.X,
				hrp.AssemblyLinearVelocity.Y / 5,
				hrp.AssemblyLinearVelocity.Z
			)

			local trail_stats = trails_table[module.info.trail].stats

			local function calculate_target_velocity(hum: Humanoid)
				local new_velocity = Vector3.new(1, module.info.base_upward_speed * (trail_stats.speed / 1.5), 1)
				local base_speed = module.info.base_speed

				new_velocity = new_velocity
					* Vector3.new(
						hum.MoveDirection.X * base_speed * trail_stats.speed,
						1,
						hum.MoveDirection.Z * base_speed * trail_stats.speed
					)
				module.info.target_velocity = new_velocity
			end

			local function calculate_current_velocity(dt)
				if module.info.knocked_out ~= true and module.info.dead ~= true then
					calculate_target_velocity(humanoid)
				end

				local target = module.info.target_velocity

				local current = module.info.current_velocity
				local new_velocity

				new_velocity = current:Lerp(target, math.clamp(1 * dt * trail_stats.control, 0, 1))

				module.info.current_velocity = new_velocity
			end

			local function delete_healthbar()
				local health_bar = player.PlayerGui.ScreenGui.center.healthbar
				for i, v in health_bar:GetChildren() do
					if v:IsA("Frame") then
						v:Destroy()
					end
				end
				health_bar.Visible = false
			end

			local function initiate_healthbar()
				local health_bar = player.PlayerGui.ScreenGui.center.healthbar
				for i = 1, trails_table[module.info.trail].stats.health - 1 do
					local c = game.ReplicatedStorage.GUI_assets.healthpoint:Clone()
					c.Parent = health_bar
				end
				health_bar.Visible = true
				return health_bar
			end

			local collision_debounce = true

			local bounce_off_factor = 1
			local spin_factor = 10

			local function collision()
				local health = trails_table[module.info.trail].stats.health
				local health_bar = initiate_healthbar()
				collision_debounce = false

				local collision_sound = Instance.new("Sound")
				collision_sound.SoundId = "rbxassetid://6075441854"
				collision_sound.Volume = 0.05
				collision_sound.Parent = game:GetService("SoundService")
				table.insert(module.info.junk, collision_sound)

				local last_pos = Vector3.zero

				local function on_touch(other_part)
					if collision_debounce == true then
						return
					end

					collision_debounce = true
					module.info.knocked_out = true

					local collision_pos = hrp.Position
					local bounce_off_vector = -module.info.current_velocity / 2
					local new_velocity = Vector3.new(
						bounce_off_vector.X * (bounce_off_factor + math.random(1, 50) / 100),
						bounce_off_vector.Y,
						bounce_off_vector.Z * (bounce_off_factor + math.random(1, 50) / 100)
					)
					module.info.current_velocity = new_velocity
					module.info.target_velocity = new_velocity

					hrp.AssemblyAngularVelocity = Vector3.new(
						math.random(-spin_factor, spin_factor),
						math.random(-spin_factor, spin_factor),
						math.random(-spin_factor, spin_factor)
					)

					local info = TweenInfo.new(0.5, Enum.EasingStyle.Bounce, Enum.EasingDirection.InOut, 0, true)
					local zoom_tween = tween_service:Create(camera, info, { FieldOfView = 40 })
					zoom_tween:Play()

					local function death()
						module.info.dead = true

						local new_velocity = Vector3.new(
							hrp.AssemblyLinearVelocity.X / 3,
							-module.info.base_speed,
							hrp.AssemblyLinearVelocity.Z / 3
						)
						module.info.target_velocity = new_velocity

						local function bob_player()
							hrp.AssemblyAngularVelocity = Vector3.new(
								math.random(-spin_factor, spin_factor),
								math.random(-spin_factor, spin_factor),
								math.random(-spin_factor, spin_factor)
							)
						end

						bob_player()

						task.delay(2, function()
							module.info.target_velocity = Vector3.zero
						end)

						local death_sound = Instance.new("Sound")
						death_sound.SoundId = "rbxassetid://6932519682"
						death_sound.Parent = game:GetService("SoundService")
						death_sound.Volume = 0.05
						death_sound:Play()
						table.insert(module.info.junk, death_sound)

						for i, v in health_bar:GetChildren() do
							if v:IsA("Frame") then
								if v.ImageLabel.ImageColor3 == Color3.new(1, 1, 1) then
									v.ImageLabel.ImageColor3 = Color3.fromRGB(56, 56, 56)
								end
							end
						end

						local highlight = death_function:InvokeServer()

						return highlight
					end

					health -= 1

					for i, v in health_bar:GetChildren() do
						if v:IsA("Frame") then
							if v.ImageLabel.ImageColor3 == Color3.new(1, 1, 1) then
								v.ImageLabel.ImageColor3 = Color3.fromRGB(56, 56, 56)
								break
							end
						end
					end

					if health <= 0 or other_part.Name == "kill_part" then
						if other_part.Parent == character then
							return
						end
						if module.info.dead then
							return
						end

						local highlight = death()
						local function initiate_revive()
							local revived = false

							local frame = player.PlayerGui.ScreenGui.center.revive_button_frame

							stop_button_frame.Visible = false
							frame.Visible = true
							if module.info.inf_revives then
								frame.buy_inf_revives.Visible = false
							end

							if module.info.revives > 0 then
								local text = ("Revive + 🛡 " .. tostring(module.info.revives))
								frame.frame.revive_button.TextLabel.Text = text
							else
								frame.frame.revive_button.TextLabel.Text = "Revive + 🛡"
							end

							frame.frame.close_button.Activated:Connect(function()
								module.leave_flight()
								revived = true
							end)

							local function timer()
								local sound = Instance.new("Sound")
								sound.SoundId = "rbxassetid://4621722813"
								sound.Volume = 0.05
								sound.Parent = game:GetService("SoundService")
								for i = 15, 1, -1 do
									if revived then
										break
									end
									sound:Play()
									frame.timer.TextLabel.Text = tostring(i)
									task.wait(1)
									if i == 1 then
										frame.Visible = false
										if revived then
											return
										end
										if module.info.flying == false then
											return
										end
										delete_healthbar()
										module.leave_flight()
										sound:Destroy()
									end
								end
							end
							revive_thread = task.spawn(timer)

							local function revive()
								delete_healthbar()
								initiate_healthbar()

								module.info.dead = false
								module.info.knocked_out = false
								frame.Visible = false
								highlight:Destroy()
								trail_event:FireServer(true)
								hrp.AssemblyAngularVelocity = Vector3.new(
									math.random(-spin_factor, spin_factor),
									math.random(-spin_factor, spin_factor),
									math.random(-spin_factor, spin_factor)
								)
								local function invincible()
									local inv_highlight = Instance.new("Highlight")
									inv_highlight.FillColor = Color3.fromRGB(255, 241, 137)
									inv_highlight.FillTransparency = 0.3
									inv_highlight.Parent = character
									task.delay(10, function()
										collision_debounce = false
										inv_highlight:Destroy()
									end)
								end
								invincible()
								health = trails_table[module.info.trail].stats.health
								revived = true
								stop_button_frame.Visible = true
							end

							frame.frame.revive_button.Activated:Once(function()
								if module.info.inf_revives then
									revive()
									return
								end
								if module.info.revives >= 1 then
									module.info.revives -= 1
									revive()
									return
								else
									marketplace_service:PromptProductPurchase(player, 3384460264)
									script.revive_purchased.OnClientEvent:Once(function()
										if module.info.flying == true then
											revive()
										else
											module.info.revives += 1
											print(module.info.revives .. " Revives")
										end
									end)
								end
							end)
						end
						initiate_revive()
						return
					end

					highlight_event:FireServer(module.info.trail)

					collision_sound.PlaybackSpeed = math.random(100, 200) / 100
					collision_sound:Play()

					task.delay(2, function()
						module.info.knocked_out = false
						task.delay(2.5, function()
							collision_debounce = false
						end)
					end)
				end

				local win_parts_table = {}

				for i, v in character:GetChildren() do
					if v:IsA("BasePart") or v:IsA("MeshPart") then
						local connection = v.Touched:Connect(function(other_part)
							if collision_debounce == true or other_part.CanCollide == false and humanoid.Health > 0 then
								return
							end
							on_touch(other_part)
						end)

						table.insert(module.info.connections, connection)
					end
				end
			end

			local function zoom()
				if not hrp or not camera then
					return
				end
				if module.info.knocked_out == true then
					return
				end

				local velocity = hrp.AssemblyLinearVelocity
				local speed = velocity.Magnitude

				local targetFOV = base_fov
				if speed > min_speed then
					local fovPercent = math.clamp((speed - min_speed) / (max_speed - min_speed), 0, 1)
					targetFOV = base_fov + (max_fov - base_fov) * fovPercent
				end

				local new_fov = camera.FieldOfView + (targetFOV - camera.FieldOfView) * smoothness
				module.info.current_fov = new_fov
				camera.FieldOfView = new_fov
			end

			local offset = 10
			local rate = 1500
			local speed = 20

			local function speed_effect_ORS()
				local viewport_size = camera.ViewportSize
				local ratio = viewport_size.X / viewport_size.Y

				if ratio > 1.5 then
					offset = 6
				else
					offset = 9
				end

				speedlines_part.CFrame = camera.CFrame
					+ camera.CFrame.LookVector * (offset / (camera.FieldOfView / module.info.current_fov))
				speedlines_part.Attachment.ParticleEmitter.Rate = hrp.AssemblyLinearVelocity.Magnitude
					/ 100
					/ speed
					* rate
			end

			local function count_earn()
				local event = game.ReplicatedStorage.remotes.award_cash
				local multiplier = trails_table[module.info.trail].multi.cash
				local prev_pos = hrp.Position.Y
				local earn_task = coroutine.create(function()
					while task.wait(1) do
						local new_pos = hrp.Position.Y
						local diff = new_pos - prev_pos
						if diff > 0 then
							event:FireServer(math.round((diff / 10) * multiplier), false)
						end
						prev_pos = new_pos
					end
				end)
				task.spawn(earn_task)
				flight_ended.Event:Once(function()
					task.cancel(earn_task)
				end)
			end
			task.spawn(count_earn)

			collision()
			track:Play()

			local connection = run_service.RenderStepped:Connect(function(dt)
				module.info.last_pos = hrp.Position
				speed_effect_ORS()
				zoom()
				calculate_current_velocity(dt)
				hrp.AssemblyLinearVelocity = module.info.current_velocity
			end)
			table.insert(module.info.connections, connection)
		end

		function module.leave_flight()
			if module.info.flying == false then
				return
			end

			game.ReplicatedStorage.remotes.gui.progress_bar_event:Fire(false)
			game.ReplicatedStorage.remotes.gui.trail_popup:Fire()
			flight_ended:Fire()

			stop_button_frame.Visible = false
			player.PlayerGui.ScreenGui.center.revive_button_frame.Visible = false

			module.info.flying = false
			module.info.dead = false
			module.info.knocked_out = false

			local character = player.Character
			local humanoid = character.Humanoid :: Humanoid
			local hrp = character.HumanoidRootPart

			pcall(function()
				task.cancel(revive_thread)
			end)
			revive_thread = nil

			local function clean_up()
				humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)

				hrp.CFrame = CFrame.new(67, 3, -0.5)
				hrp.AssemblyLinearVelocity = Vector3.zero

				module.info.current_velocity = Vector3.zero

				for i, v in module.info.connections do
					v:Disconnect()
				end
				for i, v in module.info.junk do
					v:Destroy()
				end
				table.clear(module.info.connections)
				table.clear(module.info.junk)

				local function delete_healthbar()
					local health_bar = player.PlayerGui.ScreenGui.center.healthbar
					for i, v in health_bar:GetChildren() do
						if v:IsA("Frame") then
							v:Destroy()
						end
					end
					health_bar.Visible = false
				end
				delete_healthbar()

				for i, v in character:GetChildren() do
					if v:IsA("Highlight") then
						v:Destroy()
					end
				end

				track:Stop()

				trail_event:FireServer(false)

				camera.FieldOfView = 70
			end
			clean_up()
		end

		game.ReplicatedStorage.remotes.rebirthed.OnClientEvent:Connect(function()
			module.leave_flight()
			task.wait(1)
			module.info.trail = "None"
		end)

		local hitbox = workspace:WaitForChild("hitbox_model").fan_hitbox
		hitbox.Touched:Connect(function(other_part)
			if other_part == player.Character:FindFirstChild("HumanoidRootPart") then
				if player.Character.Humanoid.Health > 0 then
					module.enter_flight()
				end
			end
		end)

		stop_button.Activated:Connect(function()
			module.leave_flight()
		end)

		script.Equip_trail.Event:Connect(function(name)
			if module.info.flying then
				trail_event:FireServer(true)
				module.info.trail = name
				module.leave_flight()
			end
			module.info.trail = name
		end)

		end_flight.OnClientEvent:Connect(function()
			module.leave_flight()
		end)

		player.Character.Humanoid.Died:Connect(function()
			module.leave_flight()
		end)

		local data = game.ReplicatedStorage.remotes.get_player_data:InvokeServer()
		if data ~= nil then
			module.info.trail = data.session.trail
		end

		print("flight controller loaded! (client) 🎈")
	end
end

return module
