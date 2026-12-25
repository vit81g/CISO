#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateNotNullOrEmpty()][string]$OutputDirectory,
    [string]$Profile,
    [switch]$IncludeValues
)
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'This audit requires Windows.' }
if (-not [Environment]::Is64BitOperatingSystem) { throw 'This catalog requires the 64-bit registry view.' }
$catalog = @(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'checks.json') -Raw -Encoding UTF8 | ConvertFrom-Json)
if ($Profile) { $catalog = @($catalog | Where-Object { $_.profiles -contains $Profile }) }
if ($catalog.Count -eq 0) { throw 'No matching rules. Check the profile name.' }
$run = Join-Path $OutputDirectory ('audit-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run -Force | Out-Null
$baseKey = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine,[Microsoft.Win32.RegistryView]::Registry64)
try {
    $results = @(
        foreach ($rule in $catalog) {
            $status = 'Review'
            $reason = 'Manual review required; full criterion not available.'
            $actual = $null
            $path = $null
            $name = $null
            $expected = $null
            if ($rule.mode -eq 'registry_numeric') {
                $entry = $rule.registry[0]
                $path = 'HKLM:\' + $entry.key
                $name = $entry.name
                $expected = $entry.expected.operator + ' ' + ($entry.expected.values -join ', ')
                $sub = $null
                try {
                    $sub = $baseKey.OpenSubKey([string]$entry.key, $false)
                    if ($null -eq $sub -or $sub.GetValueNames() -notcontains $name) {
                        $status = 'Unknown'
                        $reason = 'Key or value is absent; effective defaults not evaluated.'
                    } else {
                        $kind = $sub.GetValueKind($name)
                        $value = $sub.GetValue($name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                        if ($kind -ne [Microsoft.Win32.RegistryValueKind]::DWord -and $kind -ne [Microsoft.Win32.RegistryValueKind]::QWord) {
                            $status = 'Unknown'
                            $reason = 'Value is not an integer registry type.'
                        } elseif ($entry.observed_type -eq 'DWORD' -and $kind -ne [Microsoft.Win32.RegistryValueKind]::DWord) {
                            $status = 'Unknown'
                            $reason = 'Registry kind differs from the observed reference format.'
                        } elseif ($null -eq $value -or [long]$value -lt 0) {
                            $status = 'Unknown'
                            $reason = 'No usable non-negative integer.'
                        } else {
                            $v = [long]$value
                            $low = [long]$entry.expected.values[0]
                            $matched = switch ($entry.expected.operator) {
                                'eq'    { $v -eq $low; break }
                                'min'   { $v -ge $low; break }
                                'max'   { $v -le $low; break }
                                'range' { ($v -ge $low -and $v -le [long]$entry.expected.values[1]); break }
                                default { throw 'Unsupported comparison operator.' }
                            }
                            $status = if ($matched) { 'Match' } else { 'Mismatch' }
                            $reason = 'Explicit registry value only; effective policy and applicability not evaluated.'
                            if ($IncludeValues) { $actual = $v }
                        }
                    }
                } catch {
                    $status = 'Unknown'
                    $reason = 'Registry read or comparison error.'
                } finally {
                    if ($null -ne $sub) { $sub.Dispose() }
                }
            }
            [pscustomobject]@{
                Rule = $rule.title
                Documentation = $rule.documentation
                Profiles = $rule.profiles -join '; '
                ObjectTypes = $rule.object_types -join '; '
                Status = $status
                Path = $path
                Name = $name
                Expected = $expected
                Observed = $actual
                Note = $reason
            }
        }
    )
} finally { $baseKey.Dispose() }
$results | Export-Csv -LiteralPath (Join-Path $run 'results.csv') -Encoding UTF8 -NoTypeInformation
ConvertTo-Json -InputObject $results -Depth 5 | Set-Content -LiteralPath (Join-Path $run 'results.json') -Encoding UTF8
$results | Group-Object Status | Select-Object Name,Count | Format-Table -AutoSize
Write-Host "Reports: $run"
