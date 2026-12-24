# Студия игр: навык sanlingamedev для Claude, ChatGPT и Antigravity

Навык для детских уроков программирования. Ребёнок 6–10 лет вместе со взрослым за один урок делает в Claude свою первую браузерную игру. Можно выбрать одну из пяти игр: обжора, прыгун, летун, ловилка или бегун. Герой, предметы и мир собираются из эмодзи, и ничего не нужно устанавливать на компьютер.

Для учеников 10–16 лет в навыке три игры. «Турбо-Завтрак» — 3D-гонки заводных машинок по кухонному столу: игра для браузера в одном файле, собирается за 8 этапов. «Тсс! Кот спит» — вторая игра, 3D-прятки мышонка от спящего кота, тоже один файл для браузера, 6 этапов. «Неон-гонки» — гонки в движке Godot за 7 этапов.

## Как установить в Claude

### Проще всего: попросить Claude

1. В [claude.ai](https://claude.ai) откройте Settings › Capabilities и включите **Create and edit files**.
2. Откройте новый чат и отправьте:

   ```
   Установи мне навык Студии игр.
   1. Скачай репозиторий: git clone https://github.com/icarusastana-ctrl/sanlingamedev
   2. Ничего в нём не меняй. Отдай мне файлом sanlingamedev.skill из этой папки, чтобы я сохранил навык.
   ```

3. Claude покажет файл `sanlingamedev.skill`. Нажмите под ним **Сохранить навык** (Save skill).
4. Проверьте в Customize › Skills, что навык **sanlingamedev** включён.

Claude не может сам менять настройки аккаунта, поэтому последнее нажатие всегда делает владелец аккаунта.

### Вручную

1. Скачайте файл [sanlingamedev.skill](sanlingamedev.skill) (кнопка Download на странице файла).
2. В Claude откройте Customize › Skills › **+** › Upload a skill и выберите этот файл. Если окно его не принимает, переименуйте файл в `sanlingamedev.zip`.

## ChatGPT

В обычном ChatGPT навык на аккаунт не ставится, поэтому архив прикрепляют прямо в чат.

1. Скачайте [sanlingamedev.skill](sanlingamedev.skill) и переименуйте в `sanlingamedev.zip`.
2. Откройте новый чат, перетащите в него архив и отправьте:

   ```
   Это навык Студии игр SANLIN: правила урока и заготовки игр.
   1. Распакуй архив sanlingamedev.zip у себя.
   2. Прочитай файл sanlingamedev/SKILL.md и дальше в этом чате веди урок строго по нему.
   3. Пока ничего не собирай. Ответь «Навык готов» и жди мой заказ.
   ```

3. Весь урок идёт в этом чате. В новом чате архив и промпт отправляют заново.

В ChatGPT Business, Edu и Enterprise навык можно установить один раз: Plugins → Plugin Directory → Skills → Add → Upload from your computer.

## Antigravity

Откройте новый разговор и отправьте:

```
Установи мне навык Студии игр SANLIN.
1. Скачай репозиторий https://github.com/icarusastana-ctrl/sanlingamedev (git clone, а если git нет, скачай zip-архив ветки main и распакуй).
2. Скопируй из него папку sanlingamedev в мои глобальные навыки Antigravity: ~/.gemini/config/skills/sanlingamedev
3. Ничего в файлах не меняй. Проверь, что в этой папке лежит SKILL.md, и напиши «Навык установлен».
```

Навык заработает в следующем новом разговоре. Вручную: положите папку `sanlingamedev` в `.gemini/config/skills` в папке пользователя.

## Что внутри

- `sanlingamedev.skill`: готовый навык одним файлом (zip-архив с папкой `sanlingamedev`).
- `sanlingamedev/SKILL.md`: правила урока для ИИ. В разделе «Где ты работаешь» написано, как отдавать игру в Claude, ChatGPT и Antigravity.
- `sanlingamedev/templates/`: пять проверенных игр-шаблонов для младших.
- `sanlingamedev/templates/turbo-zavtrak/`: восемь этапов «Турбо-Завтрака», движок `dvizhok.js` и сборщик `sobrat.py`, который складывает этап в один файл. `sobrat.ps1` — тот же сборщик для Windows без Python.
- `sanlingamedev/templates/tss-kot-spit/`: шесть этапов игры «Тсс! Кот спит», тот же движок и свой сборщик `sobrat.py` / `sobrat.ps1`.
- `sanlingamedev/templates/neon-gonki/`: семь этапов «Неон-гонок» для Godot.
- `sanlingamedev/references/new-ideas.md`: рецепты для детских идей.
- `sanlingamedev/references/turbo.md`, `sanlingamedev/references/tss.md` и `sanlingamedev/references/godot.md`: правила уроков для старшей группы.
