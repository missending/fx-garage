local ok, err = pcall(fxkit.config.load, 'Config', Schema)
if not ok then
    fxkit.log.error('%s', err)
    error(('fx-garage refused to start: %s'):format(err), 0)
end

Garage.resetLookup()

if Config.Debug then
    fxkit.log.setLevel('debug')
end

if Config.Webhook ~= '' then
    fxkit.log.setWebhook(Config.Webhook, 'warn')
end

fxkit.locale.load(Config.Locale)
