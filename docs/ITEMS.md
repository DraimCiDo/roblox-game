# Предметы и референсы Creator Store

Список взят из Notion (раздел «Весь список предметов»). Модели загружаются на сервере при старте через `AssetService:LoadAssetAsync` (нужна настройка опыта «Allow Loading Third Party Assets» в Studio: Game Settings → Security) (`server/World/ItemAssets.luau`): из них удаляются скрипты, звуки и соединения, размер приводится к размеру предмета. Если модель не загрузилась, используется встроенная процедурная. Готовые шаблоны видны в `ServerStorage.ItemTemplates` во время Play. Отключить загрузку: атрибут `Workspace.UseStoreModels = false`. Ключ — идентификатор в `src/shared/Config/Items.luau`.

## Картонная коробка

| № | Ключ | Предмет | Референс |
| --- | --- | --- | --- |
| 1 | `ball` | Футбольный мяч (bola) | [11121205756](https://create.roblox.com/store/asset/11121205756/Bola?pageNumber=4&pagePosition=33) |
| 2 | `trash` | Мусорный мешок | [135210991489701](https://create.roblox.com/store/asset/135210991489701/Trash-Bags-Garbage-Rubbish-RP-Bin-Roleplay-Decor?keyword=trash&pageNumber=5&pagePosition=19) |
| 3 | `bell` | Звонок | [105506946654233](https://create.roblox.com/store/asset/105506946654233/Desk-Bell-Office-Reception-Desks-Bells-Ringer-Call) |
| 4 | `bowl` | Миска | [119461172048939](https://create.roblox.com/store/asset/119461172048939/Cat-Bowl-Food-Pet-Dish-Plate-Cats-Water-Model-Foil?pagePosition=686) |
| 5 | `painting` | Картина | [5109258069](https://create.roblox.com/store/asset/5109258069/spirit-painting?pageNumber=0&pagePosition=478) |
| 6 | `fish` | Рыба | [136432719571800](https://create.roblox.com/store/asset/136432719571800/Betta-Fish) |
| 7 | `dumbbell` | Гантеля | [75044615870183](https://create.roblox.com/store/asset/75044615870183/Stud-Dumbbell?pagePosition=718) |
| 8 | `brush` | Туалетный ёршик | [18640720106](https://create.roblox.com/store/asset/18640720106/Toilet-brush?pageNumber=0&pagePosition=978) |
| 9 | `parcel` | Коробка | [73021519290782](https://create.roblox.com/store/asset/73021519290782/Verity-boxs?keyword=box&pageNumber=0&pagePosition=26) |
| 10 | `elfhat` | Шляпа эльфа | [68046627](https://create.roblox.com/store/asset/68046627/Jolly-Elf-Hat-For-Christmas?keyword=clown+cap&pageNumber=0&pagePosition=35) |

## Деревянный ящик

| № | Ключ | Предмет | Референс |
| --- | --- | --- | --- |
| 1 | `flower` | Цветок | [10842648544](https://create.roblox.com/store/asset/10842648544/Flower-Bush?keyword=flower&pageNumber=0&pagePosition=0) |
| 2 | `meteor` | Метеорит | [87463219526197](https://create.roblox.com/store/asset/87463219526197/meteor?pagePosition=38) |
| 3 | `bin` | Урна | [17561363845](https://create.roblox.com/store/asset/17561363845/Trash-Can?pageNumber=0&pagePosition=136) |
| 4 | `computer` | Старый комп | [4555982143](https://create.roblox.com/store/asset/4555982143/Old-Computer?pageNumber=0&pagePosition=622) |
| 5 | `tv` | Ретро ТВ | [12156451086](https://create.roblox.com/store/asset/12156451086/Old-Retro-CRT-TV?pageNumber=0&pagePosition=198) |
| 6 | `fan` | Вентилятор | [12301053735](https://create.roblox.com/store/asset/12301053735/Working-FNAF-Fan?pageNumber=0&pagePosition=252) |
| 7 | `trophy` | Какой-то трофей | [1331624495](https://create.roblox.com/store/asset/1331624495/Trophy?pageNumber=0&pagePosition=981) |
| 8 | `rockart` | Скала картина | [8778226356](https://create.roblox.com/store/asset/8778226356/The-Rock-Painting?keyword=Rock+painting&pageNumber=0&pagePosition=0) |
| 9 | `radio` | Радио | [10838261266](https://create.roblox.com/store/asset/10838261266/Cartoony-Radio) |
| 10 | `camera` | Камера | [13083487307](https://create.roblox.com/store/asset/13083487307/Photo-camera) |

## Сейф

| № | Ключ | Предмет | Референс |
| --- | --- | --- | --- |
| 1 | `gold` | Золотой слиток | [133071893713929](https://create.roblox.com/store/asset/133071893713929/Gold-Bar?pageNumber=0&pagePosition=123) |
| 2 | `dollars` | Доллары | [8835683505](https://create.roblox.com/store/asset/8835683505/Pile-of-money?keyword=money&pageNumber=0&pagePosition=7) |
| 3 | `gpu` | Видеокарта | [117729454919542](https://create.roblox.com/store/asset/117729454919542/Rtx-Founders-Edition-Gpu-Pc-Gaming-Graphics-Setup?keyword=GPU&pageNumber=0&pagePosition=6) |
| 4 | `glasses` | Золотые очки | [133738255248048](https://create.roblox.com/store/asset/133738255248048/Deal-With-It-GOLD?keyword=gold&pageNumber=2&pagePosition=19) |
| 5 | `boombox` | Алмазный магнитофон | [1879144575](https://create.roblox.com/store/asset/1879144575/Diamond-Boombox?keyword=diamond&pageNumber=10&pagePosition=49) |
| 6 | `button` | Серебренная кнопка | [17257298757](https://create.roblox.com/store/asset/17257298757/silver-YouTube-button?keyword=silver&pageNumber=0&pagePosition=13) |
| 7 | `console` | Playstation 5 | [10624070448](https://create.roblox.com/store/asset/10624070448/PS5-BOX?keyword=playstation&pageNumber=0&pagePosition=2) |
| 8 | `phone` | Poco x3 turbo max | [11428924945](https://create.roblox.com/store/asset/11428924945/Phone?keyword=phone&pageNumber=0&pagePosition=0) |
| 9 | `davinci` | Да винчи | [13018552064](https://create.roblox.com/store/asset/13018552064/Painting?pagePosition=877) |
| 10 | `bomb` | Бомба | [99303931506032](https://create.roblox.com/store/asset/99303931506032/Stylized-Bomb) |

## Предметы без референса в Notion

Модели подобраны в Creator Store вручную (стиль разный у разных авторов), в игре ещё не проверены. Названия и состав временные и требуют решения дизайнера.

| Ключ | Модель | Id |
| --- | --- | --- |
| `rover` | athena manned rover | [10548208137](https://create.roblox.com/store/asset/10548208137) |
| `coupe` | 2017 ICVP Viper Prototype | [592583102](https://create.roblox.com/store/asset/592583102) |
| `robot` | Robot | [977950112](https://create.roblox.com/store/asset/977950112) |
| `crateGem` | Quartz Cluster | [121902105720611](https://create.roblox.com/store/asset/121902105720611) |
| `diamond` | Gems | [76729253900643](https://create.roblox.com/store/asset/76729253900643) |
| `core` | reactor arc | [94882963883504](https://create.roblox.com/store/asset/94882963883504) |
| `concept` | Lexus 2036 | [3034409519](https://create.roblox.com/store/asset/3034409519) |
| `anomaly` | Parasite Alien (in a jar) | [130817929237929](https://create.roblox.com/store/asset/130817929237929) |
| `prism` | Crystal Prism | [102197465514279](https://create.roblox.com/store/asset/102197465514279) |
