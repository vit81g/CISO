#Requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory=$true)][ValidateNotNullOrEmpty()][string]$Title)
$ErrorActionPreference = 'Stop'
$catalogPath = Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'audit') 'checks.json'
$catalog = @(Get-Content -LiteralPath $catalogPath -Raw -Encoding UTF8 | ConvertFrom-Json)
$selected = @($catalog | Where-Object { $_.title -eq $Title })
if ($selected.Count -ne 1) { throw 'Provide the exact title of one rule from the catalog.' }
$rule = $selected[0]
if ($rule.mode -ne 'registry_numeric' -or $rule.registry[0].expected.operator -ne 'eq' -or $rule.registry[0].observed_type -ne 'DWORD') {
    throw 'No unambiguous DWORD equality remediation plan available; use the rule documentation.'
}
$entry = $rule.registry[0]
[pscustomobject]@{
    Rule = $rule.title
    Documentation = $rule.documentation
    RegistryPath = 'HKLM:\' + $entry.key
    ValueName = $entry.name
    TargetValue = $entry.expected.values[0]
    ReferenceType = 'DWORD (observed reference format; verify ADMX/policy)'
    RegistryView = '64-bit'
    Action = 'Review governing GPO or local policy; no changes performed.'
    Backup = 'Record existing value, type and presence; prepare rollback before changing.'
    Verification = 'Run the read-only audit again and verify effective policy.'
}
