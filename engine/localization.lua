-- Each project owns its catalog and subscriptions. Translation strings use
-- normal Text markup. Named values are plain text and cannot introduce tags.
local Localization = {}
Localization.__index = Localization

local defaults = {
    en = { play = "Play", resume = "Resume", settings = "Settings", language = "Language", back = "Back", quit = "Quit", hello = "Hello!" },
    fr = { play = "Jouer", resume = "Reprendre", settings = "Paramètres", language = "Langue", back = "Retour", quit = "Quitter", hello = "Bonjour !" },
    it = { play = "Gioca", resume = "Riprendi", settings = "Impostazioni", language = "Lingua", back = "Indietro", quit = "Esci", hello = "Ciao!" },
    de = { play = "Spielen", resume = "Fortsetzen", settings = "Einstellungen", language = "Sprache", back = "Zurück", quit = "Beenden", hello = "Hallo!" },
    ["es-ES"] = { play = "Jugar", resume = "Reanudar", settings = "Ajustes", language = "Idioma", back = "Volver", quit = "Salir", hello = "¡Hola!" },
    ["es-419"] = { play = "Jugar", resume = "Continuar", settings = "Configuración", language = "Idioma", back = "Volver", quit = "Salir", hello = "¡Hola!" },
    nl = { play = "Spelen", resume = "Hervatten", settings = "Instellingen", language = "Taal", back = "Terug", quit = "Afsluiten", hello = "Hallo!" },
    ja = { play = "プレイ", resume = "再開", settings = "設定", language = "言語", back = "戻る", quit = "終了", hello = "こんにちは！" },
    pl = { play = "Graj", resume = "Wznów", settings = "Ustawienia", language = "Język", back = "Wstecz", quit = "Wyjdź", hello = "Cześć!" },
    ["pt-BR"] = { play = "Jogar", resume = "Continuar", settings = "Configurações", language = "Idioma", back = "Voltar", quit = "Sair", hello = "Olá!" },
    ["zh-Hans"] = { play = "开始游戏", resume = "继续", settings = "设置", language = "语言", back = "返回", quit = "退出", hello = "你好！" },
    ["zh-Hant"] = { play = "開始遊戲", resume = "繼續", settings = "設定", language = "語言", back = "返回", quit = "離開", hello = "你好！" },
    id = { play = "Main", resume = "Lanjutkan", settings = "Pengaturan", language = "Bahasa", back = "Kembali", quit = "Keluar", hello = "Halo!" },
    ko = { play = "플레이", resume = "계속", settings = "설정", language = "언어", back = "뒤로", quit = "종료", hello = "안녕하세요!" },
    ru = { play = "Играть", resume = "Продолжить", settings = "Настройки", language = "Язык", back = "Назад", quit = "Выйти", hello = "Привет!" },
    ar = { play = "العب", resume = "متابعة", settings = "الإعدادات", language = "اللغة", back = "رجوع", quit = "خروج", hello = "مرحبا!" },
}

Localization.languages = {
    { id = "en", name = "English" }, { id = "fr", name = "Français" },
    { id = "it", name = "Italiano" }, { id = "de", name = "Deutsch" },
    { id = "es-ES", name = "Español (España)" }, { id = "es-419", name = "Español (Latinoamérica)" },
    { id = "nl", name = "Nederlands" }, { id = "ja", name = "日本語" },
    { id = "pl", name = "Polski" }, { id = "pt-BR", name = "Português (Brasil)" },
    { id = "zh-Hans", name = "简体中文" }, { id = "zh-Hant", name = "繁體中文" },
    { id = "id", name = "Bahasa Indonesia" }, { id = "ko", name = "한국어" },
    { id = "ru", name = "Русский" }, { id = "ar", name = "العربية" },
}

local function normalize(locale)
    assert(type(locale) == "string" and locale ~= "", "expected a locale tag")
    local tag = locale:lower():gsub("_", "-"):gsub("[.@].*$", "")
    local base, region = tag:match("^(%a+)%-?([%w]*)")
    if base == "zh" then
        if region == "tw" or region == "mo" or region == "hk" or region == "hant" then return "zh-Hant" end
        return "zh-Hans"
    end
    if base == "es" then
        return (region == "" or region == "es") and "es-ES" or "es-419"
    end
    if base == "pt" then return "pt-BR" end
    if defaults[base] then return base end
    return tag
end

local function preferred(messages)
    local system = love and love.system
    if system and system.getPreferredLocales then
        for _, tag in ipairs(system.getPreferredLocales()) do
            if messages[normalize(tag)] then return tag end
        end
    end
    if os and os.getenv then
        for _, key in ipairs({"LC_ALL", "LC_MESSAGES", "LANG"}) do
            local tag = os.getenv(key)
            if tag and tag ~= "" then return tag end
        end
    end
end

---Pass messages keyed by locale then message ID, e.g. { en = { score = "Score {n}" } }.
function Localization.new(options)
    options = options or {}
    local messages = {}
    for id, entries in pairs(defaults) do messages[id] = entries end
    for tag, entries in pairs(options.messages or {}) do
        local id = normalize(tag)
        local catalog = setmetatable({}, { __index = messages[id] })
        for key, text in pairs(entries) do
            assert(type(key) == "string" and type(text) == "string", "message keys and values must be strings")
            catalog[key] = text
        end
        messages[id] = catalog
    end
    local fallback = normalize(options.fallback or "en")
    assert(messages[fallback], "missing fallback catalog " .. fallback)
    local self = setmetatable({
        _messages = messages, _bindings = setmetatable({}, { __mode = "k" }), fallback = fallback,
    }, Localization)
    self:setLocale(options.locale or preferred(messages) or fallback)
    return self
end

function Localization:t(key, values)
    local text = self._messages[self.locale][key] or self._messages[self.fallback][key] or self._messages.en[key]
    if not text then return key end
    if not values then return text end
    return (text:gsub("{([%w_]+)}", function(name)
        if values[name] == nil then return nil end
        return (tostring(values[name]):gsub("<", "‹"):gsub(">", "›"))
    end))
end

function Localization:isRTL()
    return self.locale == "ar"
end

function Localization:setLocale(tag)
    local id = normalize(tag)
    if not self._messages[id] then id = self.fallback end
    if id == self.locale then return id end
    self.locale = id
    for label, binding in pairs(self._bindings) do
        label:setText(self:t(binding.key, binding.values))
    end
    return id
end

---A second bind replaces the previous key or values for this Text.
function Localization:bind(label, key, values)
    label:setText(self:t(key, values))
    self._bindings[label] = { key = key, values = values }
    return label
end

function Localization:unbind(label)
    self._bindings[label] = nil
end

return Localization
