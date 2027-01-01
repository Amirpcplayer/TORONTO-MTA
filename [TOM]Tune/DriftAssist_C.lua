-- Vincent drift stability assist.
-- Only affects the local driver's model-540 vehicle while its Drift Kit is active.
-- When the driver releases steering during a genuine slide, gradually damp yaw
-- rotation so the car keeps its current drift heading instead of snapping/spinning.
local MODEL_ID = 540
local MIN_SPEED = 0.055
local MIN_SLIP_ANGLE = 20
local MAX_SLIP_ANGLE = 150
local YAW_DAMPING = 2.4 -- per second; frame-rate independent

-- Replace GTA's full-lock handbrake on the Vincent with a controlled drift brake.
-- The brake reduces horizontal speed smoothly but preserves a small rolling speed
-- so the wheels and steering remain usable while the driver holds Space.
local DRIFT_BRAKE_MIN_SPEED = 0.028
local DRIFT_BRAKE_DECAY = 1.35 -- horizontal velocity decay per second
local driftBrakeHeld = false

addEventHandler("onClientKey", root, function(key, pressed)
    if key ~= "space" or not isPedInVehicle(localPlayer) then return end
    local vehicle = getPedOccupiedVehicle(localPlayer)
    if not isElement(vehicle) or getVehicleController(vehicle) ~= localPlayer
        or getElementModel(vehicle) ~= MODEL_ID
        or getElementData(vehicle, "DriftKit:Enabled") ~= true then
        return
    end

    -- Track Space; native handbrake is separately disabled while this car is driven.
    driftBrakeHeld = pressed == true
end)

-- Temporary diagnostic command for verifying the local drift-assist state.
addCommandHandler("driftdebug", function()
    local vehicle = getPedOccupiedVehicle(localPlayer)
    local validVehicle = isElement(vehicle) and getVehicleController(vehicle) == localPlayer
    local model = validVehicle and getElementModel(vehicle) or "none"
    local kitEnabled = validVehicle and tostring(getElementData(vehicle, "DriftKit:Enabled")) or "n/a"
    local spaceDown = tostring(getKeyState("space"))
    local handbrakeEnabled = tostring(isControlEnabled("handbrake"))
    local resourceState = getResourceState(getThisResource())
    outputChatBox("[DriftDebug] resource="..tostring(resourceState)
        .." | driver="..tostring(validVehicle)
        .." | model="..tostring(model)
        .." | DriftKit:Enabled="..kitEnabled
        .." | Space="..spaceDown
        .." | nativeHandbrakeEnabled="..handbrakeEnabled
        .." | assistBrakeHeld="..tostring(driftBrakeHeld), 255, 210, 90)
end)

local handbrakeOverrideActive = false
local previousHandbrakeEnabled = true

local function restoreNativeHandbrake()
    if handbrakeOverrideActive then
        toggleControl("handbrake", previousHandbrakeEnabled)
        handbrakeOverrideActive = false
    end
    driftBrakeHeld = false
end

addEventHandler("onClientVehicleExit", root, function(player)
    if player == localPlayer then restoreNativeHandbrake() end
end)

addEventHandler("onClientResourceStop", resourceRoot, restoreNativeHandbrake)

addEventHandler("onClientPreRender", root, function(deltaTime)
    if not isPedInVehicle(localPlayer) then
        restoreNativeHandbrake()
        return
    end

    local vehicle = getPedOccupiedVehicle(localPlayer)
    if not isElement(vehicle)
        or getVehicleController(vehicle) ~= localPlayer
        or getElementModel(vehicle) ~= MODEL_ID
        or getElementData(vehicle, "DriftKit:Enabled") ~= true then
        restoreNativeHandbrake()
        return
    end

    -- Disable GTA handbrake only for this eligible Vincent driver.
    if not handbrakeOverrideActive then
        previousHandbrakeEnabled = isControlEnabled("handbrake")
        toggleControl("handbrake", false)
        handbrakeOverrideActive = true
    end

    local vx, vy, vz = getElementVelocity(vehicle)
    local speed = math.sqrt(vx * vx + vy * vy)

    -- Space is a progressive drift brake, not a wheel-locking handbrake.
    -- Preserve the current travel direction and vertical velocity; do not force
    -- a stationary vehicle to move, and leave steering input fully available.
    if driftBrakeHeld and speed > DRIFT_BRAKE_MIN_SPEED then
        local dt = math.min(math.max(tonumber(deltaTime) or 16, 1), 50) / 1000
        local newSpeed = math.max(DRIFT_BRAKE_MIN_SPEED,
            speed * math.exp(-DRIFT_BRAKE_DECAY * dt))
        local scale = newSpeed / speed
        vx, vy = vx * scale, vy * scale
        setElementVelocity(vehicle, vx, vy, vz)
        speed = newSpeed
    end

    -- Steering input must not skip the custom brake above; only skip yaw damping.
    local left = getPedAnalogControlState(localPlayer, "vehicle_left") or 0
    local right = getPedAnalogControlState(localPlayer, "vehicle_right") or 0
    if left > 0.02 or right > 0.02
        or getPedControlState(localPlayer, "vehicle_left")
        or getPedControlState(localPlayer, "vehicle_right") then
        return
    end

    if speed < MIN_SPEED then return end

    local matrix = getElementMatrix(vehicle)
    if type(matrix) ~= "table" or type(matrix[2]) ~= "table" then return end

    -- Matrix row 2 is the vehicle's forward direction.
    local forward = matrix[2]
    local fx, fy = tonumber(forward[1]) or 0, tonumber(forward[2]) or 0
    local forwardLength = math.sqrt(fx * fx + fy * fy)
    if forwardLength < 0.001 then return end

    local alignment = (fx * vx + fy * vy) / (forwardLength * speed)
    alignment = math.max(-1, math.min(1, alignment))

    -- Do not damp yaw while the vehicle is travelling backwards. Reverse
    -- steering needs its natural rotation to complete tight reversing arcs.
    if alignment < 0.10 then return end

    local slipAngle = math.deg(math.acos(alignment))
    if slipAngle < MIN_SLIP_ANGLE or slipAngle > MAX_SLIP_ANGLE then return end

    local ax, ay, az = getElementAngularVelocity(vehicle)
    if not ax or not ay or not az or math.abs(az) < 0.00001 then return end

    local dt = math.min(math.max(tonumber(deltaTime) or 16, 1), 50) / 1000
    local damping = math.exp(-YAW_DAMPING * dt)
    setElementAngularVelocity(vehicle, ax, ay, az * damping)
end)
