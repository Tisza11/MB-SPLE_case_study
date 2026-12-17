param(
    [Parameter(Mandatory)]
    [string]$Path
)

$ErrorActionPreference = 'Stop'

$seen = @{}
$requirements = foreach ($line in Get-Content -LiteralPath $Path -Encoding UTF8) {
    # Requirement rows start with an ACC identifier in the first table cell.
    if ($line -notmatch '^\s*\|\s*`?(ACC-\d+)\b') {
        continue
    }

    $id = $Matches[1]

    if ($line -notmatch '^\s*\|\s*`?(ACC-\d+)`?\s*\|\s*`([^`]+)`\s*\|') {
        throw "Cannot read the applicability predicate for $id."
    }

    $predicate = $Matches[2].Trim()
    if ($seen.ContainsKey($id)) {
        throw "Duplicate requirement ID in the baseline: $id"
    }
    $seen[$id] = $true

    [pscustomobject]@{
        RequirementId = $id
        Applicability = $predicate
    }
}

if ($seen.Count -eq 0) {
    throw "No ACC requirement rows found in $Path."
}

$requirements | Sort-Object { [int]$_.RequirementId.Substring(4) }