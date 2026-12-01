# Установка Secrets и IaC

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)

## Gitleaks


```bash
sudo apt install -y gitleaks
gitleaks version
gitleaks dir --help
```

Если пакет отсутствует или не поддерживает `dir` / `git`, использовать [официальные релизы Gitleaks](https://github.com/gitleaks/gitleaks/releases), проверить контрольную сумму, извлечь бинарный файл и установить его в `~/.local/bin` либо `/usr/local/bin`.


## Checkov и Hadolint

```bash
pipx install checkov
checkov --version
```

Hadolint: загрузите проверенный бинарный релиз из [официального репозитория](https://github.com/hadolint/hadolint/releases), установите в `~/.local/bin`, проверьте `hadolint --version`. Trivy устанавливается по [инструкции SCA](02-sca-sbom.md).
