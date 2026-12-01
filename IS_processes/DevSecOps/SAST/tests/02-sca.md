# SCA — анализ зависимостей

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)


Trivy не является полноценным SAST-сканером. Уязвимости зависимостей (SCA) и ошибки собственного кода необходимо учитывать раздельно.

```bash
trivy fs --scanners vuln,secret,misconfig,license "$PROJECT"
```

Отдельные отчёты:

```bash
trivy fs --scanners vuln --severity HIGH,CRITICAL \
  --format table --output "$REPORTS/critical-high.txt" "$PROJECT"

trivy fs --scanners vuln --include-dev-deps \
  --format json --output "$REPORTS/vulnerabilities.json" "$PROJECT"

trivy fs --scanners secret \
  --format table --output "$REPORTS/secrets.txt" "$PROJECT"

trivy fs --scanners secret \
  --format json --output "$REPORTS/secrets.json" "$PROJECT"

trivy fs --scanners misconfig \
  --format table --output "$REPORTS/misconfig.txt" "$PROJECT"

trivy fs --scanners license \
  --format json --output "$REPORTS/licenses.json" "$PROJECT"

trivy fs --format cyclonedx \
  --output "$REPORTS/sbom.json" "$PROJECT"
```

### Анализ результатов

```bash
jq '[.Results[]?.Vulnerabilities[]?] | group_by(.Severity) | map({severity: .[0].Severity, count: length})' \
  "$REPORTS/vulnerabilities.json"
jq '[.Results[]?.Vulnerabilities[]?.VulnerabilityID] | unique | length' \
  "$REPORTS/vulnerabilities.json"
jq -r '.Results[]? | .Target as $f | .Secrets[]? | [$f,.RuleID,.Severity,.Title,.StartLine] | @tsv' \
  "$REPORTS/secrets.json"
```

Количество находок и уникальных CVE различается. `fixed` в отчёте означает наличие исправления, а не обновление исследуемого проекта. Для приоритизации проверять фактическое использование библиотек и доступность уязвимых функций. Отдельно учитывать зависимости разработки.
## OSV-Scanner 2.x

```bash
osv-scanner scan source --recursive --format json "$PROJECT" > "$REPORTS/osv-scanner.json"
```

Онлайн-режим может передавать сведения о зависимостях; для закрытого ПО заранее подготовить поддерживаемые offline-базы. См. `osv-scanner scan source --help`.

## pip-audit для Python

Для полностью зафиксированного requirements-файла:

```bash
read -r -p 'Введите путь к проверенному requirements.txt: ' REQUIREMENTS
pip-audit -r "$REQUIREMENTS" --no-deps --disable-pip -f json -o "$REPORTS/pip-audit.json"
```

Сначала убедитесь, что файл содержит только зафиксированные пакеты и не содержит неожиданных URL, VCS, локальных путей или инструкций. Для неполного списка нужен безопасный процесс разрешения зависимостей в sandbox. Аудит может передавать имена и версии пакетов сервису уязвимостей. Для JS frontend см. [отдельную инструкцию](07-frontend.md).
