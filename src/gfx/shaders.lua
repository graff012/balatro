local Shaders = {}

local math_min = math.min
local math_max = math.max
local math_sin = math.sin
local math_cos = math.cos
local math_exp = math.exp

local PALETTES = {
    menu = {
        c1 = { 0.87, 0.27, 0.23 },
        c2 = { 0.00, 0.42, 0.71 },
        c3 = { 0.09, 0.14, 0.15 },
        spin = 0.52,
        contrast = 3.2,
    },
    blind = {
        c1 = { 0.16, 0.49, 0.36 },
        c2 = { 0.09, 0.29, 0.26 },
        c3 = { 0.05, 0.13, 0.11 },
        spin = 0.28,
        contrast = 2.6,
    },
    boss = {
        c1 = { 0.62, 0.15, 0.34 },
        c2 = { 0.22, 0.11, 0.36 },
        c3 = { 0.07, 0.04, 0.12 },
        spin = 0.44,
        contrast = 3.5,
    },
    shop = {
        c1 = { 0.19, 0.43, 0.37 },
        c2 = { 0.55, 0.31, 0.14 },
        c3 = { 0.08, 0.12, 0.15 },
        spin = 0.24,
        contrast = 2.7,
    },
    pack = {
        c1 = { 0.27, 0.18, 0.52 },
        c2 = { 0.09, 0.33, 0.52 },
        c3 = { 0.05, 0.05, 0.13 },
        spin = 0.36,
        contrast = 3.1,
    },
    victory = {
        c1 = { 0.86, 0.62, 0.12 },
        c2 = { 0.12, 0.52, 0.37 },
        c3 = { 0.07, 0.16, 0.13 },
        spin = 0.42,
        contrast = 3.0,
    },
    gameover = {
        c1 = { 0.36, 0.16, 0.20 },
        c2 = { 0.14, 0.17, 0.23 },
        c3 = { 0.05, 0.06, 0.08 },
        spin = 0.14,
        contrast = 2.2,
    },
}

local SWIRL_CODE = [[
extern float u_time;
extern vec3 u_color1;
extern vec3 u_color2;
extern vec3 u_color3;
extern float u_spin_speed;
extern float u_contrast;
extern vec2 u_resolution;

vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
    vec2 res = max(u_resolution, vec2(1.0));
    float pixel_filter = 520.0;
    float pixel_size = length(res) / pixel_filter;

    vec2 uv = (floor(screen_coords / max(pixel_size, 1.0)) * max(pixel_size, 1.0) - 0.5 * res) / length(res);
    float uv_len = length(uv);

    float speed = (u_spin_speed * 0.65) + 0.05;
    float new_pixel_angle = atan(uv.y, uv.x) + speed * u_time - 2.6 * uv_len;
    vec2 mid = vec2(0.0);
    uv = vec2(uv_len * cos(new_pixel_angle) + mid.x, uv_len * sin(new_pixel_angle) + mid.y);

    uv *= 26.0;
    float swirl_time = u_time * 0.45 + 1.5;
    vec2 uv2 = vec2(uv.x + uv.y);

    for (int i = 0; i < 5; i++) {
        uv2 += sin(max(uv.x, uv.y)) + uv;
        uv += 0.5 * vec2(
            cos(5.1123314 + 0.353 * uv2.y + swirl_time * 0.131121),
            sin(uv2.x - 0.113 * swirl_time)
        );
        uv -= 1.0 * cos(uv.x + uv.y) - 1.0 * sin(uv.x * 0.711 - uv.y);
    }

    float contrast_mod = 0.25 * u_contrast + 0.5 * 0.3 + 1.2;
    float paint_res = min(2.0, max(0.0, length(uv) * 0.035 * contrast_mod));
    float c1p = max(0.0, 1.0 - contrast_mod * abs(1.0 - paint_res));
    float c2p = max(0.0, 1.0 - contrast_mod * abs(paint_res));
    float c3p = 1.0 - min(1.0, c1p + c2p);

    float ligth = (0.3 * 0.08 + 0.1) * max(0.0, c1p * 5.0 - 4.0) + 0.05 * max(0.0, c2p * 5.0 - 4.0);
    vec3 col = (0.3 / u_contrast) * u_color1
             + (1.0 - 0.3 / u_contrast) * (u_color1 * c1p + u_color2 * c2p + u_color3 * c3p)
             + vec3(ligth);

    // Gentle radial vignette to keep cards popping crisply in center
    float vig = 1.0 - smoothstep(0.32, 0.78, uv_len);
    col *= mix(0.68, 1.06, vig);

    return vec4(clamp(col, 0.0, 1.0), 1.0) * color;
}
]]

local CRT_CODE = [[
extern float u_time;
extern vec2 u_resolution;
extern float u_intensity;

vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
    vec2 uv = texture_coords;
    float amt = clamp(u_intensity, 0.0, 1.0);

    // Subtle barrel curvature
    vec2 centered = uv - 0.5;
    float dist2 = dot(centered, centered);
    vec2 warped = uv + centered * dist2 * (0.045 * amt);

    if (warped.x < 0.0 || warped.x > 1.0 || warped.y < 0.0 || warped.y > 1.0) {
        return vec4(0.0, 0.0, 0.0, 1.0);
    }

    // Faint RGB phosphor fringe
    float chroma = (0.0012 + dist2 * 0.0022) * amt;
    float r = Texel(texture, warped + vec2(chroma, 0.0)).r;
    float g = Texel(texture, warped).g;
    float b = Texel(texture, warped - vec2(chroma, 0.0)).b;
    vec3 col = vec3(r, g, b);

    // Subtle soft bloom from neighboring pixels
    vec2 texel = 1.0 / max(u_resolution, vec2(1.0));
    vec3 blur = (
        Texel(texture, warped + vec2(texel.x, 0.0)).rgb +
        Texel(texture, warped - vec2(texel.x, 0.0)).rgb +
        Texel(texture, warped + vec2(0.0, texel.y)).rgb +
        Texel(texture, warped - vec2(0.0, texel.y)).rgb
    ) * 0.25;
    col = mix(col, max(col, blur * 1.06), 0.35 * amt);

    // Scanlines
    float scan = sin(warped.y * max(u_resolution.y, 240.0) * 3.14159265);
    col *= 1.0 - (0.065 * amt) * (0.5 + 0.5 * scan);

    // Moving gentle refresh shimmer
    float roll = 0.5 + 0.5 * sin(warped.y * 8.0 - u_time * 1.8);
    col += vec3(0.012 * amt * roll);

    // Vignette
    float vig = 1.0 - smoothstep(0.28, 0.82, length(centered * vec2(1.0, 1.08)));
    col *= mix(1.0 - 0.26 * amt, 1.03, vig);

    return vec4(clamp(col, 0.0, 1.0), 1.0) * color;
}
]]

local EDITION_CODE = [[
extern float u_time;
extern float u_edition;
extern float u_tilt;
extern float u_alpha;

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
    vec2 uv = texture_coords;
    float baseAlpha = Texel(texture, uv).a * color.a * u_alpha;
    float diag = uv.x * 0.85 + uv.y * 0.65;
    float tilt = u_tilt * 0.65;

    if (u_edition < 1.5) {
        // 1: Foil - liquid silver-cyan metallic specular sweep
        float sweep = 0.5 + 0.5 * sin(diag * 7.5 + u_time * 1.9 + tilt * 3.0);
        float glint = pow(sweep, 4.0);
        float fine = 0.5 + 0.5 * sin((uv.x - uv.y * 0.8) * 18.0 - u_time * 1.2 + tilt * 5.0);
        vec3 foilCol = mix(vec3(0.55, 0.78, 0.96), vec3(0.96, 0.99, 1.0), glint);
        foilCol += vec3(0.18, 0.28, 0.42) * fine * 0.45;
        float a = baseAlpha * (0.20 + 0.34 * glint + 0.08 * fine);
        return vec4(foilCol, a);
    } else if (u_edition < 2.5) {
        // 2: Holographic - diagonal prism scanlines & vibrant blue-magenta shimmer
        float band = fract(diag * 1.8 + u_time * 0.22 + tilt * 0.5);
        float hue = 0.52 + 0.38 * sin(band * 6.2831853 + uv.y * 2.0);
        vec3 holo = hsv2rgb(vec3(hue, 0.78, 1.0));
        float scan = 0.65 + 0.35 * sin(uv.y * 92.0 + u_time * 3.0);
        float flash = pow(0.5 + 0.5 * sin(diag * 10.0 - u_time * 2.6 + tilt * 4.0), 3.0);
        holo = mix(holo, vec3(1.0, 0.95, 1.0), flash * 0.42);
        float a = baseAlpha * (0.22 + 0.24 * flash) * scan;
        return vec4(holo, a);
    } else {
        // 3: Polychrome - vibrant swirling rainbow sheen
        vec2 c = uv - 0.5;
        float swirl = atan(c.y, c.x) * 0.16 + length(c) * 1.35;
        float hue = fract(diag * 0.95 + swirl * 0.55 + u_time * 0.28 + tilt * 0.45);
        vec3 poly = hsv2rgb(vec3(hue, 0.88, 1.0));
        float pearl = pow(0.5 + 0.5 * sin((uv.x * 5.0 - uv.y * 4.0) + u_time * 2.4 + tilt * 4.5), 3.0);
        poly = mix(poly, vec3(1.0, 0.98, 0.95), pearl * 0.45);
        float rim = smoothstep(0.32, 0.56, max(abs(c.x), abs(c.y)));
        float a = baseAlpha * (0.28 + 0.26 * pearl + 0.18 * rim);
        return vec4(poly, a);
    }
}
]]

local FLAME_CODE = [[
extern float u_time;
extern float u_intensity;
extern vec3 u_color_inner;
extern vec3 u_color_outer;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
    // Pixelated retro Balatro flame grid
    vec2 uv = floor(texture_coords * vec2(32.0, 20.0)) / vec2(32.0, 20.0);
    float inten = clamp(u_intensity, 0.0, 2.0);
    float t = u_time * 5.2;

    float y = 1.0 - uv.y; // 0 bottom, 1 top
    float centerDist = abs(uv.x - 0.5) * 2.0;

    float n = noise(vec2(uv.x * 7.0, y * 4.5 - t)) * 0.65
            + noise(vec2(uv.x * 13.0 + 3.1, y * 8.0 - t * 1.4)) * 0.35;

    float shape = (1.0 - centerDist * 0.72) * (1.15 - y * 1.12);
    float flame = (shape + n * 0.55) * (0.65 + 0.55 * inten) - y * 0.48;

    float outerMask = step(0.28, flame);
    float innerMask = step(0.62, flame);
    float coreMask = step(0.92, flame);

    vec3 col = mix(u_color_outer, u_color_inner, innerMask);
    col = mix(col, vec3(1.0, 0.96, 0.72), coreMask * 0.85);

    float alpha = outerMask * clamp(inten, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, y));
    return vec4(col, alpha) * color;
}
]]

local function copyVec3(v)
    return { v[1], v[2], v[3] }
end

local function compileShader(name, code)
    if not (love and love.graphics and love.graphics.newShader) then
        return nil
    end
    local ok, sh = pcall(love.graphics.newShader, code)
    if ok and sh then
        return sh
    end
    if print then
        print("[Shaders] Warning: failed to compile '" .. name .. "' shader: " .. tostring(sh))
    end
    return nil
end

local function sendSafe(shader, name, ...)
    if not shader then
        return
    end
    if shader.hasUniform and not shader:hasUniform(name) then
        return
    end
    pcall(shader.send, shader, name, ...)
end

Shaders.time = 0
Shaders.mode = "menu"
Shaders.initialized = false
Shaders.swirl = nil
Shaders.crt = nil
Shaders.edition = nil
Shaders.flame = nil
Shaders.whitePixel = nil

local cur = {
    c1 = copyVec3(PALETTES.menu.c1),
    c2 = copyVec3(PALETTES.menu.c2),
    c3 = copyVec3(PALETTES.menu.c3),
    spin = PALETTES.menu.spin,
    contrast = PALETTES.menu.contrast,
}
local tgt = PALETTES.menu

function Shaders.init()
    if Shaders.initialized then
        return
    end
    Shaders.initialized = true

    Shaders.swirl = compileShader("swirl", SWIRL_CODE)
    Shaders.crt = compileShader("crt", CRT_CODE)
    Shaders.edition = compileShader("edition", EDITION_CODE)
    Shaders.flame = compileShader("flame", FLAME_CODE)

    if love and love.image and love.graphics and love.image.newImageData and love.graphics.newImage then
        local ok, img = pcall(function()
            local data = love.image.newImageData(1, 1)
            data:setPixel(0, 0, 1, 1, 1, 1)
            local image = love.graphics.newImage(data)
            image:setFilter("linear", "linear")
            return image
        end)
        if ok and img then
            Shaders.whitePixel = img
        end
    end

    Shaders.setPalette(Shaders.mode or "menu")
end

function Shaders.isSupported()
    return Shaders.swirl ~= nil
end

function Shaders.setPalette(mode)
    local p = PALETTES[mode] or PALETTES.menu
    Shaders.mode = PALETTES[mode] and mode or "menu"
    tgt = p
end

function Shaders.getPaletteMode()
    return Shaders.mode
end

function Shaders.update(dt)
    if not Shaders.initialized then
        Shaders.init()
    end
    dt = math_min(math_max(dt or 0, 0), 0.05)
    Shaders.time = Shaders.time + dt

    local k = 1 - math_exp(-3.2 * dt)
    for i = 1, 3 do
        cur.c1[i] = cur.c1[i] + (tgt.c1[i] - cur.c1[i]) * k
        cur.c2[i] = cur.c2[i] + (tgt.c2[i] - cur.c2[i]) * k
        cur.c3[i] = cur.c3[i] + (tgt.c3[i] - cur.c3[i]) * k
    end
    cur.spin = cur.spin + (tgt.spin - cur.spin) * k
    cur.contrast = cur.contrast + (tgt.contrast - cur.contrast) * k
end

function Shaders.drawBackground(w, h)
    if not (love and love.graphics) then
        return
    end
    if not Shaders.initialized then
        Shaders.init()
    end

    local lg = love.graphics
    w = w or lg.getWidth()
    h = h or lg.getHeight()
    local pr, pg, pb, pa = lg.getColor()
    local prevShader = lg.getShader()

    if Shaders.swirl and Shaders.whitePixel then
        local dpi = (lg.getDPIScale and lg.getDPIScale()) or 1
        lg.setShader(Shaders.swirl)
        sendSafe(Shaders.swirl, "u_time", Shaders.time)
        sendSafe(Shaders.swirl, "u_color1", cur.c1)
        sendSafe(Shaders.swirl, "u_color2", cur.c2)
        sendSafe(Shaders.swirl, "u_color3", cur.c3)
        sendSafe(Shaders.swirl, "u_spin_speed", cur.spin)
        sendSafe(Shaders.swirl, "u_contrast", cur.contrast)
        sendSafe(Shaders.swirl, "u_resolution", { w * dpi, h * dpi })
        lg.setColor(1, 1, 1, 1)
        lg.draw(Shaders.whitePixel, 0, 0, 0, w, h)
        lg.setShader(prevShader)
    elseif Shaders.swirl then
        local dpi = (lg.getDPIScale and lg.getDPIScale()) or 1
        lg.setShader(Shaders.swirl)
        sendSafe(Shaders.swirl, "u_time", Shaders.time)
        sendSafe(Shaders.swirl, "u_color1", cur.c1)
        sendSafe(Shaders.swirl, "u_color2", cur.c2)
        sendSafe(Shaders.swirl, "u_color3", cur.c3)
        sendSafe(Shaders.swirl, "u_spin_speed", cur.spin)
        sendSafe(Shaders.swirl, "u_contrast", cur.contrast)
        sendSafe(Shaders.swirl, "u_resolution", { w * dpi, h * dpi })
        lg.setColor(1, 1, 1, 1)
        lg.rectangle("fill", 0, 0, w, h)
        lg.setShader(prevShader)
    else
        -- Rich layered non-shader fallback backdrop
        lg.setColor(cur.c3[1], cur.c3[2], cur.c3[3], 1)
        lg.rectangle("fill", 0, 0, w, h)

        local bands = 14
        local cx, cy = w * 0.5, h * 0.5
        local maxR = (w * w + h * h) ^ 0.5 * 0.55
        for i = bands, 1, -1 do
            local f = i / bands
            local pulse = 0.5 + 0.5 * math_sin(Shaders.time * 1.1 + i * 0.7)
            local r = maxR * f
            local cr = cur.c2[1] * (1 - pulse) + cur.c1[1] * pulse
            local cg = cur.c2[2] * (1 - pulse) + cur.c1[2] * pulse
            local cb = cur.c2[3] * (1 - pulse) + cur.c1[3] * pulse
            lg.setColor(cr, cg, cb, 0.14 + (1 - f) * 0.12)
            lg.circle("fill", cx + math_cos(Shaders.time * 0.4 + i) * 24, cy + math_sin(Shaders.time * 0.35 + i) * 18, r)
        end

        lg.setColor(0, 0, 0, 0.25)
        lg.rectangle("fill", 0, 0, w, 40)
        lg.rectangle("fill", 0, h - 40, w, 40)
    end

    lg.setColor(pr, pg, pb, pa)
end

function Shaders.getEditionShader()
    if not Shaders.initialized then
        Shaders.init()
    end
    return Shaders.edition
end

function Shaders.getCRTShader()
    if not Shaders.initialized then
        Shaders.init()
    end
    return Shaders.crt
end

function Shaders.getFlameShader()
    if not Shaders.initialized then
        Shaders.init()
    end
    return Shaders.flame
end

function Shaders.getWhitePixel()
    if not Shaders.initialized then
        Shaders.init()
    end
    return Shaders.whitePixel
end

function Shaders.applyCRT(canvas, w, h, intensity)
    if not (love and love.graphics and canvas) then
        return
    end
    local lg = love.graphics
    w = w or lg.getWidth()
    h = h or lg.getHeight()
    local prevShader = lg.getShader()
    if Shaders.crt and (intensity or 0) > 0.01 then
        lg.setShader(Shaders.crt)
        sendSafe(Shaders.crt, "u_time", Shaders.time)
        sendSafe(Shaders.crt, "u_resolution", { w, h })
        sendSafe(Shaders.crt, "u_intensity", intensity or 0.65)
    end
    lg.setColor(1, 1, 1, 1)
    lg.draw(canvas, 0, 0, 0, w / canvas:getWidth(), h / canvas:getHeight())
    lg.setShader(prevShader)
end

Shaders.sendSafe = sendSafe

return Shaders
