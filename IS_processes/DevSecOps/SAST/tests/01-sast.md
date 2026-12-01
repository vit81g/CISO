# SAST — статический анализ

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)

SAST анализирует собственный код. Не путать с SCA. [Установка](../installation/01-sast.md).

## Универсальный Semgrep

```bash
semgrep scan --config p/security-audit --config p/owasp-top-ten \
  --exclude node_modules --exclude .venv --exclude venv \
  --metrics=off --json --output "$REPORTS/semgrep.json" "$PROJECT" \
  2> "$REPORTS/semgrep-stderr.log"
```

Для JS/TS дополнительно `--config p/javascript --config p/typescript`, для Python — `--config p/python`. Наборы правил registry требуют сетевого доступа; для закрытого анализа используйте локально проверенные YAML-правила и изоляцию сети. Проверить доступность packs и параметры через `semgrep scan --help`.

```bash
jq '{findings:(.results|length),errors:.errors,scanned:(.paths.scanned|length)}' "$REPORTS/semgrep.json"
jq -r '.results[] | [.extra.severity,.check_id,.path,.start.line] | @tsv' "$REPORTS/semgrep.json" > "$REPORTS/semgrep-summary.tsv"
```

Проверять игнорируемые файлы, крупные/minified файлы, stderr и охват. ERROR/WARNING не эквивалентны CVSS. Анализ исходников и build-артефактов различается; не считать одинаковую строку в source и build двумя независимыми дефектами.

## Специализация по языкам

| Язык | Инструкция |
|---|---|
| Python | [Bandit, Ruff, Pysa, CodeQL](languages/python.md) |
| JavaScript / TypeScript | [Semgrep, Bearer](languages/javascript.md) |
| Java | [SpotBugs + FindSecBugs](languages/java.md) |
| C / C++ | [Cppcheck, Flawfinder](languages/c-cpp.md) |
| Go | [Gosec](languages/go.md) |
| Ruby / PHP / .NET / Rust / Shell | [Другие языки](languages/other.md) |

Дополнительные инструменты не гарантируют независимое покрытие; выбирайте по технологии, а не по количеству сканеров. Проверять пользовательский ввод → валидация → опасная операция, авторизацию и бизнес-логику вручную.
