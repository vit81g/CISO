# DAST и runtime

[← Главная](../README.md) · [Подготовка](../tests/00-preparation.md)

На Kali при доступности пакетов:

```bash
sudo apt install -y zaproxy burpsuite tcpdump wireshark strace iproute2
```

Альтернатива ZAP — [официальный контейнер](https://www.zaproxy.org/docs/docker/) на заранее подготовленном Docker-хосте. Образ должен быть согласован и закреплён по digest. Доступ к Docker daemon — привилегированный; не предоставляйте его тестируемому приложению.

Nuclei: скачать официальный релиз из [ProjectDiscovery](https://github.com/projectdiscovery/nuclei/releases), проверить контрольные суммы, установить в пользовательский PATH. Проверить `nuclei -version`. Шаблоны из [nuclei-templates](https://github.com/projectdiscovery/nuclei-templates) загрузить отдельно и отобрать согласованные проверки. Не включать шаблоны выполнения кода, headless или внешние callback без отдельного согласования.

Для других ОС: [ZAP](https://www.zaproxy.org/download/), [Burp Suite Community](https://portswigger.net/burp/communitydownload).
