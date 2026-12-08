# Roblox Container Opening Simulator

Спецификация игры хранится в [CORPA Robux SCAM Project в Notion](https://app.notion.com/p/CORPA-Robux-SCAM-Project-419c31afc04a80d493dfe382c8a48e7e).

## Параметры сборки

- Цена случайного заказа зависит от уровня лаборатории (числа открытых контейнеров) и скидки; на первом уровне она равна 2 500 монетам. Стартовый баланс составляет 2 500 монет. При первом входе игрок получает бесплатную картонную коробку.
- Вариация выпадает в 5% платных заказов. Она повышает вес редких находок базового набора и добавляет один предмет в таблицу выпадения.
- Ежедневная награда равна двум ценам заказа (5 000 монет на первом уровне) и растёт с перком «Щедрая награда». Выдаётся после 15 минут текущей сессии, один раз за сутки по UTC.
- Локальный и общий рейтинг упорядочивают игроков по сумме заработанных за всё время монет. Общий рейтинг показывает десять лучших результатов.
- Content, prices, odds and texts are editable configs: see `docs/CONFIG.md`.
- Лаборатория и базальтовый ландшафт хранятся в моделях из Roblox Studio. Сервер подключает интерактивные элементы сцены и создаёт контейнеры и добычу в процессе игры. Карточки Creator Store из Notion служат референсами.
- Сейф вскрывается в три этапа («штифта»): нужно остановить указатель в зелёной зоне. С каждым этапом указатель быстрее, а зона уже; промах сбрасывает взлом. Stage settings are in `src/server/Config/Balance.luau`, на сервере проверяется каждая остановка.
- Side income: mopping floors in the central hall (mop stand by the path to sector 02). The player takes the mop, steps into the hologram marker over a dirty spot and scrubs every piece of mud with several separate passes of the mop head. The reward grows within a shift (taking the mop until putting it back): 10 coins, +5 every five spots, up to 30 at laboratory level 1, scaled by the current order price; after earning three order prices within an hour (a window saved with the player, so rejoining does not reset it) the reward falls to a tenth. Mopping coins go to the balance only and do not count towards the ranking.
- Spot kinds: normal; big (more mud, ×1.5); stubborn (darker, more passes per piece, ×1.3); rush (15% chance, 20 seconds to clean, ×2, then pays like a normal spot). The mop gets dirty every five spots and scrubs at half strength until it is rinsed in the stand bucket.
- Mop progress is saved: cleaned spots in total and three upgrades bought at the stand (wider head, absorbent fiber, soaking), three levels each. Milestones at 50, 250 and 1 000 spots pay coins; the last one unlocks the "Чистюля" drop effect.
- Side income, pipe repair: the tool stand in the hall (set aside from the centre, opposite the mop stand) gives a wrench. During a shift one pipe at a time bursts somewhere on the hall floor; the player walks to it, presses "Починить" and plays a puzzle in a window: tap the tiles to turn the pipes until water flows from the inlet on the left to the outlet on the right (grid 3×3, 4×4 after 30 and 5×5 after 120 fixed leaks; some tiles are rusty and need an extra tap to scrape). The reward grows within a shift like mopping (40, +20 every five leaks, up to 120 at laboratory level 1, scaled by the order price) and goes to the balance only, not the ranking. Mopping and pipes share one hourly window: after four order prices earned in total the reward falls to a tenth. Leak kinds: normal; big (+1 grid size, ×1.5); rusty (many rusty tiles, ×1.3); rush (25 seconds for the full ×2, then pays like a normal one).
- Pipe progress is saved: leaks fixed in total and three upgrades bought at the stand (gauge: free hints that straighten a wrong pipe; oil: fewer rusty tiles; timer: more seconds on rush leaks), three levels each. Milestones at 25, 100 and 400 leaks pay coins.
- The server checks every character step against its walk speed; repeated teleports end the shift.
- Контейнеры приходят из Backrooms (уровень 0): в конце трубы подачи над задней галереей сектора видна комната с жёлтыми обоями и люминесцентным потолком, контейнер появляется там из разрыва и по трубе едет к шлюзу. Пустой контейнер уходит через шахту отвода обратно в Backrooms. Игрок в Backrooms не попадает — это декорация.
- Стиль — «Лаборатория CORPA»: графит и сталь, неоновые циан и янтарь; интерфейс и надписи в мире используют общую тему (`src/shared/Config/Theme.luau`).
- Управление: P — перки, G — награда, O — настройки. В режиме первого лица курсор заперт в центре; зажатый Alt освобождает его для кнопок HUD.
- Прогресс затяжной: уровень лаборатории растёт с числом открытых контейнеров и открывает редкие типы (ящик с 2-го уровня, сейф с 4-го, грузовой с 8-го, секретный с 12-го). Перки образуют дерево из четырёх веток; каждый уровень перка требует изучить родителя, накопить монет и открыть заданное число контейнеров. Покупка перка не должна оставлять меньше монет, чем стоит следующий заказ.
- Формулы, числа и расчёт темпа прогресса описаны в `docs/ECONOMY.md`.

## Проверка в Roblox Studio

1. Запустите `./scripts/check.sh` или `./scripts/check.ps1` и откройте `build/check.rbxl` в Studio. В Studio прогресс по умолчанию живёт в памяти текущего тестового сервера.
2. Запустите **Play**. Дождитесь стартовой коробки, сорвите ленту, раскройте створки и соберите добычу. Выйдите из контура шлюза, продайте предмет на складе и закажите следующий контейнер на терминале.
3. В режиме **Server & Clients** запустите два клиента. Проверьте отдельные территории, видимость чужой добычи и право владельца на её подбор.
4. Для проверки постоянного прогресса используйте отдельное опубликованное тестовое место с доступом Studio к API Services и булевым атрибутом `Workspace.UseCloudDataInStudio = true`. Выйдите с частично открытым контейнером, затем повторите с частью собранной добычи. После входа сверяйте прогресс, качество и позиции предметов, баланс и очередь.
5. При подготовке места к релизу установите максимальный размер сервера на **6** в настройках места в [Creator Dashboard](https://create.roblox.com/docs/reference/engine/classes/Players#MaxPlayers). Общий рейтинг проверяется в опубликованном месте.
