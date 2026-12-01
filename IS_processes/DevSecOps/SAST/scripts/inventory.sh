#!/usr/bin/env bash
set -eu
: "${PROJECT:?Сначала source scripts/init-workspace.sh}"
: "${REPORTS:?Нет каталога отчётов}"
[[ -d "$PROJECT" && -d "$REPORTS" && "$PROJECT" != / ]] || exit 1
[[ "$(realpath -e "$REPORTS")/" != "$(realpath -e "$PROJECT")/"* ]] || exit 1
find "$PROJECT" -type f -printf '%P\n' > "$REPORTS/file-list.txt"
find "$PROJECT" -type f -printf '%f\n' | awk -F. 'NF>1 {print tolower($NF)}' | sort | uniq -c | sort -nr > "$REPORTS/extensions.txt"
if command -v tree >/dev/null; then tree -L 3 -I 'node_modules|.git' "$PROJECT" > "$REPORTS/tree.txt"; fi
{
  date -Is
  printf 'Project: %s\n' "$PROJECT"
  du -sh -- "$PROJECT"
  for tool in trivy semgrep bandit ruff retire clamscan openssl osv-scanner syft pip-audit checkov hadolint; do
    if command -v "$tool" >/dev/null; then "$tool" --version || true; else printf '%s: not installed\n' "$tool"; fi
  done
  if command -v gitleaks >/dev/null; then gitleaks version || true; fi
} > "$REPORTS/tool-versions.txt" 2>&1
