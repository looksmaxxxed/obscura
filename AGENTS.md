# Правила проекта

- `README.md` — только общие сведения о проекте и быстрый старт; не добавляй журналы, отчёты о задачах, разовые команды, внутренние инструкции и детали реализации.
- Сохраняй атрибуцию прежнего прототипа Terrifying Hooded Horror Woman — Purple.Point (`PurplePoint`), CC BY 4.0: источник, лицензию и описание изменений в `README.md` и `application/copyright` в `export_presets.cfg`. Она не относится к текущему авторскому Смотрителю.

## Неочевидные связи
- `scenes/chapel.tscn` — пустой корень со `scripts/chapel.gd`; сборка сцены и регистрация ввода находятся в этом скрипте.
- Корень работает в `PROCESS_MODE_ALWAYS`: сохраняй обработку Esc и явные ограничения обновлений при паузе, остановку и продолжение анимации.
- `CardTarget_*` неподвижны на исходных местах карт: не вкладывай их в анимируемые карты; повторное ЛКМ без движения мыши должно вернуть выбранную карту.
- `NativeUI` (слой 10) должен оставаться выше `SceneFinish` (слой 5), вне постобработки сцены.
- `art/.gdignore` исключает исходники из импорта Godot; источник рабочего `assets/warden.glb` — `art/warden.py`.
- Для `assets/warden.glb` обязателен один `AnimationPlayer` с циклическим клипом `Idle`, который замирает на паузе и продолжается с прежней позиции.
- Маркеры `Flame_*` создаёт `art/chapel.py`; по ним `scripts/chapel.gd` размещает огонь и свет.
- `scripts/generate_assets.gd` перезаписывает SVG в `assets/cards/` и WAV в `assets/audio/`; синхронизируй `CARD_NAMES` с `scripts/chapel.gd`.

## Команды macOS
Все команды выполняй из корня; импорт обязателен после смены ассетов, экспорт требует шаблонов Godot 4.8 и существующего `build/`.
```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT" --headless --path . --editor --import
"$GODOT" --path .
"$GODOT" --headless --path . --export-debug macOS build/Obscura.app
```
Необязательная регенерация (после неё выполни импорт выше); Blender запускай только фоновым отдельным процессом:
- SVG/WAV: `"$GODOT" --headless --path . --script scripts/generate_assets.gd`
- Часовня: `/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 1 --python art/chapel.py`
- Смотритель: `/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 1 --python art/warden.py`
После запуска через Godot MCP вызови `stop_project` до экспорта; не оставляй автозагрузку `_McpInputReceiver` в `project.godot`.
