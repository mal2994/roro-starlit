---@diagnostic disable: lowercase-global
timer = {}
timer.__index = timer
function timer:new()
    if self == timer then self = {} end
    local o = setmetatable({}, timer)
    add(self, o)
    return o
end

function timer:add(start, finish, inc, ftable)
    local o = new_timer(start, finish, inc, ftable)
    add(self, o)
    return o
end

function timer:update()
    for i, v in ipairs(self) do
        if not v.t then
            self[i] = nil
            deli(self, i)
        else
            v:update()
        end
    end
end

function new_timer(start, finish, inc, ftable)
    assert(inc, "provide all params.")
    return {
        t = start,
        cache = nil, -- like this you could keep return values from ftable functions. you could also keep a self.obj reference to pass to ftable functions.
        update = function(self)
            if self.t then
                -- look up and execute functions
                -- has a guard for .t in case we are stopping the timer externally somewhere.
                if ftable and ftable[self.t]
                    and self.t <= finish
                then
                    self.cache = ftable[self.t]()
                end
                -- mark self as "destroy" and exit
                -- a manager will have to destroy
                if self.t >= finish then
                    self.t = nil
                    return
                end
                -- post-increment
                self.t = self.t + inc
            end
        end,
        stop = function(self)
            self.t = finish + 1
        end
    }
end
