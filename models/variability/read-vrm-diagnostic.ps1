param(
    [Parameter(Mandatory)]
    [string]$Path,

    [switch]$AsAntProperties,

    [string]$MapPath,
    [string]$CatalogPath
)

$ErrorActionPreference = 'Stop'

$xml = New-Object System.Xml.XmlDocument
$xml.XmlResolver = $null
$xml.Load((Get-Item -LiteralPath $Path).FullName)

$cm = 'http://www.pure-systems.com/consul/model'
$ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
$ns.AddNamespace('cm', $cm)

$models = '/variant/cm:consulmodels/cm:consulmodel'
$vdm = "$models[@cm:type='ps:vdm']"
$cfm = "$models[@cm:type='ps:cfm']"

$namePath = "$vdm/cm:head/cm:properties/cm:property[@cm:name='ps:name']/cm:constant"
$names = $xml.SelectNodes($namePath, $ns)
if ($names.Count -ne 1) {
    throw "Expected one VDM profile name in $Path, found $($names.Count)."
}

$selection = "cm:element[@cm:class='ps:selection' and @cm:type='ps:selected']"
$reference = "cm:relations[@cm:class='ps:references']/cm:relation/cm:target"
$selectedIds = @(
    $xml.SelectNodes("$vdm/cm:elements/$selection/$reference", $ns) |
        ForEach-Object { $_.InnerText.Trim() }
)

$featurePath = "cm:elements/cm:element[@cm:class='ps:feature']"

$parentPath = "cm:relations[@cm:class='ps:parents']/" +
              "cm:relation[@cm:type='ps:parent']/cm:target"

$selectedFeatureNodes = @(
    foreach ($model in $xml.SelectNodes($cfm, $ns)) {
        $modelId = $model.GetAttribute('id', $cm)

        foreach ($feature in $model.SelectNodes($featurePath, $ns)) {
            $id = "$modelId/$($feature.GetAttribute('id', $cm))"
            if ($selectedIds -cnotcontains $id) {
                continue
            }

            $parents = $feature.SelectNodes($parentPath, $ns)
            if ($parents.Count -gt 1) {
                throw "Expected at most one feature-tree parent for $id."
            }

            $parentId = $null
            if ($parents.Count -eq 1) {
                $target = $parents.Item(0).InnerText.Trim()
                if ($target.StartsWith('./')) {
                    $parentId = "$modelId/$($target.Substring(2))"
                } else {
                    $parentId = $target
                }
            }

            [pscustomobject]@{
                Id       = $id
                Name     = $feature.GetAttribute('name', $cm)
                ParentId = $parentId
            }
        }
    }
)

$selectedFeatures = @($selectedFeatureNodes | ForEach-Object { $_.Name })

$diagnostics = @(
    $selectedFeatures | Where-Object {
        $_ -ceq 'StandardDiag' -or $_ -ceq 'EnhancedDiag'
    }
)

if ($diagnostics.Count -ne 1) {
    throw "Expected one selected diagnostic feature in $Path, found $($diagnostics.Count)."
}

$result = [pscustomobject]@{
    ProductId         = $names.Item(0).InnerText.Trim()
    DiagnosticFeature = $diagnostics[0]
    SelectedFeatures  = $selectedFeatures
    SelectedFeatureNodes = $selectedFeatureNodes
}

if ($AsAntProperties) {
    "product.id=$($result.ProductId)"
    "diagnostic.feature=$($result.DiagnosticFeature)"
    "selected.features=$($result.SelectedFeatures -join ',')"
    
    $nodeRecords = foreach ($node in $result.SelectedFeatureNodes) {
        $fields = @($node.Id, $node.Name)
        if ($node.ParentId) {
            $fields += $node.ParentId
        }

        foreach ($field in $fields) {
            if ($field -match '[~;\\\r\n]') {
                throw "Unsupported separator or escape character in feature node: $field"
            }
        }

        $fields -join '~'
    }

    "selected.feature.nodes=$($nodeRecords -join ';')"
    
    $policyResolver = Join-Path $PSScriptRoot 'resolve-restart-policy.ps1'
    $policy = & $policyResolver -SelectedFeatures $result.SelectedFeatures
    "restart.policy=$($policy.RestartPolicy)"
    $stopAndGoSelected = $result.SelectedFeatures -ccontains 'StopAndGo'
    "stop.and.go=$($stopAndGoSelected.ToString().ToLowerInvariant())"
    $headUpDisplaySelected = $result.SelectedFeatures -ccontains 'HeadUpDisplay'
    $hapticWarningSelected = $result.SelectedFeatures -ccontains 'HapticWarning'
    
    "hmi.head.up.display=$($headUpDisplaySelected.ToString().ToLowerInvariant())"
    "hmi.haptic.warning=$($hapticWarningSelected.ToString().ToLowerInvariant())"

    if ($MapPath -or $CatalogPath) {
        if (-not $MapPath -or -not $CatalogPath) {
            throw 'Both MapPath and CatalogPath are required for asset selection.'
        }

        $resolver = Join-Path $PSScriptRoot 'resolve-selected-assets.ps1'
        $assets = @(
            & $resolver -MapPath $MapPath -CatalogPath $CatalogPath `
                -SelectedFeatures $result.SelectedFeatures
        )

        if ($assets.Count -eq 0) {
            throw "No architecture assets resolved for $($result.ProductId)."
        }

        "selected.assets=$($assets -join ',')"
    }
} else {
    $result
}