# IaC и контейнеры

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)

[Установка](../installation/03-secrets-iac.md).

```bash
trivy fs --scanners misconfig --format json --output "$REPORTS/misconfig.json" "$PROJECT"
checkov -d "$PROJECT" --output json > "$REPORTS/checkov.json"
```

Checkov может выполнять сетевые обращения; для закрытого анализа используйте изолированный контур и локальные правила. Dockerfile — выбрать конкретный файл:

```bash
read -r -p 'Введите путь к Dockerfile: ' DOCKERFILE
hadolint --format json "$DOCKERFILE" > "$REPORTS/hadolint.json"
```

Для уже полученного и доверенно идентифицированного образа (не запускать его):

```bash
read -r -p 'Введите имя или digest локального образа: ' IMAGE
trivy image --image-src docker --scanners vuln,secret,misconfig --format json --output "$REPORTS/image.json" "$IMAGE"
```

Не подключайте Docker socket к исследуемому приложению. Проверить effective USER, privileged, capabilities, host network/PID, mounts, read-only root FS, ресурсы, секреты ENV/ARG, публикацию портов, сетевую сегментацию. Для Kubernetes — RBAC, securityContext, NetworkPolicy, секреты, публичные Service/Ingress. Срабатывание по Dockerfile не доказывает фактические привилегии запущенного контейнера.
