# Python — Bandit, Ruff, Semgrep

[← SAST](../01-sast.md) · [Установка](../../installation/01-sast.md)

## Bandit

```bash
bandit -r "$PROJECT" -x '*/.venv/*,*/venv/*,*/.git/*' -f json -o "$REPORTS/bandit.json"
bandit -r "$PROJECT" -x '*/.venv/*,*/venv/*,*/.git/*' -ll -f txt -o "$REPORTS/bandit-medium-high.txt"
```

`-ll` — Medium и High; `-lll -iii` — High severity и High confidence. Для отчёта полного охвата не ограничивать severity. Код 1 может означать находки; проверять ошибки, исключения и метрики.

```bash
jq '{findings:(.results|length),errors:.errors,metrics:.metrics._totals}' "$REPORTS/bandit.json"
jq -r '.results[] | [.issue_severity,.issue_confidence,.test_id,.filename,.line_number] | @tsv' "$REPORTS/bandit.json"
```

| Правила | Пример проверки |
|---|---|
| B105–B107 | Встроенные пароли |
| B201 | Flask debug |
| B301, B506 | Pickle, YAML |
| B307 | eval |
| B324, B311 | Хеширование, случайные числа |
| B501 | TLS verify=False |
| B602 | subprocess с shell=True |
| B608 | SQL Injection |

## Ruff

```bash
ruff check --isolated --select S --output-format json "$PROJECT" > "$REPORTS/ruff-security.json"
```

Ruff частично дублирует Bandit. Для сравнения охвата проверить список файлов и исключения. Не применять `--fix` к оригиналу.

## Semgrep

```bash
semgrep scan --config p/python --config p/security-audit --exclude .venv --exclude venv --metrics=off --json --output "$REPORTS/semgrep-python.json" "$PROJECT"
```

## Углублённый анализ

Pysa требует моделей source/sink и окружения проекта: [Quickstart](https://pyre-check.org/docs/pysa-quickstart/). Настраивать на отдельной копии. CodeQL использовать только при наличии права на анализ закрытого ПО:

```bash
codeql database create "$WORK/codeql-python" --language=python --source-root="$PROJECT"
codeql database analyze "$WORK/codeql-python" codeql/python-queries --format=sarif-latest --output="$REPORTS/codeql-python.sarif"
```

Проверить доступность query pack, версию CLI и условия лицензии. Для SCA — [pip-audit](../02-sca.md). Ручная проверка: Django/Flask/FastAPI auth, зависимости, SQL/ORM, шаблоны, SSRF, сериализация, secret settings, debug, файловые операции.
