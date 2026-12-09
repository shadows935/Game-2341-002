-- SNAKE DEFENSE (one file)
-- Search for these markers to jump to a part of the game:
--   [SETTINGS]  [PATH]  [BACKGROUND]  [SNAKE]  [TURRET]  [MENU]  [GAME]  [LOVE]


local fieldWidth = 640      -- the menu panel fills the rest of the 800 wide window
local lastWave = 20

-- [SNAKE] settings
local spacing = 26          -- distance between snake segments
local baseSpeed = 45        -- starting snake speed
local speedBoost = 12       -- extra speed gained every 2 waves

-- [TURRET] settings
local turret = {cost = 100, range = 110, cooldown = 0.6, damage = 1}

-- [PATH] settings
local path = {
    {-20, 130}, {520, 130}, {520, 280},
    {110, 280}, {110, 450}, {640, 450},
}


local snake, towers, bullets     -- snake segments, placed turrets, bullets
local money, lives, wave, speed
local state                      -- 'build', 'wave', 'lost' or 'won'
local pathLength


local function distance(x1, y1, x2, y2)
    return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
end


-- Turn "distance travelled along the path" into a screen position
local function pointOnPath(d)
    for i = 1, #path - 1 do
        local a, b = path[i], path[i + 1]
        local length = distance(a[1], a[2], b[1], b[2])

        if d <= length then
            local t = math.max(d, 0) / length
            return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
        end

        d = d - length
    end

    return path[#path][1], path[#path][2]
end

-- How far a spot is from the path (all pieces are straight horizontal
-- or vertical lines)
local function distanceToPath(x, y)
    local best = math.huge

    for i = 1, #path - 1 do
        local a, b = path[i], path[i + 1]
        local nearX = math.max(math.min(a[1], b[1]), math.min(x, math.max(a[1], b[1])))
        local nearY = math.max(math.min(a[2], b[2]), math.min(y, math.max(a[2], b[2])))
        best = math.min(best, distance(x, y, nearX, nearY))
    end

    return best
end


local function drawBackground()
    -- Green grass
    love.graphics.setColor(.2, .55, .25)
    love.graphics.rectangle('fill', 0, 0, fieldWidth, 600)

    -- Black path
    love.graphics.setColor(0, 0, 0)
    for i = 1, #path - 1 do
        local a, b = path[i], path[i + 1]
        love.graphics.rectangle(
            'fill',
            math.min(a[1], b[1]) - 18,
            math.min(a[2], b[2]) - 18,
            math.abs(b[1] - a[1]) + 36,
            math.abs(b[2] - a[2]) + 36
        )
    end
end


local function startSnake()
    -- Waves 1-2 are the same speed, 3-4 are faster, and so on
    speed = baseSpeed + math.floor((wave - 1) / 2) * speedBoost
    snake = {}

    for i = 1, 6 + wave * 2 do
        table.insert(snake, {d = -(i - 1) * spacing})
    end
end

local function updateSnake(dt)
    for i, segment in ipairs(snake) do
        if i == 1 then
            segment.d = segment.d + speed * dt
        else
            -- Follow the segment in front, hurrying to close any gap
            segment.d = math.min(
                segment.d + speed * 2 * dt,
                snake[i - 1].d - spacing
            )
        end
    end

    -- Segments that reach the end cost a life
    while snake[1] and snake[1].d >= pathLength do
        lives = lives - 1
        snake[1].dead = true
        table.remove(snake, 1)
    end
end

local function popSnakeSegment(segment)
    segment.dead = true

    for i = #snake, 1, -1 do
        if snake[i] == segment then
            table.remove(snake, i)
        end
    end
end

-- Drawn tail first so the head is on top
local function drawSnake()
    for i = #snake, 1, -1 do
        local segment = snake[i]

        if segment.d > 0 then
            local x, y = pointOnPath(segment.d)

            love.graphics.setColor(1, .3, .3)
            love.graphics.circle('fill', x, y, i == 1 and 16 or 13)

            if i == 1 then
                love.graphics.setColor(0, 0, 0)
                love.graphics.circle('fill', x - 5, y - 4, 3)
                love.graphics.circle('fill', x + 5, y - 4, 3)
            end
        end
    end
end

-- Is this spot on open green grass?
local function canPlace(x, y)
    if x < 14 or x > fieldWidth - 14 or y < 64 or y > 586 then
        return false
    end

    if distanceToPath(x, y) < 33 then
        return false
    end

    for _, tower in ipairs(towers) do
        if distance(x, y, tower.x, tower.y) < 30 then
            return false
        end
    end

    return true
end

local function placeTurret(x, y)
    table.insert(towers, {x = x, y = y, cooldown = 0, angle = 0})
    money = money - turret.cost
end

-- Turrets pick a target and shoot
local function updateTurrets(dt)
    for _, tower in ipairs(towers) do
        tower.cooldown = tower.cooldown - dt

        for _, segment in ipairs(snake) do
            local x, y = pointOnPath(segment.d)

            if segment.d > 0
            and distance(tower.x, tower.y, x, y) <= turret.range then
                -- Turn toward the target
                tower.angle = math.atan2(y - tower.y, x - tower.x)

                if tower.cooldown <= 0 then
                    table.insert(bullets, {
                        x = tower.x + math.cos(tower.angle) * 28,
						y = tower.y + math.sin(tower.angle) * 28,
                        target = segment,
                    })
                    tower.cooldown = turret.cooldown
                end

                break
            end
        end
    end
end

-- Bullets fly toward their target and pop it
local function updateBullets(dt)
    for i = #bullets, 1, -1 do
        local bullet = bullets[i]

        if bullet.target.dead then
            table.remove(bullets, i)
        else
            local x, y = pointOnPath(bullet.target.d)
            local gap = distance(bullet.x, bullet.y, x, y)
            local step = 400 * dt

            if gap <= step + 8 then
                popSnakeSegment(bullet.target)
                money = money + 2
                table.remove(bullets, i)
            else
                bullet.x = bullet.x + (x - bullet.x) / gap * step
                bullet.y = bullet.y + (y - bullet.y) / gap * step
            end
        end
    end
end

local function drawTurrets()
    for _, tower in ipairs(towers) do
        -- Round base
        love.graphics.setColor(.3, .3, .35)
        love.graphics.circle('fill', tower.x, tower.y, 18)

        -- Barrel, turned to face the target
        love.graphics.push()
        love.graphics.translate(tower.x, tower.y)
        love.graphics.rotate(tower.angle)
        love.graphics.setColor(.2, .4, .85)
        love.graphics.rectangle('fill', 0, -5, 28, 10)
        love.graphics.pop()

        -- Round top that covers where the barrel joins
        love.graphics.setColor(.25, .5, 1)
        love.graphics.circle('fill', tower.x, tower.y, 11)
    end
end

local function drawBullets()
    for bulletIndex, bullet in ipairs(bullets) do
        love.graphics.setColor(0, 1, 0)
        love.graphics.circle('fill', bullet.x, bullet.y, 5)
    end
end

-- Outline of the turret under the mouse, showing its range
local function drawTurretPreview()
    local mouseX, mouseY = love.mouse.getPosition()

    if mouseX < fieldWidth and (state == 'build' or state == 'wave') then
        if canPlace(mouseX, mouseY) and money >= turret.cost then
            love.graphics.setColor(1, 1, 1, .6)
        else
            love.graphics.setColor(1, 0, 0, .8)
        end
        love.graphics.circle('line', mouseX, mouseY, turret.range)
        love.graphics.rectangle('line', mouseX - 14, mouseY - 14, 28, 28)
    end
end


local function drawMenu()
    -- Top bar
    love.graphics.setColor(0, 0, 0)
    love.graphics.rectangle('fill', 0, 0, fieldWidth, 50)

    love.graphics.setColor(1, 1, 1)
    love.graphics.print(
        'Money: $' .. money .. '    Lives: ' .. lives ..
        '    Wave: ' .. wave .. ' / ' .. lastWave, 15, 12
    )

    local message = 'Click the grass: place turret    R: restart'
    if state == 'build' then
        message = message .. '    SPACE: start next wave'
    elseif state == 'lost' then
        message = 'GAME OVER - press R to play again'
    elseif state == 'won' then
        message = 'YOU WIN! - press R to play again'
    end
    love.graphics.print(message, 15, 32)

    -- Right-side turret panel
    love.graphics.setColor(.12, .12, .14)
    love.graphics.rectangle('fill', fieldWidth, 0, 800 - fieldWidth, 600)

    love.graphics.setColor(1, 1, 1)
    love.graphics.print('TURRET', fieldWidth + 10, 20)
    love.graphics.print('Cost: $' .. turret.cost, fieldWidth + 10, 50)
    love.graphics.print('Damage: ' .. turret.damage, fieldWidth + 10, 70)
    love.graphics.print('Range: ' .. turret.range, fieldWidth + 10, 90)
    love.graphics.print(
        'Speed: ' .. string.format('%.1f', 1 / turret.cooldown) .. '/sec',
        fieldWidth + 10, 110
    )
end

local function startWave()
    wave = wave + 1
    startSnake()
    bullets = {}
    state = 'wave'
end

local function reset()
    snake, towers, bullets = {}, {}, {}
    money = 150
    lives = 10
    wave = 0
    state = 'build'
end

local function checkWaveEnd()
    if lives <= 0 then
        lives = 0
        state = 'lost'
    elseif #snake == 0 then
        bullets = {}

        if wave >= lastWave then
            state = 'won'
        else
            money = money + 25
            state = 'build'
        end
    end
end

function love.load()
    pathLength = 0
    for i = 1, #path - 1 do
        pathLength = pathLength + distance(
            path[i][1], path[i][2], path[i + 1][1], path[i + 1][2]
        )
    end

    reset()
end

function love.update(dt)
    if state ~= 'wave' then
        return
    end

    updateSnake(dt)
    updateTurrets(dt)
    updateBullets(dt)
    checkWaveEnd()
end

function love.mousepressed(x, y, button)
    local playing = state == 'build' or state == 'wave'

    if button == 1 and playing and money >= turret.cost and canPlace(x, y) then
        placeTurret(x, y)
    end
end

function love.keypressed(key)
    if key == 'space' and state == 'build' then
        startWave()
    elseif key == 'r' then
        reset()
    end
end

function love.draw()
    drawBackground()
    drawTurrets()
    drawSnake()
    drawBullets()
    drawTurretPreview()
    drawMenu()
end
