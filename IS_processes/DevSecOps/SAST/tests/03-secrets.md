# Поиск секретов

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)


```bash
gitleaks dir "$PROJECT" --redact=100 \
  --report-format json --report-path "$REPORTS/gitleaks.json"
```

Если обнаружен Git-репозиторий, проверить также историю (не выполнять checkout, pull и другие операции изменения проекта):

```bash
if [[ -d "$PROJECT/.git" || -f "$PROJECT/.git" ]]; then
  gitleaks git "$PROJECT" --redact=100 \
    --report-format json --report-path "$REPORTS/gitleaks-history.json"
fi
```

Для старых версий при отсутствии команды `dir`:

```bash
gitleaks detect --source "$PROJECT" --no-git --redact \
  --report-format json --report-path "$REPORTS/gitleaks.json"
```

Код завершения 1 по умолчанию может означать обнаружение секретов. Проверять журнал и наличие корректного JSON. `--redact` не заменяет проверку содержимого отчёта перед передачей.

```bash
jq 'length' "$REPORTS/gitleaks.json"
jq -r '.[].RuleID' "$REPORTS/gitleaks.json" | sort | uniq -c | sort -nr
jq 'map({RuleID,Description,File,StartLine,EndLine,StartColumn,EndColumn,Entropy})' \
  "$REPORTS/gitleaks.json" > "$REPORTS/gitleaks-sanitized.json"
```

Правило `generic-api-key` обозначает потенциальный секрет, а не доказательство действительности ключа. Проверять контекст локально, не использовать обнаруженные секреты для входа в системы.
## Дополнительная проверка Trivy

```bash
trivy fs --scanners secret --format json --output "$REPORTS/trivy-secrets.json" "$PROJECT"
```


### 12.1. Проверка корректности закрытых ключей без их вывода

```bash
read -r -p 'Введите путь к первому PEM-ключу: ' KEY1
read -r -p 'Введите путь ко второму PEM-ключу: ' KEY2
openssl pkey -in "$KEY1" -check -noout
openssl pkey -in "$KEY2" -check -noout
```

`Key is valid` означает структурную/криптографическую корректность ключа, но не подтверждает его применение или действительность сертификата.

### 12.2. Сравнение ключей по отпечаткам открытой части

```bash
( set -o pipefail; openssl pkey -in "$KEY1" -pubout -outform DER | sha256sum )
( set -o pipefail; openssl pkey -in "$KEY2" -pubout -outform DER | sha256sum )
```

Сравнивать только при успешном завершении обеих команд. Одинаковые отпечатки указывают на одну пару; разные — на разные пары.

### 12.3. Проверка сертификата и соответствия ключу

```bash
read -r -p 'Введите путь к сертификату PEM/CRT: ' CERT
openssl x509 -in "$CERT" -noout -subject -issuer -dates -ext subjectAltName
( set -o pipefail; openssl x509 -in "$CERT" -pubkey -noout | openssl pkey -pubin -outform DER | sha256sum )
```

Сравнить отпечаток с предыдущим результатом. Отсутствие сертификата в дистрибутиве не доказывает, что соответствующий ключ нигде не используется. Отдельно проверить файлы ACME `private_key.json` и настройки Certbot, не выводя их содержимое в отчёт.

### 12.4. Сравнение секретов в конфигурациях без раскрытия значений

Пример сравнивает выбранные строки целиком после удаления пробелов по краям; это не полноценный парсер YAML.

```bash
python3 - <<'PY'
from pathlib import Path
from itertools import combinations
values = []
while True:
    path = input('Введите путь к конфигурации (Enter — завершить): ').strip()
    if not path:
        break
    try:
        n = int(input('Введите номер строки: '))
        lines = Path(path).read_text(encoding='utf-8').splitlines()
        if not 1 <= n <= len(lines):
            raise ValueError('номер строки вне диапазона')
        values.append((path, n, lines[n-1].strip()))
    except (OSError, ValueError, IndexError) as e:
        print(f'Ошибка: {type(e).__name__}')
for (a, an, av), (b, bn, bv) in combinations(values, 2):
    print(f'{a}:{an} | {b}:{bn} | ' + ('IDENTICAL' if av == bv else 'DIFFERENT'))
PY
```

Для проверки срабатываний в Source Map изучить локально соответствующий исходник после извлечения по разделу 7. Не переносить действующие значения в отчёт. При обнаружении реальных секретов инициировать ротацию и проверку журналов использования, а также разделение секретов сред.
