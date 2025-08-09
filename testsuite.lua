-- run using: mywatch picotest
test("starlit", function(desc, it)
  desc('pico-8 api', function()
    it('should pget what it pset', function()
      pset(0, 0, 8)
      return pget(0, 0) == 8
    end)
  end)
  desc('lua lang', function()
    it("should loop sparse array", function()
      local arr = {}
      arr[10] = "y"
      arr[78] = "y"
      local cnt = 0
      -- i pairs won't do it
      for i, v in pairs(arr) do
        cnt = cnt + 1
      end
      return cnt == 2
    end)
  end)
  desc("tick.lua", function()
    it("should recur", function()
      local tickfx = tick.group()
      local myobj = { spr = 2 }
      local anim0 = tickfx:recur(function()
        myobj.spr = pingpong(myobj.spr - 2) + 2
      end, 4)
      assert(myobj.spr == 2)

      tickfx:update(1)
      assert(myobj.spr == 2)
      tickfx:update(1)
      assert(myobj.spr == 2)
      tickfx:update(1)
      assert(myobj.spr == 2)

      tickfx:update(1)
      assert(myobj.spr == 3)
      tickfx:update(1)
      assert(myobj.spr == 3)
      tickfx:update(1)
      assert(myobj.spr == 3)
      tickfx:update(1)
      assert(myobj.spr == 3)
      tickfx:update(1)
      assert(myobj.spr == 2)
      return myobj.spr == 2
    end)
  end)
  desc("flux.lua", function()
    it("should exist", function()
      local myobj = { x = 10 }
      local myflux = flux.to(myobj, 2, { x = 20 })
      return
          flux ~= nil,
          myflux ~= nil
    end)
    it("should destory once done", function()
      local myobj = { x = 10, y = 0 }
      local myflux = flux.to(myobj, 2, { x = 20 })
          :after(myobj, 1, { y = 1 })
      flux.update(2)
      flux.update(1)
      return
          myflux.stop ~= nil, -- kind of a leak lol
          myobj.x == 20,
          myobj.y == 1        -- after runs on the next tick not the same tick as the last tick.
    end)
    it('runs `after` even while stopped', function()
      -- step 1: create an object with some properties to update
      local myobj = { x = 10, y = 0 }

      -- step 2: invoke flux. it seems that in flux itself there is a "bug" for removing tweens which have child tweens. so be careful to use method chaining as below:
      -- local myflux = flux.to(myobj, 2, { x = 20 })
      --     :after(myobj, 1, { y = 1 }) -- bug!!
      local myflux = flux.to(myobj, 2, { x = 20 })
      local myflux2 = myflux:after(myobj, 1, { y = 1 })

      -- x increases from 10 to 15
      flux.update(1)

      -- stop the tween and remove
      -- either one of these will do the job:
      myflux:stop()
      -- flux.remove(myflux)

      -- call update a few times, nothing should update!! both tweens get removed!
      flux.update(1)
      flux.update(1)

      return
          myflux.stop ~= nil, -- local ref still here
          myobj.x < 20,
          myobj.y < 1
    end)
    noop = function() end
    it("doesn't remove the parent until child done", function()
      -- you cannot kill the tween in an oncomplete which comes before an after. because it won't work that way and potentially will error out.
      --[[
            guy.jump = flux.to(guy, 8, { y = topy })
                :onupdate(check_double_jump)
                :onupdate(kill_jump_on_ceiling)
                :after(guy, 4, { y = topy })
                :onupdate(check_double_jump)
                :onupdate(kill_jump_on_ceiling)
                :oncomplete(kill_jump_on_nodouble)
                :after(guy, 8, { y = topy - 8 })
                :after(guy, 4, { y = topy - 8 })
                :oncomplete(clean_up_guyjump)
      ]]
    end)
    it("has groups", function()
      local group = flux.group()
      myobj = { x = 0, y = 0 }
      local mytween0 = group:to(myobj, 2, { x = 2 })
      local mytween1 = group:to(myobj, 2, { y = 2 })
      -- this tween has no effect. flux runs the tweens from last to first and does not accumulate.
      local mytween2 = group:to(myobj, 2, { y = -2 })
      group:update(1)
      group:update(1)
      return
          myobj.x == 2,
          myobj.y == 2
    end)
    desc("new mget", function()
      -- BE SURE TO UPDATE TEST.P8
      it("should pass regression", function()
        local m = mget(0, 32)
        return mget(0, 0) == 254
        -- , mget(0, 32) == 152 -- brb
      end)
    end)
  end)
end)
