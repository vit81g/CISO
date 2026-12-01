# Собранный frontend и Source Map

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)


Для скомпилированного frontend проверить наличие `.js.map`:

```bash
find "$PROJECT" -type f -name '*.js.map' -not -path '*/node_modules/*'
```

Извлечь `sourcesContent` в отдельную папку, сохраняя соответствие исходному пути в манифесте. Скрипт не выполняет код проекта, не использует исходные пути для записи и пропускает символические ссылки.

```bash
python3 "$GUIDE_ROOT/scripts/extract-sourcemaps.py"
```

Скрипт рассчитан на обычные Source Map с `sourcesContent`, не на индексированные карты с `sections`. Повторный запуск лучше выполнять в новой пустой рабочей области.

```bash
find "$EXTRACTED" -type f -exec sha256sum {} + | awk '{print $1}' | sort -u | wc -l
semgrep scan --config p/javascript --config p/typescript --config p/security-audit \
  --metrics=off --json --output "$REPORTS/semgrep-frontend.json" "$EXTRACTED"
gitleaks dir "$EXTRACTED" --redact=100 --report-format json \
  --report-path "$REPORTS/gitleaks-frontend.json"
```

Извлечённый код может содержать сторонние библиотеки, дубликаты и секреты. Количество файлов не равно количеству уникальных исходников. Не публиковать рабочий каталог.
## Retire.js


Введите сами каталог frontend (можно указать весь проект):

```bash
read -r -p 'Введите путь к frontend или всему проекту: ' FRONTEND
FRONTEND=$(realpath -e -- "$FRONTEND")
retire --path "$FRONTEND" --outputformat json \
  --outputpath "$REPORTS/retirejs.json"
jq '{version,errors,messages,findings:(.data|length)}' "$REPORTS/retirejs.json"
```

Если появляется `ECONNRESET` при загрузке базы, получить базу на доверенной машине, перенести её в рабочую область и использовать локальный файл. Для версии 6.1.2 в рассмотренном примере использовалась база `jsrepository-v5.json`:

```bash
curl -fL https://raw.githubusercontent.com/RetireJS/retire.js/master/repository/jsrepository-v5.json \
  -o "$WORK/db/jsrepository-v5.json"
jq -e 'type == "object"' "$WORK/db/jsrepository-v5.json" >/dev/null
retire --path "$FRONTEND" --jsrepo "$WORK/db/jsrepository-v5.json" \
  --outputformat json --outputpath "$REPORTS/retirejs.json"
```

При другой версии сверить имя и формат базы с документацией. Проверить успешность скачивания и свежесть базы. Пустой `data` при наличии `errors` не означает отсутствия уязвимостей.
Для повторной проверки используйте новую пустую рабочую область. Скрипт: `python3 "$GUIDE_ROOT/scripts/extract-sourcemaps.py"`. Он создаёт манифест, ограничивает размер одной карты и общий объём извлечения, не следует по симлинкам каталогов.
