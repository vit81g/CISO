# SBOM и цепочка поставки

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)

```bash
trivy fs --format cyclonedx --output "$REPORTS/sbom.json" "$PROJECT"
syft "dir:$PROJECT" -o cyclonedx-json > "$REPORTS/syft-sbom.json"
```

Проверить число компонентов, версии, purl, наличие транзитивных и dev-зависимостей. Сопоставить с манифестами, lock-файлами и фактическим образом. Для лицензий:

```bash
trivy fs --scanners license --format json --output "$REPORTS/licenses.json" "$PROJECT"
```

Инвентаризация лицензий не является юридическим заключением. Проверьте происхождение архива, хеш/подпись поставщика, commit, CI/CD-конфигурации, install hooks, незакреплённые версии зависимостей, `.git` и отладочные файлы. Не запускайте неизвестные сборочные сценарии. Для проверки подписи используйте утверждённые ключи и процедуру поставщика.
