-- Coarse step every third repeat. Taps stay fine.
return function(key, description, apply)
    local held = false
    local repeatCount = 0

    hl.bind(key, function()
        if not held then
            held = true
            apply(2)
            return
        end

        if repeatCount % 3 == 0 then
            apply(5)
        end
        repeatCount = repeatCount + 1
    end, { description = description, repeating = true, locked = true })

    hl.bind(key, function()
        held = false
        repeatCount = 0
    end, { release = true, locked = true })
end
