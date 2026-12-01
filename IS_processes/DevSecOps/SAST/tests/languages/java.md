# Java — SpotBugs + Find Security Bugs

[← SAST](../01-sast.md) · [Установка](../../installation/01-sast.md)

Semgrep по исходникам:

```bash
semgrep scan --config p/java --config p/security-audit --metrics=off --json --output "$REPORTS/semgrep-java.json" "$PROJECT"
```

SpotBugs анализирует байткод. Если есть готовые проверяемые JAR/class-файлы, укажите их и совместимый плагин Find Security Bugs:

```bash
read -r -p 'Введите путь к JAR или каталогу class: ' BYTECODE
read -r -p 'Введите путь к JAR плагина FindSecBugs: ' FSB
spotbugs -textui -pluginList "$FSB" -xml:withMessages -output "$REPORTS/spotbugs.xml" "$BYTECODE"
```

Проверить CLI конкретного релиза и classpath. Не запускать Maven/Gradle сборку неизвестного проекта на машине анализа; при необходимости отдельная sandbox. Проверять Spring Security, JPA/SQL, десериализацию, XML/XXE, SSRF и контроль ролей.
