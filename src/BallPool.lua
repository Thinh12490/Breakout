BallPool = Class{}

function BallPool:init(size)
    self.available = CircularLinkedList()
    self.inPlay = {Ball()}

    for i = 1, size do
        local ball = Ball()
        ball.skin = math.random(7)
        self.available:enqueue(ball)
    end
end

function BallPool:getBall()
    local ball
    if not self.available:isEmpty() then
        ball = self.available:dequeue()
    else
        ball = Ball(math.random(7))
    end
    table.insert(self.inPlay, ball)
    return ball
end

function BallPool:returnBall(ball)
    for i, b in ipairs(self.inPlay) do
        if b == ball then
            table.remove(self.inPlay, i)
            break
        end
    end
    self.available:enqueue(ball)
end