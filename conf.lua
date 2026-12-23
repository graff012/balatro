function love.conf(t)
    t.identity = "balatro_lua"
    t.version = "11.5"
    t.console = false

    t.window.title = "BALATRO"
    t.window.icon = nil
    t.window.width = 1920
    t.window.height = 1080
    t.window.minwidth = 960
    t.window.minheight = 540
    t.window.resizable = true
    t.window.vsync = 1
    t.window.msaa = 4
    t.window.highdpi = true
    t.window.usedpiscale = true
    t.window.fullscreen = false
end
