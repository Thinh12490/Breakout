--[[
    GD50
    Breakout Remake

    -- PlayState Class --

    Author: Colton Ogden
    cogden@cs50.harvard.edu

    Represents the state of the game in which we are actively playing;
    player should control the paddle, with the ball actively bouncing between
    the bricks, walls, and the paddle. If the ball goes below the paddle, then
    the player should lose one point of health and be taken either to the Game
    Over screen if at 0 health or the Serve screen otherwise.
]]

PlayState = Class{__includes = BaseState}

--[[
    We initialize what's in our PlayState via a state table that we pass between
    states as we go from playing to serving.
]]
function PlayState:enter(params)
    self.paddle = params.paddle
    self.bricks = params.bricks
    self.health = params.health
    self.score = params.score
    self.highScores = params.highScores
    self.ballPool = params.ballPool
    self.level = params.level

    self.powerups = {Powerup(1)}
    if checkLocked then
        table.insert(self.powerups, Powerup(2))
        self.timeToSpamKeyPowerup = math.random(5, 15)
    end

    self.recoverPoints = 5000

    -- give ball random starting velocity
    self.ballPool.inPlay[1].dx = math.random(-200, 200)
    self.ballPool.inPlay[1].dy = math.random(-50, -60)

    self.counterOfHitToSpamPowerup = 0

    self.countBall = 1
end

function PlayState:update(dt)
    if self.paused then
        if love.keyboard.wasPressed('space') then
            self.paused = false
            gSounds['pause']:play()
        else
            return
        end
    elseif love.keyboard.wasPressed('space') then
        self.paused = true
        gSounds['pause']:play()
        return
    end

    -- update positions based on velocity
    self.paddle:update(dt)

    for _, powerup in pairs(self.powerups) do
        if powerup.active then
            powerup:update(dt)      

            if powerup:collides(self.paddle) and powerup.typeOfPowerup == 1 then
                local newBall = self.ballPool:getBall()
        
                local randomVelocityX = math.random(300) - 200
                if randomVelocityX > -100 and randomVelocityX < 0 then
                    newBall.dx = randomVelocityX - 100
                else
                    newBall.dx = randomVelocityX + 100
                end
        
                newBall.dy = math.random(2) == 1 and math.random(-100, -70) or math.random(70, 100)
        
                newBall.x = math.random(VIRTUAL_WIDTH / 2 - 100, VIRTUAL_WIDTH / 2 + 100)
                newBall.y = math.random(VIRTUAL_HEIGHT / 2 - 50, VIRTUAL_HEIGHT / 2 + 20)
        
                self.countBall = self.countBall + 1
        
                powerup.active = false
            end

            if checkLocked then
                if powerup:collides(self.paddle) and powerup.typeOfPowerup == 2 then
                    gameState.checkKey = true

                    powerup.active = false
                end
            end
            
            if powerup.y > VIRTUAL_HEIGHT then
                powerup.active = false
            end
        end
    end

    for k, ball in ipairs(self.ballPool.inPlay) do
        ball:update(dt)

        if ball:collides(self.paddle) then
            -- raise ball above paddle in case it goes below it, then reverse dy
            ball.y = self.paddle.y - 8
            ball.dy = -ball.dy

            --
            -- tweak angle of bounce based on where it hits the paddle
            --

            -- if we hit the paddle on its left side while moving left...
            if ball.x < self.paddle.x + (self.paddle.width / 2) and self.paddle.dx < 0 then
                ball.dx = -50 + -(8 * (self.paddle.x + self.paddle.width / 2 - ball.x))
            
            -- else if we hit the paddle on its right side while moving right...
            elseif ball.x > self.paddle.x + (self.paddle.width / 2) and self.paddle.dx > 0 then
                ball.dx = 50 + (8 * math.abs(self.paddle.x + self.paddle.width / 2 - ball.x))
            end

            gSounds['paddle-hit']:play()
        end

        -- if ball goes below bounds, revert to serve state and decrease health
        if ball.y >= VIRTUAL_HEIGHT then
            self.ballPool:returnBall(ball)
            self.countBall = self.countBall - 1

            if self.countBall == 0 then
                self.health = self.health - 1
                gSounds['hurt']:play()

                if self.paddle.size > 1 then
                    self.paddle.size = self.paddle.size - 1
                    self.paddle.width = self.paddle.width - 32
                end

                if self.health == 0 then
                    gStateMachine:change('game-over', {
                        score = self.score,
                        highScores = self.highScores
                    })
                else
                    gStateMachine:change('serve', {
                        paddle = self.paddle,
                        bricks = self.bricks,
                        health = self.health,
                        score = self.score,
                        highScores = self.highScores,
                        level = self.level,
                        recoverPoints = self.recoverPoints
                    })
                end
            end           
        end

        -- detect collision across all bricks with the ball
        for k, brick in pairs(self.bricks) do

            -- only check collision if we're in play
            if brick.inPlay and ball:collides(brick) then
                self.counterOfHitToSpamPowerup = self.counterOfHitToSpamPowerup + 1

                -- add to score
                self.score = self.score + (brick.tier * 200 + brick.color * 25)
                if brick.color == 6 then
                    self.score = self.score + 1000 * self.level/10
                end

                -- trigger the brick's hit function, which removes it from play
                if brick.color == 6 then
                    if gameState.checkKey then
                        brick:hit()
                        gameState.checkKey = false
                    end
                else
                    brick:hit()
                end

                -- if we have enough points, recover a point of health
                if self.score > self.recoverPoints then
                    -- can't go above 3 health
                    self.health = math.min(3, self.health + 1)

                    -- multiply recover points by 2
                    self.recoverPoints = self.recoverPoints + math.min(100000, self.recoverPoints * 2)

                    -- play recover sound effect
                    gSounds['recover']:play()
                end

                -- go to our victory screen if there are no more bricks left
                if self:checkVictory() then
                    gSounds['victory']:play()

                    gStateMachine:change('victory', {
                        level = self.level,
                        paddle = self.paddle,
                        health = self.health,
                        score = self.score,
                        highScores = self.highScores,
                        ball = ball,
                        recoverPoints = self.recoverPoints
                    })
                end

                --
                -- collision code for bricks
                --
                -- we check to see if the opposite side of our velocity is outside of the brick;
                -- if it is, we trigger a collision on that side. else we're within the X + width of
                -- the brick and should check to see if the top or bottom edge is outside of the brick,
                -- colliding on the top or bottom accordingly 
                --

                -- left edge; only check if we're moving right, and offset the check by a couple of pixels
                -- so that flush corner hits register as Y flips, not X flips
                if ball.x + 2 < brick.x and ball.dx > 0 then
                    
                    -- flip x velocity and reset position outside of brick
                    ball.dx = -ball.dx
                    ball.x = brick.x - 8
                
                -- right edge; only check if we're moving left, , and offset the check by a couple of pixels
                -- so that flush corner hits register as Y flips, not X flips
                elseif ball.x + 6 > brick.x + brick.width and ball.dx < 0 then
                    
                    -- flip x velocity and reset position outside of brick
                    ball.dx = -ball.dx
                    ball.x = brick.x + 32
                
                -- top edge if no X collisions, always check
                elseif ball.y < brick.y then
                    
                    -- flip y velocity and reset position outside of brick
                    ball.dy = -ball.dy
                    ball.y = brick.y - 8
                
                -- bottom edge if no X collisions or top collision, last possibility
                else
                    
                    -- flip y velocity and reset position outside of brick
                    ball.dy = -ball.dy
                    ball.y = brick.y + 16
                end

                -- slightly scale the y velocity to speed up the game, capping at +- 150
                if math.abs(ball.dy) < 150 then
                    ball.dy = ball.dy * 1.02
                end

                -- only allow colliding with one brick, for corners
                break
            end
        end

        if self.counterOfHitToSpamPowerup > 0 then
            if not self.powerups[1].active then
                self.powerups[1].x = ball.x
                self.powerups[1].y = ball.y - 20

                self.powerups[1].active = true

                self.counterOfHitToSpamPowerup = 0
            end
        end

        if checkLocked then
            if self.timeToSpamKeyPowerup > 0 then
                self.timeToSpamKeyPowerup = self.timeToSpamKeyPowerup - dt
                if self.timeToSpamKeyPowerup <= 0 then
                    if not self.powerups[2].active then 
                        self.powerups[2].x = math.random(50, VIRTUAL_WIDTH - 50 - self.powerups[2].width)
                        self.powerups[2].y = math.random(16, 16 * 2.5)

                        self.powerups[2].active = true
                    end

                    self.timeToSpamKeyPowerup = math.random(20, 30)
                end
            end
        end
    end  

    if self.paddle.size < 4 then
        if self.score / (7 * self.level) > self.paddle.size * 100 * self.level then
            self.paddle.size = self.paddle.size + 1
            self.paddle.width = self.paddle.width + 32
        end
    end

    -- for rendering particle systems
    for k, brick in pairs(self.bricks) do
        brick:update(dt)
    end

    if love.keyboard.wasPressed('escape') then
        love.event.quit()
    end
end

function PlayState:render()
    -- render bricks
    for k, brick in pairs(self.bricks) do
        brick:render()
    end

    -- render all particle systems
    for k, brick in pairs(self.bricks) do
        brick:renderParticles()
    end

    self.paddle:render()
    for k, ball in ipairs(self.ballPool.inPlay) do
        ball:render()
    end

    renderScore(self.score)
    renderHealth(self.health)

    for _, powerup in pairs(self.powerups) do
        powerup:render()
    end

    -- pause text, if paused
    if self.paused then
        love.graphics.setFont(gFonts['large'])
        love.graphics.printf("PAUSED", 0, VIRTUAL_HEIGHT / 2 - 16, VIRTUAL_WIDTH, 'center')
    end
end

function PlayState:checkVictory()
    for k, brick in pairs(self.bricks) do
        if brick.inPlay then
            return false
        end 
    end

    return true
end