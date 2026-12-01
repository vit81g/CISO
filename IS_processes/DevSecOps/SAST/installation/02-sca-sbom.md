# Установка SCA и SBOM

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)

## Trivy


Для Debian/Ubuntu официальный репозиторий; на Kali проверить совместимость пакета или использовать официальный релиз для своей архитектуры.

```bash
curl -fsSL https://aquasecurity.github.io/trivy-repo/deb/public.key \
  | sudo gpg --dearmor -o /usr/share/keyrings/trivy.gpg
printf '%s\n' 'deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main' \
  | sudo tee /etc/apt/sources.list.d/trivy.list
sudo apt update
sudo apt install -y trivy
trivy --version
```

При необходимости скачать пакет из [официальных релизов](https://github.com/aquasecurity/trivy/releases), проверить контрольную сумму и установить через `sudo apt install ./ИМЯ_ПАКЕТА.deb`.


## Retire.js


Установить в пользовательский каталог, вне исследуемого проекта:

```bash
npm install --global --prefix "$HOME/.local" retire
export PATH="$HOME/.local/bin:$PATH"
retire --version
retire --help
```

Не использовать `sudo npm install -g`, если установка возможна без административных прав. Для повторяемости согласовать конкретную версию пакета (`retire@ВЕРСИЯ`).


## Python

```bash
pipx install pip-audit
pip-audit --version
```

## OSV-Scanner и Syft

Загрузите бинарные файлы для своей архитектуры из [OSV-Scanner](https://github.com/google/osv-scanner/releases) и [Syft](https://github.com/anchore/syft/releases), проверьте подписи/хеши и установите в `~/.local/bin`. Проверьте `osv-scanner --version` и `syft version`. Примеры рассчитаны на OSV-Scanner 2.x.
