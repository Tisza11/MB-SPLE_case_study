param(
    [Parameter(Mandatory)]
    [AllowEmptyCollection()]
    [string[]]$SelectedFeatures
)

$ErrorActionPreference = 'Stop'

$rulesPath = Join-Path $PSScriptRoot 'parameter_rules.json'
$definition = Get-Content -LiteralPath $rulesPath -Raw | ConvertFrom-Json

if ($definition.parameter -cne 'RestartPolicy') {
    throw "Expected RestartPolicy in $rulesPath."
}

$matchingRules = @(
    foreach ($rule in $definition.rules) {
        $matchesRule = $true

        foreach ($condition in $rule.when.PSObject.Properties) {
            if ($condition.Value -isnot [bool]) {
                throw "Expected a Boolean condition for $($condition.Name) in $($rule.id)."
            }

            $isSelected = $SelectedFeatures -ccontains $condition.Name
            if ($isSelected -ne $condition.Value) {
                $matchesRule = $false
                break
            }
        }

        if ($matchesRule) {
            $rule
        }
    }
)

if ($matchingRules.Count -ne 1) {
    throw "Expected one matching RestartPolicy rule, found $($matchingRules.Count)."
}

[pscustomobject]@{
    RuleId        = $matchingRules[0].id
    RestartPolicy = $matchingRules[0].value
}