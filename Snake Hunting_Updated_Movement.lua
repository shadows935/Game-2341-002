-- Snake Hunting
-- by: Carlos Flores
-- date: 12-7-2026
-- You are a ship hunting snakes.
-- A/D or Left/Right: turn   W or Up: thrust   Space: shoot   Enter: restart after game over
-- Shooting the snakes cause the snakes to split just like in the asteroids game.
-- Made from the snake tutorial and Aestroids tutorial with my own flare.

function love.load()
    -- The area is a grid of square cells (this is what the snakes move on).
    cellSize = 40
    gridXCount = 20
    gridYCount = 15
    arenaWidth = gridXCount * cellSize
    arenaHeight = gridYCount * cellSize

    -- The ship is a circle that can move anywhere on the map, and has a radius for collision detection against the snakes.
    shipRadius = 18

    -- How long the ship can fire bullets, the size of them, and how fast they move.
    bulletTimerLimit = 0.35
    bulletRadius = 5
    bulletSpeed = 500

    -- For each snake this contains a list of each segements location, and the direction the head moves in.
    dirVectors = {
        right = {1, 0},
        left = {-1, 0},
        down = {0, 1},
        up = {0, -1},
    }

    -- to make sure the snake doesn't turn on itself
    oppositeDirection = {
        right = 'left',
        left = 'right',
        down = 'up',
        up = 'down',
    }

    -- The order of of directions for the snake to try to go in. This is used for the movement of the snake.
    directionNames = {'right', 'left', 'down', 'up'}

     -- Returns true if two circles overlap. Used for bullet hits and for
     -- the ship touching a snake. Comparing squared distances avoids a
     -- slow square root.
    function areCirclesIntersecting(aX, aY, aRadius, bX, bY, bRadius)
        return (aX - bX)^2 + (aY - bY)^2 <= (aRadius + bRadius)^2
    end

    -- Returns how many cells apart two grid cells are, taking the
    -- wrap-around edges into account (the shortest way, even if that
    -- means going off one side and coming back on the other).
    function wrappedGridDistance(aX, aY, bX, bY)
        local dx = math.abs(aX - bX)
        local dy = math.abs(aY - bY)
        dx = math.min(dx, gridXCount - dx)
        dy = math.min(dy, gridYCount - dy)
        return dx + dy
    end

    -- Works out which way a snake is facing from its first two segments.
    -- Used for the back half of a snake after it gets cut in two.
    function directionFromSegments(segments)
        -- A single segment has no facing, so pick a random direction.
        if #segments < 2 then
            return directionNames[love.math.random(#directionNames)]
        end

        -- The difference between the head and the segment behind it.
        local dx = segments[1].x - segments[2].x
        local dy = segments[1].y - segments[2].y

        -- If the two segments are on opposite edges of the screen, the
        -- snake just wrapped around, so flip the sign to the real direction.
        if dx > 1 then dx = -1 elseif dx < -1 then dx = 1 end
        if dy > 1 then dy = -1 elseif dy < -1 then dy = 1 end

        -- Find the direction name that matches that movement.
        for name, vector in pairs(dirVectors) do
            if vector[1] == dx and vector[2] == dy then
                return name
            end
        end

        return 'right'
    end

    -- Creates the snakes for the current wave. Later waves have more
    -- snakes, and they start out longer.
    function spawnSnakes()
        snakes = {}

        local length = math.min(3 + wave, 8)

        for i = 1, 1 + wave do
            local segments
            local ok = false

            -- Keep picking random spots until the snake is far enough away
            -- from the ship, so you never spawn right next to one.
            while not ok do
                local headX = love.math.random(gridXCount)
                local headY = love.math.random(gridYCount)

                segments = {}
                ok = true

                -- Build the snake in a straight line, with its body trailing
                -- off to the left of the head.
                for segmentIndex = 0, length - 1 do
                    local x = ((headX - segmentIndex - 1) % gridXCount) + 1
                    table.insert(segments, {x = x, y = headY})

                    -- Makes sure that the snake is not spawned too close to the ship causing you to be spawned killed.
                    if areCirclesIntersecting(
                        shipX, shipY, 150,
                        (x - 0.5) * cellSize, (headY - 0.5) * cellSize, 0
                    ) then
                        ok = false
                    end
                end
            end

            table.insert(snakes, {
                segments = segments,   -- list of {x, y} cells, head first
                direction = 'right',   -- which way the head is moving
                growthCounter = 0,     -- counts steps until the next growth
            })
        end
    end

    -- Called when a bullet hits a snake. Removes the hit segment and
    -- splits the snake into a front half and a back half, a bit like
    -- an asteroid breaking into two smaller asteroids.
    function splitSnake(snakeIndex, segmentIndex)
        local snake = snakes[snakeIndex]
        local segments = snake.segments

        -- Front half: everything between the head and the hit segment.
        local front = {}
        for i = 1, segmentIndex - 1 do
            table.insert(front, segments[i])
        end

        -- Back half: everything after the hit segment. It is added in
        -- reverse so the old tail becomes the new head, which makes the
        -- back half turn around and head the other way.
        local back = {}
        for i = #segments, segmentIndex + 1, -1 do
            table.insert(back, segments[i])
        end

        -- Remove the original snake, then add whichever halves still exist.
        table.remove(snakes, snakeIndex)

        if #front > 0 then
            table.insert(snakes, {
                segments = front,
                direction = snake.direction,
                growthCounter = 0,
            })
        end

        if #back > 0 then
            table.insert(snakes, {
                segments = back,
                direction = directionFromSegments(back),
                growthCounter = 0,
            })
        end
    end

    -- Moves one snake forward by one grid cell. This is where the snake
    -- decides where to go.
    function moveSnake(snake)
        local segments = snake.segments
        local head = segments[1]

        -- Step 1: work out which directions are safe. A snake can't turn
        -- straight back, and shouldn't run into its own body.
        local candidates = {}
        for _, name in ipairs(directionNames) do
            if name ~= oppositeDirection[snake.direction] then
                local vector = dirVectors[name]

                -- The cell this move would put the head in (wrapping
                -- around the edges of the grid).
                local nextX = ((head.x - 1 + vector[1]) % gridXCount) + 1
                local nextY = ((head.y - 1 + vector[2]) % gridYCount) + 1

                -- The tail is ignored because it moves out of the way.
                local safe = true
                for segmentIndex, segment in ipairs(segments) do
                    if segmentIndex ~= #segments
                    and segment.x == nextX and segment.y == nextY then
                        safe = false
                    end
                end

                if safe then
                    table.insert(candidates, {
                        name = name, x = nextX, y = nextY,
                    })
                end
            end
        end

        -- If the snake is boxed in with no safe move, just keep going.
        if #candidates == 0 then
            local vector = dirVectors[snake.direction]
            candidates = {{
                name = snake.direction,
                x = ((head.x - 1 + vector[1]) % gridXCount) + 1,
                y = ((head.y - 1 + vector[2]) % gridYCount) + 1,
            }}
        end

        -- Step 2: choose one of the safe moves.
        local choice

        if love.math.random() < 0.6 then
            -- 60% of the time, hunt the ship: pick the move that ends up
            -- closest to the cell the ship is currently in.
            local shipCellX = math.floor(shipX / cellSize) + 1
            local shipCellY = math.floor(shipY / cellSize) + 1
            local bestDistance = math.huge

            for _, candidate in ipairs(candidates) do
                local distance = wrappedGridDistance(
                    candidate.x, candidate.y, shipCellX, shipCellY
                )
                if distance < bestDistance then
                    bestDistance = distance
                    choice = candidate
                end
            end
        else
            -- The other 40% of the time, wander randomly so the snakes
            -- aren't perfectly predictable.
            choice = candidates[love.math.random(#candidates)]
        end

        -- Step 3: move. Add a new head in the chosen cell...
        snake.direction = choice.name
        table.insert(segments, 1, {x = choice.x, y = choice.y})

        -- ...and drop the tail so the length stays the same. Every 15
        -- steps the tail is kept instead, which makes the snake grow by one.
        snake.growthCounter = snake.growthCounter + 1
        if snake.growthCounter >= 15 then
            snake.growthCounter = 0
        else
            table.remove(segments)
        end
    end

    -- Puts the whole game back to its starting state. Used when the game
    -- first starts and whenever you restart after a game over.
    function reset()
        -- The ship starts in the middle of the arena, not moving.
        shipX = arenaWidth / 2
        shipY = arenaHeight / 2
        shipAngle = 0
        shipSpeedX = 0
        shipSpeedY = 0
        shipAlive = true

        -- No bullets yet. Starting the timer full means you can fire right away.
        bullets = {}
        bulletTimer = bulletTimerLimit

        score = 0
        wave = 1

        -- Counts up to decide when the snakes take their next step.
        snakeTimer = 0

        spawnSnakes()
    end

    reset()
end

-- love.update runs every frame. dt is the time (in seconds) since the
-- last frame, so movement stays the same speed on any computer.
function love.update(dt)
    -- Once you're dead, freeze everything and wait for a restart.
    if not shipAlive then
        return
    end

    ----------------------------------------------------------------
    -- Ship: turning and thrusting
    ----------------------------------------------------------------
    local turnSpeed = 5

    if love.keyboard.isDown('right') or love.keyboard.isDown('d') then
        shipAngle = shipAngle + turnSpeed * dt
    end

    if love.keyboard.isDown('left') or love.keyboard.isDown('a') then
        shipAngle = shipAngle - turnSpeed * dt
    end

    -- Keep the angle between 0 and a full circle.
    shipAngle = shipAngle % (2 * math.pi)

    -- Thrusting adds speed in the direction the ship is facing.
    if love.keyboard.isDown('up') or love.keyboard.isDown('w') then
        local shipSpeed = 250
        shipSpeedX = shipSpeedX + math.cos(shipAngle) * shipSpeed * dt
        shipSpeedY = shipSpeedY + math.sin(shipAngle) * shipSpeed * dt
    end

    -- Drag slowly slows the ship down when you let go of thrust, so it
    -- doesn't drift forever and is easier to stop and line up shots.
    local drag = 1.5
    local dragFactor = math.max(0, 1 - drag * dt)
    shipSpeedX = shipSpeedX * dragFactor
    shipSpeedY = shipSpeedY * dragFactor

    -- Cap the top speed so the ship can't get out of control.
    local maxShipSpeed = 220
    local currentSpeed = math.sqrt(shipSpeedX^2 + shipSpeedY^2)
    if currentSpeed > maxShipSpeed then
        shipSpeedX = shipSpeedX / currentSpeed * maxShipSpeed
        shipSpeedY = shipSpeedY / currentSpeed * maxShipSpeed
    end

    -- Move the ship. The % makes it wrap around to the other side when it
    -- leaves the screen.
    shipX = (shipX + shipSpeedX * dt) % arenaWidth
    shipY = (shipY + shipSpeedY * dt) % arenaHeight

    ----------------------------------------------------------------
    -- Bullets: firing, moving, and hitting snakes
    ----------------------------------------------------------------
    bulletTimer = bulletTimer + dt

    -- Fire a bullet from the nose of the ship if space is held down
    -- and enough time has passed since the last shot.
    if love.keyboard.isDown('space') and bulletTimer >= bulletTimerLimit then
        bulletTimer = 0

        table.insert(bullets, {
            x = shipX + math.cos(shipAngle) * shipRadius,
            y = shipY + math.sin(shipAngle) * shipRadius,
            angle = shipAngle,
            timeLeft = 1.5,   -- how many seconds until the bullet disappears
        })
    end

    -- Loop backwards so removing a bullet doesn't skip the next one.
    for bulletIndex = #bullets, 1, -1 do
        local bullet = bullets[bulletIndex]

        bullet.timeLeft = bullet.timeLeft - dt
        if bullet.timeLeft <= 0 then
            -- The bullet has expired.
            table.remove(bullets, bulletIndex)
        else
            -- Move the bullet forward, wrapping around the screen edges.
            bullet.x = (bullet.x + math.cos(bullet.angle) * bulletSpeed * dt)
                % arenaWidth
            bullet.y = (bullet.y + math.sin(bullet.angle) * bulletSpeed * dt)
                % arenaHeight

            -- Check every segment of every snake to see if it was hit.
            local hit = false

            for snakeIndex = #snakes, 1, -1 do
                local snake = snakes[snakeIndex]

                for segmentIndex, segment in ipairs(snake.segments) do
                    if areCirclesIntersecting(
                        bullet.x, bullet.y, bulletRadius,
                        (segment.x - 0.5) * cellSize,
                        (segment.y - 0.5) * cellSize,
                        cellSize / 2 - 2
                    ) then
                        -- Hit! The bullet is used up, the snake is cut in
                        -- two at that segment, and you score points.
                        table.remove(bullets, bulletIndex)
                        splitSnake(snakeIndex, segmentIndex)
                        score = score + 10
                        hit = true
                        break
                    end
                end

                -- A bullet can only hit once, so stop searching.
                if hit then
                    break
                end
            end
        end
    end

    ----------------------------------------------------------------
    -- Snakes: moving one grid cell at a time
    ----------------------------------------------------------------
    snakeTimer = snakeTimer + dt

    -- Seconds per snake step (bigger = slower). The snakes start slower and
    -- speed up a little each wave, but never faster than 0.18 seconds per step.
    local snakeStepTime = math.max(0.18, 0.4 - 0.015 * wave)

    if snakeTimer >= snakeStepTime then
        snakeTimer = 0

        -- All the snakes take their step at the same time.
        for snakeIndex, snake in ipairs(snakes) do
            moveSnake(snake)
        end
    end

    ----------------------------------------------------------------
    -- Ship vs snakes: touching any segment ends the game
    ----------------------------------------------------------------
    for snakeIndex, snake in ipairs(snakes) do
        for segmentIndex, segment in ipairs(snake.segments) do
            if areCirclesIntersecting(
                shipX, shipY, shipRadius,
                (segment.x - 0.5) * cellSize,
                (segment.y - 0.5) * cellSize,
                cellSize / 2 - 2
            ) then
                shipAlive = false
            end
        end
    end

    ----------------------------------------------------------------
    -- Next wave: when every snake is gone, you get a bonus and a
    -- new, tougher wave begins
    ----------------------------------------------------------------
    if #snakes == 0 then
        wave = wave + 1
        score = score + 50
        spawnSnakes()
    end
end

-- love.keypressed runs once each time a key is pressed down (not while it's
-- held). Here it's only used to restart after a game over.
function love.keypressed(key)
    if not shipAlive and key == 'return' then
        reset()
    end
end

-- love.draw runs every frame and draws everything on screen. Things drawn
-- later appear on top of things drawn earlier.
function love.draw()
    love.graphics.origin()

    -- The grey arena background.
    love.graphics.setColor(.28, .28, .28)
    love.graphics.rectangle('fill', 0, 0, arenaWidth, arenaHeight)

    -- Snakes: each segment is a square filling its grid cell (minus 1 pixel
    -- so you can see the gaps between segments).
    for snakeIndex, snake in ipairs(snakes) do
        for segmentIndex, segment in ipairs(snake.segments) do
            if segmentIndex == 1 then
                -- The head is red so you can tell which way the snake is going.
                love.graphics.setColor(1, .3, .3)
            else
                love.graphics.setColor(.6, 1, .32)
            end

            love.graphics.rectangle(
                'fill',
                (segment.x - 1) * cellSize,
                (segment.y - 1) * cellSize,
                cellSize - 1,
                cellSize - 1
            )
        end
    end

    -- Ship and bullets. They are drawn 9 times, shifted one screen left,
    -- right, up and down, so that when something is halfway off one edge
    -- you can see the other half coming in on the opposite side.
    for y = -1, 1 do
        for x = -1, 1 do
            love.graphics.origin()
            love.graphics.translate(x * arenaWidth, y * arenaHeight)

            if shipAlive then
                -- The ship body.
                love.graphics.setColor(0, 0, 1)
                love.graphics.circle('fill', shipX, shipY, shipRadius)

                -- A small cyan dot on the nose shows which way it's facing.
                local shipCircleDistance = 12
                love.graphics.setColor(0, 1, 1)
                love.graphics.circle(
                    'fill',
                    shipX + math.cos(shipAngle) * shipCircleDistance,
                    shipY + math.sin(shipAngle) * shipCircleDistance,
                    5
                )
            end

            for bulletIndex, bullet in ipairs(bullets) do
                love.graphics.setColor(1, 1, 0)
                love.graphics.circle('fill', bullet.x, bullet.y, bulletRadius)
            end
        end
    end

    -- The score and wave counter in the top-left corner.
    love.graphics.origin()
    love.graphics.setColor(1, 1, 1)
    love.graphics.print('Score: ' .. score .. '   Wave: ' .. wave, 10, 10)

    -- The game over banner, drawn on top of everything else.
    if not shipAlive then
        love.graphics.setColor(0, 0, 0, .7)
        love.graphics.rectangle('fill', 0, arenaHeight / 2 - 60, arenaWidth, 120)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf('GAME OVER', 0, arenaHeight / 2 - 40, arenaWidth, 'center')
        love.graphics.printf('Score: ' .. score, 0, arenaHeight / 2 - 15, arenaWidth, 'center')
        love.graphics.printf('Press Enter to play again', 0, arenaHeight / 2 + 10, arenaWidth, 'center')
    end
end
