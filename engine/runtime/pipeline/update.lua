G.pipeline:register('update', 'INIT', function(dt)
    for _, element in ipairs(AllElements) do
        element:update(dt)
    end

    if timers and timers.update then
        timers.update(dt)
    end

    tween.update('unpausable', dt)
    Particle.updateAll('unpausable', dt)

    if not G.paused then
        Particle.updateAll('pausable', dt)
        tween.update('pausable', dt)
    end
end, 2)
G.pipeline:register('update', 'mouse', function(dt)
    input_mgr.mouse.update(dt)
    for _, element in ipairs(AllElements) do
        element.isdrawn = false
    end
end)
