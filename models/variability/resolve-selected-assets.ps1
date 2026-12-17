param(
    [Parameter(Mandatory)]
    [string]$MapPath,

    [Parameter(Mandatory)]
    [string]$CatalogPath,

    [AllowEmptyCollection()]
    [string[]]$SelectedFeatures = @()
)

$ErrorActionPreference = 'Stop'

$map = Get-Content -LiteralPath $MapPath -Raw | ConvertFrom-Json

$catalog = New-Object System.Xml.XmlDocument
$catalog.XmlResolver = $null
$catalog.Load((Get-Item -LiteralPath $CatalogPath).FullName)

$definitions = @($catalog.DocumentElement.SelectNodes('definitions'))
if ($definitions.Count -eq 0) {
    throw "No asset definitions found in $CatalogPath"
}

$assetNames = @($map.alwaysPresent)
foreach ($rule in $map.whenFeatureSelected) {
    if ($SelectedFeatures -ccontains $rule.feature) {
        $assetNames += $rule.asset
    }
}

$resolved = foreach ($name in $assetNames) {
    $matchesForName = @($definitions | Where-Object {
        $_.GetAttribute('qualifiedName') -ceq $name
    })

    if ($matchesForName.Count -ne 1) {
        throw "Expected one definition for '$name', found $($matchesForName.Count)."
    }

    $matchesForName[0].GetAttribute('qualifiedName')
}

$resolved | Select-Object -Unique