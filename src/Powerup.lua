Powerup = Class{}

function Powerup:init(typeOfPowerup)
    self.active = false
    self.width = 16
    self.height = 16
    self.x = -100
    self.y = VIRTUAL_HEIGHT + 100

    self.dy = 200

    -- type 1 is + 1 ball
    -- type 2 is key of locked brick
    self.typeOfPowerup = typeOfPowerup
end

function Powerup:collides(paddle)
    -- check if Powerup hit paddle
    if self.x + self.width < paddle.x or self.x > paddle.x + paddle.width then
        return false
    end
    
    if self.y + self.height < paddle.y or self.y > paddle.y + paddle.height then
        return false
    end
    
    return true
end

function Powerup:update(dt)
    self.y = self.y + self.dy * dt
end

function Powerup:render()
    if self.active then
        love.graphics.draw(gTextures['main'], gFrames['powerups'][self.typeOfPowerup],
            self.x, self.y)
    end
end