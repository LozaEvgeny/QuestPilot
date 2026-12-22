local _, Q = ...
-- UI language is independent of the client language used for exact NPC names.
Q.Locale = {}
function Q.Locale.Client()
    return Q.Util.Call(_G.GetLocale) == "ruRU" and "ruRU" or "enUS"
end
-- Exact target names must follow the game, including when UI language differs.
-- Unsupported game locales deliberately do not acquire an English fallback.
function Q.Locale.Game(locale)
    locale=locale or Q.Util.Call(_G.GetLocale)
    return locale=="enGB" and "enUS" or locale
end
function Q.Locale.Get(preferences)
    local p=preferences or Q.state and Q.state.char.preferences
    local selected=p and p.uiLocale
    if selected=="ruRU" or selected=="enUS" then return selected end
    return Q.Locale.Client()
end
function Q.Locale.Text(ru,en,preferences)
    if Q.Locale.Get(preferences)=="ruRU" then return ru or en or "" end
    return en or ru or ""
end
local catalogs={}
function Q.Locale.Catalog(name)
    local source=Q[name]
    if Q.Locale.Get()~="enUS" or type(source)~="table" then return source end
    local cached=catalogs[name]
    if cached and cached.source==source then return cached.value end
    local function translate(value)
        if type(value)=="string" then return Q.Locale.Translate(value) end
        if type(value)~="table" then return value end
        local out={}
        for key,entry in pairs(value) do
            -- Keep localized exact names and filter keys intact.
            if key=="npcNames" or key=="ruRU" or key=="enUS" or key=="ru" or key=="en" or key=="category" then out[key]=entry
            else out[key]=translate(entry) end
        end
        if type(value.name)=="string" and type(value.en)=="string" then out.name=value.en end
        return out
    end
    local value=translate(source)
    if name=="FarmingData" then
        for index,card in ipairs(value.cards) do
            local original=source.cards[index]
            local english=Q.FarmingEnglish and Q.FarmingEnglish[card.id]
            if english then for key,entry in pairs(english) do card[key]=entry end end
            card.searchAliases=(original.searchAliases or "").."\n"..original.title.."\n"..original.zone.."\n"..original.body
            for _,npc in ipairs(original.creatures or {}) do
                card.searchAliases=card.searchAliases.."\n"..npc.name.."\n"..(npc.englishName or "")
            end
            for _,npc in ipairs(card.creatures or {}) do
                npc.name=Q.FarmingEnglishNPCs and Q.FarmingEnglishNPCs[npc.id] or npc.englishName or npc.name
            end
        end
    end
    catalogs[name]={source=source,value=value}
    return value
end
local ru = {
    farming="Места фарма",
    targetChoice="Цель (нажми для выбора)", auto="Авто", ambiguous="Цели нельзя однозначно сопоставить с прогрессом. Неоднозначные точки не выбираются автоматически; выбери цель вручную.",
    autoSafety="Автоматизация выключена по умолчанию. Даже при включении она работает только для проверенных записей этой сборки. Выбор наград, веток и платные действия остаются ручными.",
    route="Маршрут", journal="Журнал", class="Класс", dungeons="Данжи", problems="Проблемы",
    journalMode="Мой журнал", balanced="Быстро + развитие", speed="Спидран (эксп.)",
    now="Сейчас", next="Далее", why="Почему", accept="Взять", objective="Выполнить", turnin="Сдать",
    ready="Готов к сдаче", active="В журнале", completed="Выполнен", available="Доступен у NPC",
    candidate="Можно попробовать взять", blocked="Условия не выполнены", unknown="Неизвестно", deferred="Отложен",
    level="Нужен уровень", maxLevel="Превышен уровень", faction="Другая фракция", race="Ограничение расы",
    classGate="Другой класс", raceUnknown="Правила новой расы не подтверждены", prerequisite="Нужен предквест",
    alternatives="Нужен один из предквестов", exclusive="Выбрана другая ветка", parent="Нужен активный квест",
    item="Нужен предмет", reputation="Условие репутации", skill="Условие профессии", spell="Нужна способность",
    conditionUnknown="Условие не проверено", historyUnknown="История выполнения недоступна", missing="Нет данных",
    unavailable="NPC не даёт квест", wrongPoint="Неверная точка", difficult="Слишком сложно", manual="Отложено вручную", skippedChain="Цепочка пропущена",
    pin="Закрепить", unpin="Открепить", defer="Отложить", restore="Вернуть", undo="Отменить изменение",
    include="В маршрут", exclude="Исключить", all="Весь журнал", refresh="Пересчитать", close="Закрыть",
    details="Подробнее", map="Карта", options="Настройки", compact="Свернуть", expand="Открыть",
    noPlan="Нет подходящих целей. Открой журнал или список проблем.", noLocation="Координаты неизвестны",
    straight="Направление по прямой; проходимость не проверена", approx="Оценка времени приблизительная",
    providerMissing="QuestieDB не подключена: доступны журнал, встроенные пакеты и данные клиента.",
    providerInvalid="QuestieDB несовместима или загружена для другой версии игры.",
    transferred="Перенесено из Classic; в Forever не проверено", observed="Наблюдение в игре",
    verified="Проверено для этой сборки", inferred="Предположение", live="Данные клиента",
    published="Опубликовано для Forever; в игре нами не проверено", dataBuild="Сборка источника",
    coverage="Координаты целей",
    source="Источник", reason="Причина", loading="Пересчёт…", scanning="Индексирование базы…",
    suggests="Предлагать новые квесты", autoAccept="Принимать квесты плана", autoTurnin="Сдавать без выбора награды",
    record="Записывать локальные наблюдения", export="Экспорт наблюдений", diagnostic="Диагностика",
    speedWarning="Спидран экспериментальный. Важные классовые цепочки могут уступить быстрым заданиям. Закрепи нужную цель.",
    classUnknown="Классовая цепочка известна, ценность награды в Forever не подтверждена.",
    nearby="Совместимые цели рядом", pinned="Выбранная тобой цель", efficient="Оценка дороги и оставшейся работы",
    unlock="Важная классовая цель", pinnedBlocked="Закреплённая цель недоступна; остальные задания продолжаются.",
    prep="Собрать квесты", leave="Перед выходом", resume="Продолжить прокачку", previous="Назад", forward="Вперёд",
    floor="Этап", schematic="Схема этапов, не географическая карта", entry="Вход", tasks="Цели",
    dungeonUnknown="Цели и расположение требуют проверки в Forever.", noDungeonData="Для этого данжа пока нет данных.",
    finished="Подтверждаемые цели выполнены", remaining="Осталось целей", resetStage="К началу",
    useItem="Предмет задания", combat="Кнопка обновится после боя", omitted="Пока без координат или заблокировано",
    saved="Изменение сохранено", copied="Ctrl+A, Ctrl+C — скопировать. Данные остаются локально.",
    beta="Alpha: проверка в клиенте требуется", help="/qp — окно; /qp diag — диагностика; /qp export — экспорт; /qp undo — отмена",
    noHistory="Нет изменений для отмены", notes="Наблюдения", incomplete="Покрытие неполное", path="Проверенные переходы",
    onlyDirection="Точное положение внутри данжа недоступно", activeDungeon="Выбран данж", needsCheck="Нужна проверка",
    object="Объект", npc="NPC", required="Не хватает", transport="Транспорт", warning="Предупреждение",
}
local en = {
    targetChoice="Target (click to select)", auto="Auto", ambiguous="Targets cannot be reliably matched to progress. Ambiguous positions are not selected automatically; choose a target manually.",
    autoSafety="Automation is off by default and requires reviewed records for this exact build. Reward choices, branches and paid actions remain manual.",
    route="Route", journal="Journal", class="Class", dungeons="Dungeons", problems="Problems",
    journalMode="My journal", balanced="Fast + progression", speed="Speedrun (experimental)",
    now="Now", next="Next", why="Why", accept="Accept", objective="Complete", turnin="Turn in",
    ready="Ready to turn in", active="In journal", completed="Completed", available="Offered by NPC",
    candidate="May be available", blocked="Requirements not met", unknown="Unknown", deferred="Deferred",
    level="Required level", maxLevel="Above maximum level", faction="Other faction", race="Race restriction",
    classGate="Other class", raceUnknown="New race rules unverified", prerequisite="Prerequisite required",
    alternatives="One prerequisite required", exclusive="Other branch chosen", parent="Active quest required",
    item="Item required", reputation="Reputation requirement", skill="Profession requirement", spell="Ability required",
    conditionUnknown="Condition unverified", historyUnknown="Completion history unavailable", missing="No data",
    unavailable="NPC does not offer quest", wrongPoint="Wrong location", difficult="Too difficult", manual="Deferred manually", skippedChain="Chain skipped",
    pin="Pin", unpin="Unpin", defer="Defer", restore="Restore", undo="Undo change", include="Include", exclude="Exclude",
    all="Entire journal", refresh="Recalculate", close="Close", details="Details", map="Map", options="Options",
    compact="Collapse", expand="Open", noPlan="No suitable goals. Open the journal or problems tab.",
    noLocation="Location unknown", straight="Straight-line direction; traversability unverified", approx="Approximate time estimate",
    providerMissing="QuestieDB missing: using journal, bundled packs and client data.", providerInvalid="QuestieDB incompatible or wrong game flavor.",
    transferred="Classic data; unverified in Forever", observed="Observed in game", verified="Verified for this build",
    inferred="Inferred", live="Client data", source="Source", reason="Reason", loading="Recalculating…", scanning="Indexing database…",
    published="Published for Forever; not verified by us in game", dataBuild="Source build",
    coverage="Goals with coordinates",
    suggests="Suggest new quests", autoAccept="Accept planned quests", autoTurnin="Turn in without reward choices",
    record="Record observations locally", export="Export observations", diagnostic="Diagnostics",
    speedWarning="Experimental speedrun can deprioritize class chains. Pin any goal you want to keep.",
    classUnknown="Class chain known; reward importance unverified in Forever.", nearby="Compatible nearby objectives",
    pinned="Your pinned goal", efficient="Estimated travel and remaining work", unlock="Important class goal",
    pinnedBlocked="Pinned goal unavailable; other quests continue.", prep="Collect quests", leave="Before leaving",
    resume="Resume leveling", previous="Back", forward="Next", floor="Stage", schematic="Stage diagram, not a geographic map",
    entry="Entrance", tasks="Objectives", dungeonUnknown="Objectives and positions need Forever verification.",
    noDungeonData="No data for this dungeon yet.", finished="Observable objectives completed", remaining="Objectives remaining",
    resetStage="First stage", useItem="Quest item", combat="Button updates after combat", omitted="Missing coordinates or blocked",
    saved="Saved", copied="Ctrl+A, Ctrl+C to copy. Data stays local.", beta="Alpha: live-client validation required",
    help="/qp — window; /qp diag — diagnostics; /qp export — export; /qp undo — undo", noHistory="Nothing to undo",
    notes="Observations", incomplete="Partial coverage", path="Verified connections", onlyDirection="Dungeon position unavailable",
    activeDungeon="Selected dungeon", needsCheck="Needs verification", object="Object", npc="NPC", required="Required",
    transport="Transport", warning="Warning",
}
local extraRU={
    adviceInherited="Совет Wowhead из старых версий; в Forever не проверен.",
    turninNPC="Найди %s и сдай задание.", acceptNPC="Найди %s и проверь доступные задания.",
    searchArea="Ориентир поиска", mapNearby="Точки рядом", npcFind="Найти NPC", npcMark="Квадрат",
    npcFindHint="Выбрать указанного NPC поблизости и поставить метку: череп для цели задания, квадрат для получения или сдачи. Уже стоящая метка сохраняется; в рейде нужны права лидера/помощника. Доступно вне боя.",
    npcMarkHint="Нужный NPC автоматически получает синий значок над видимым индикатором здоровья — его видишь только ты. Клик ставит настоящую метку на обнаруженного NPC без смены цели. Включи индикаторы союзников для поиска дружественных NPC. Чужую метку сохраняем; в рейде нужны права лидера/помощника.",
    npcNotFound="Нужный NPC пока не обнаружен. Подойди ближе, открой с ним диалог или нажми «Выбрать цель».", npcMarked="На этом NPC уже есть метка — оставляю её.",
    npcChanged="Цель квеста изменилась. Проверь имя NPC в карточке и нажми кнопку ещё раз.",
    npcMarkDenied="Не удалось поставить метку. Проверь права в группе и ограничения клиента.",
    coach="Перед выходом", coachHide="Понятно", coachTalents="Есть свободные очки талантов: %d. Открой таланты и распредели их.",
    coachRepair="Почини экипировку: минимальная прочность %d%%.",
    coachWater="Используешь ману? Перед выходом проверь запас воды или создай напитки, если умеешь.",
    coachTrainer="После нового уровня проверь доступные умения у классового учителя. Конкретные новые навыки пока не проверены.",
    coachHeading="Напоминание", coachOff="Бытовые напоминания (вода, ремонт, таланты)",
    corpse="К телу", releaseForCorpse="Выпусти дух\nдля возврата", corpseUnknown="Тело: координаты\nнеизвестны", nearCorpse="Ты рядом с телом",
    noArrowGoal="Нет текущей цели", playerLocationUnknown="Позиция игрока недоступна", facingUnknown="Направление игрока недоступно",
    missingNavigation="Для этого шага пока нет точки. Сравнить дорогу и показать направление невозможно.",
    hearth="Камень возвращения", useHearth="Используй камень возвращения: ", thenStep="Затем:",
    hearthEstimate="Возврат в сохранённую область привязки. Время применения и загрузки приблизительное; использование вручную.",
    outing="Сначала объединим работу в поле, затем сдачу: сравнивается дорога всего выхода, а не только ближайший квест.",
    forecast="После выполнения предыдущих шагов",
    npcOffers="У этого NPC есть задания", moreOffers="Ещё заданий", offerManual="Можно взять в окне NPC. Эта подсказка не меняет маршрут.",
    expandCard="Развернуть карточку", expandHint="Кнопка + раскрывает карточку. Строку можно перетащить.",
    lockShort="Фикс.", unlockShort="Снять",
    directionOnly="Направление по прямой", alsoNearby="Рядом можно сделать", chooseGoal="Возьми задание или выбери цель в журнале.", left="осталось", doMonster="Победи существ, указанных ниже.",
    doItem="Добудь предметы, указанные ниже.", doObject="Найди нужный объект и взаимодействуй с ним.", doObjectives="Выполни оставшиеся цели:",
    doTurnin="Поговори с получателем задания и сдай его.", doAccept="Поговори с квестодателем и проверь, предлагает ли он это задание.",
    noObjectiveText="Клиент не передал текст целей. Открой описание задания в журнале.",
    chosenGoal="Ты закрепил это задание.", nearbyReason="Рядом есть другие цели маршрута; их можно выполнить за один заход.",
    travelReason="Выбрано по примерному времени пути и объёму оставшихся целей.", mechanicUnknown="Текст целей взят из журнала; подробная подсказка пока не записана.",
    markInteract="Осмотреть", markObtain="Добыть", markDefeat="Победить", markQuestLoot="Квестовая добыча", nameplateMarks="Метки квестовых существ на полосках здоровья",
    syncTracker="Выделять текущий квест в штатном трекере (если поддерживается)", lockFrames="Закрепить окна на экране",
    progressSound="Звук при выполнении цели задания (канал звуковых эффектов)",
    currentGoal="К текущей цели", navigation="НАВИГАЦИЯ", where="Куда", what="Что сделать", guideHint="Перетащи окно мышью. Клик по квесту — подробности.",
    arrowHint="Перетащи окно | +/- размер", locked="Закреплено", unlocked="Закрепить", resetUI="Сбросить положение и размер окон",
    goalNow="СЕЙЧАС", later="Позже", nearPoint="Ты рядом с точкой", arrowSize="Размер стрелки", guidance="Подсказка",
    missingRoute="Точного пути нет: стрелка указывает направление, а не дорогу.",
}
local extraEN={
    adviceInherited="Older Wowhead community advice; not verified in Forever.",
    turninNPC="Find %s and turn in the quest.", acceptNPC="Find %s and check the available quests.",
    searchArea="Search reference", mapNearby="Nearby map points", npcFind="Find NPC", npcMark="Square",
    npcFindHint="Target the named nearby NPC and mark it: skull for a quest objective, square for pickup or turn-in. Existing marks are kept; raids require leader/assistant permission. Available out of combat.",
    npcMarkHint="A blue icon automatically appears above the current NPC's visible nameplate, for you only. Click to place a real marker on a detected NPC without changing your target. Enable friendly nameplates to detect friendly NPCs. Existing marks are preserved; raids require leader/assistant permission.",
    npcNotFound="The required NPC is not detected yet. Move closer, open their dialogue, or click Target NPC.", npcMarked="This NPC already has a mark; keeping it.",
    npcChanged="The quest target changed. Check the NPC name in the card and click again.",
    npcMarkDenied="Could not place the marker. Check group permissions and client restrictions.",
    coach="Before leaving", coachHide="Got it", coachTalents="Unspent talent points: %d. Open talents and assign them.",
    coachRepair="Repair your equipment: lowest durability %d%%.",
    coachWater="Using mana? Check your water supply before leaving, or conjure drinks if you can.",
    coachTrainer="After leveling, check your class trainer for available skills. Specific new abilities have not been verified yet.",
    coachHeading="Reminder", coachOff="Preparation reminders (water, repairs, talents)",
    corpse="Your body", releaseForCorpse="Release spirit\nto reach your body", corpseUnknown="Body location\nunavailable", nearCorpse="Near your body",
    noArrowGoal="No current goal", playerLocationUnknown="Player position unavailable", facingUnknown="Player facing unavailable",
    missingNavigation="This step has no location yet. Travel cannot be compared and no direction can be shown.",
    hearth="Hearthstone", useHearth="Use your Hearthstone: ", thenStep="Then:",
    hearthEstimate="Return to the recorded bind area. Cast/loading time is approximate; use manually.",
    outing="Batch field work before turning in: compare travel for the whole outing, not only the nearest quest.",
    forecast="After completing the preceding steps",
    npcOffers="This NPC has quests", moreOffers="More quests", offerManual="Accept in the NPC window. This notice does not change the route.",
    expandCard="Expand quest card", expandHint="Use + to expand. Drag this row to move it.",
    lockShort="Lock", unlockShort="Unlock",
    directionOnly="Straight-line direction", alsoNearby="Also nearby", chooseGoal="Accept a quest or choose a journal goal.", left="left", doMonster="Defeat the creatures listed below.",
    doItem="Obtain the items listed below.", doObject="Find and interact with the required object.", doObjectives="Complete the remaining objectives:",
    doTurnin="Speak to the quest recipient and turn it in.", doAccept="Speak to the quest giver and check whether this quest is offered.",
    noObjectiveText="The client provided no objective text. Open the quest description in your journal.",
    chosenGoal="You pinned this quest.", nearbyReason="Other route objectives are nearby and can be done together.",
    travelReason="Chosen using approximate travel time and remaining work.", mechanicUnknown="Objectives come from your journal; detailed instructions are not yet recorded.",
    markInteract="Interact", markObtain="Collect", markDefeat="Defeat", markQuestLoot="Quest loot", nameplateMarks="Mark quest creatures on nameplates",
    syncTracker="Focus the current quest in the default tracker (if supported)", lockFrames="Lock windows in place",
    progressSound="Sound when a quest objective is completed (sound effects channel)",
    currentGoal="Current goal", navigation="NAVIGATION", where="Where", what="What to do", guideHint="Drag this window. Click the quest for details.",
    arrowHint="Drag window | +/- size", locked="Locked", unlocked="Lock", resetUI="Reset window positions and arrow size",
    goalNow="NOW", later="Later", nearPoint="Near the waypoint", arrowSize="Arrow size", guidance="Instructions",
    missingRoute="No exact path: the arrow shows a direction, not a road.",
}
extraRU.authored="Использовать открытые авторские маршруты (экспериментально)"
extraRU.authoredWhy="Порядок открытого маршрута"
extraRU.authoredRecovery="Выполненное и отложенное обходим по журналу."
extraRU.authoredEnglish="Подсказка RestedXP на английском · CC BY-NC-SA 4.0 · адаптирована"
extraRU.authoredStage="%s · шаг источника %d/%d"
extraRU.authoredPartial="Маршрут перенесён частично; сложные условия обходятся. В игре не проверен."
extraEN.authored="Use open authored routes (experimental)"
extraEN.authoredWhy="Order from the open route"
extraEN.authoredRecovery="Completed and deferred quests are bypassed using your journal."
extraEN.authoredEnglish="RestedXP advice in English · CC BY-NC-SA 4.0 · adapted"
extraEN.authoredStage="%s · source step %d/%d"
extraEN.authoredPartial="Partial route adaptation; unsupported conditions bypassed. Not playtested."
local travelRU={
    waypoint="Ручная цель", manualPoint="Точка выбрана вручную; наличие NPC не подтверждается",
    coordinates="Координаты", wayTitle="Куда бежим?", wayMap="Карта: название или ID", wayName="Название точки (необязательно)",
    wayCurrent="Моя зона", wayVisible="Открытая карта", wayGo="Идти к точке", wayStop="Вернуться к маршруту",
    wayHint="X и Y — от 0 до 100. Координаты относятся только к выбранной карте. Это направление по прямой, не дорога.",
    wayMapError="Карта не найдена. Выбери «Моя зона» / «Открытая карта» или введи точное название / ID карты.",
    wayCoordError="Введи X и Y от 0 до 100, например 49.5 и 50.2.", wayTitleError="Слишком длинное или недопустимое название точки.",
    wayUsage="/qp go 49.5 50.2 — в своей зоне; /qp go 1454 49.5 50.2 — на карте Оргриммара; /qp stop — вернуться.",
    wayInstruction="Иди к выбранной точке. После прибытия нажми «Вернуться к маршруту».",
    wayWhy="Ты выбрал эту точку вручную. Квестовый план сохранён и пересчитывается в фоне.",
    wayPickupInstruction="Поговори с NPC и проверь задание. После его принятия вернёмся к квестовому плану.",
    wayActive="Сейчас указатель ведёт к ручной точке.", wayNone="Ручная точка не задана.", wayStopShort="К квестам",
    arrowMissingHint="Нет надёжного направления. ПКМ — задать координаты. /qp resetui — вернуть окна на экран.",
    dungeonPrepare="Взять квесты данжей", dungeonPick="Выбери данж слева, затем задание справа.",
    dungeonSources="База Classic + отдельные сведения Forever. Наличие в каталоге не гарантирует, что данж открыт в бете.",
    dungeonGo="Идти за квестом", dungeonPrereq="Показать предквесты", dungeonBack="Список заданий",
    dungeonLevel="Квест с уровня", dungeonRange="Ориентир для группы", dungeonWhere="Где брать",
    dungeonNoPoint="Нет надёжной точки получения. Посмотри источник / предквесты или задай координаты вручную.",
    dungeonNoPickup="В журнале / выполнен / отложен либо условия не выполнены. Выбери доступный предквест.",
    dungeonDropped="Начинается с предмета", dungeonNoGiver="Место получения не известно базе",
    dungeonInInstance="Начало внутри данжа", dungeonPrereqOf="Предквест для",
    dungeonNoPre="По имеющимся данным невыполненных предквестов нет. Само задание оставлено на экране; доступность у NPC ещё нужно проверить.",
    dungeonOriginalQuest="Предквестов в списке нет — показано само задание.", dungeonCheckNPC="Проверить NPC",
    dungeonPickupConflict="Источники расходятся: Classic указывает этого NPC, а гайд Forever — начало внутри данжа. Наличие задания у NPC в Forever не подтверждено.",
    dungeonNotice="Можно проверить квесты для: %s. Окно подготовки: /qp dungeons. Маршрут не изменён.",
    dungeonNotices="Подсказывать о квестах данжей по уровню", dungeonDataMissing="Нет списка квестов. Новые данжи Forever ещё не покрыты установленной базой.",
    dungeonDataPartial="Покрытие неполное; условия и координаты требуют проверки в Forever.",
}
local travelEN={
    waypoint="Manual waypoint", manualPoint="User-selected point; NPC presence unconfirmed",
    coordinates="Coordinates", wayTitle="Where to?", wayMap="Map name or ID", wayName="Optional waypoint name",
    wayCurrent="My zone", wayVisible="Open map", wayGo="Navigate", wayStop="Resume quest route",
    wayHint="X and Y are 0–100 on the selected map. Straight-line direction, not a traversable road.",
    wayMapError="Unknown map. Use My zone / Open map, or its exact name / map ID.",
    wayCoordError="Enter X and Y between 0 and 100, e.g. 49.5 and 50.2.", wayTitleError="Invalid or overly long waypoint name.",
    wayUsage="/qp go 49.5 50.2 — current zone; /qp go 1454 49.5 50.2 — Orgrimmar; /qp stop — resume.",
    wayInstruction="Go to the selected point. Click Resume quest route when finished.",
    wayWhy="You selected this waypoint. The quest plan is preserved and recalculated in the background.",
    wayPickupInstruction="Speak to the NPC and check the quest. Accepting it resumes your quest route.",
    wayActive="Navigation currently follows a manual waypoint.", wayNone="No manual waypoint.", wayStopShort="Resume route",
    arrowMissingHint="No reliable direction. Right-click to enter coordinates. /qp resetui restores the windows.",
    dungeonPrepare="Dungeon quest pickups", dungeonPick="Choose a dungeon, then a quest.",
    dungeonSources="Classic database + selected Forever information. A catalog entry does not confirm beta availability.",
    dungeonGo="Go to quest giver", dungeonPrereq="Show prerequisites", dungeonBack="Quest list",
    dungeonLevel="Quest level required", dungeonRange="Suggested group range", dungeonWhere="Pickup",
    dungeonNoPoint="No reliable pickup point. Check the source / prerequisites, or enter coordinates manually.",
    dungeonNoPickup="Already accepted / completed / deferred, or requirements not met. Choose a prerequisite.",
    dungeonDropped="Starts from an item", dungeonNoGiver="Pickup is not known to the database",
    dungeonInInstance="Starts inside dungeon", dungeonPrereqOf="Prerequisite for",
    dungeonNoPre="No unmet prerequisites recorded in the available data. The quest itself remains selected; check availability with the NPC.",
    dungeonOriginalQuest="No prerequisites listed — showing the quest itself.", dungeonCheckNPC="Check NPC",
    dungeonPickupConflict="Sources disagree: Classic lists this NPC, while the Forever guide lists an inside-dungeon start. This NPC's quest availability in Forever is unconfirmed.",
    dungeonNotice="Dungeon quests to check: %s. Open /qp dungeons. Your route is unchanged.",
    dungeonNotices="Suggest dungeon quests by level", dungeonDataMissing="No quests listed. New Forever dungeons are not yet covered by the installed database.",
    dungeonDataPartial="Partial coverage; requirements and coordinates need Forever verification.",
}
for key,value in pairs(travelRU) do extraRU[key]=value end
extraRU.route="Прокачка"; extraEN.route="Leveling"
extraRU.class="Классовые квесты"; extraEN.class="Class quests"
extraRU.dungeons="Подземелья"; extraEN.dungeons="Dungeons"
extraRU.chains="Полезные квесты"; extraEN.chains="Useful quests"
extraRU.professions="Профессии"; extraEN.professions="Professions"
extraRU.farming="Места фарма"; extraEN.farming="Farming spots"
extraRU.bis="Best in Slot"; extraEN.bis="Best in Slot"
extraRU.equipment="Каталог"; extraEN.equipment="Catalog"
for key,value in pairs(travelEN) do extraEN[key]=value end
for key,value in pairs(extraRU) do ru[key]=value end
for key,value in pairs(extraEN) do en[key]=value end
ru.language="Язык интерфейса"; en.language="Interface language"
ru.languageAuto="Авто (язык игры)"; en.languageAuto="Auto (game language)"
ru.languageReload="Применить: /reload"; en.languageReload="Apply: /reload"
ru.languageSaved="Язык сохранён. Введи /reload, чтобы обновить все окна."
en.languageSaved="Language saved. Type /reload to update all windows."
ru.languageUsage="/qp language auto | ru | en — язык интерфейса; затем /reload."
en.languageUsage="/qp language auto | ru | en — interface language; then /reload."
Q.L = setmetatable({}, { __index = function(_, key)
    local locale = Q.Locale.Get()
    return (locale == "ruRU" and ru[key]) or en[key] or key
end })
