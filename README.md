# Студия игр: навык sanlingamedev для Claude

Навык для детских уроков программирования. Ребёнок 6–10 лет вместе со взрослым за один урок делает в Claude свою первую браузерную игру. Можно выбрать одну из пяти игр: обжора, прыгун, летун, ловилка или бегун. Герой, предметы и мир собираются из эмодзи, и ничего не нужно устанавливать на компьютер.

Для учеников 10–16 лет в навыке две игры. «Турбо-Завтрак» — 3D-гонки заводных машинок по кухонному столу: игра для браузера в одном файле, собирается за 8 этапов. «Неон-гонки» — гонки в движке Godot за 7 этапов.

## Как установить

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

## Что внутри

- `sanlingamedev.skill`: готовый навык одним файлом (zip-архив с папкой `sanlingamedev`).
- `sanlingamedev/SKILL.md`: правила урока для Claude.
- `sanlingamedev/templates/`: пять проверенных игр-шаблонов для младших.
- `sanlingamedev/templates/turbo-zavtrak/`: восемь этапов «Турбо-Завтрака», движок `dvizhok.js` и сборщик `sobrat.py`, который складывает этап в один файл.
- `sanlingamedev/templates/neon-gonki/`: семь этапов «Неон-гонок» для Godot.
- `sanlingamedev/references/new-ideas.md`: рецепты для детских идей.
- `sanlingamedev/references/turbo.md` и `sanlingamedev/references/godot.md`: правила уроков для старшей группы.
