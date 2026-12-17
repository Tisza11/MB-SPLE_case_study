param(
    [Parameter(Mandatory)]
    [string]$BaselinePath,

    [Parameter(Mandatory)]
    [string]$ProductPath,

    [Parameter(Mandatory)]
    [string]$BindingsPath
)

$ErrorActionPreference = 'Stop'

function Read-XmlFile([string]$Path) {
    $document = New-Object System.Xml.XmlDocument
    $document.XmlResolver = $null
    $document.Load((Get-Item -LiteralPath $Path).FullName)
    return ,$document
}

$reader = Join-Path $PSScriptRoot 'read-acc-requirements.ps1'
$requirements = @(& $reader -Path $BaselinePath)

$product = Read-XmlFile $ProductPath
$bindingModel = Read-XmlFile $BindingsPath

$featureNodes = $product.DocumentElement.SelectNodes(
    "./*[local-name()='selectedFeatureNodes']"
)
if ($featureNodes.Count -eq 0) {
    throw "No selected feature nodes found in $ProductPath."
}

$selectedNames = @(
    foreach ($node in $featureNodes) {
        $node.GetAttribute('name')
    }
)

$bindings = $bindingModel.DocumentElement.SelectNodes(
    "./*[local-name()='bindings']"
)

foreach ($requirement in $requirements) {
    $applies = $true
    $bindingIds = @()
    $channelIds = @()

    # U+2227 is conjunction; U+00AC is negation.
    foreach ($term in ($requirement.Applicability -split '\s*\u2227\s*')) {
        $term = $term.Trim()

        if ($term -ceq 'true') {
            continue
        }

        if ($term -cmatch '^bound\(channel,\s*([A-Za-z][A-Za-z0-9_]*)\)$') {
            $featureName = $Matches[1]
            $matchedBindings = @(
                $bindings | Where-Object {
                    $_.GetAttribute('featureId') -ceq $featureName
                }
            )

            if ($matchedBindings.Count -eq 0) {
                $applies = $false
            }
            foreach ($binding in $matchedBindings) {
                $bindingIds += $binding.GetAttribute('bindingId')
                $channelIds += $binding.GetAttribute('targetChannelId')
            }
            continue
        }

        if ($term -cmatch '^(\u00AC)?([A-Za-z][A-Za-z0-9_]*)$') {
            $negated = [bool]$Matches[1]
            $featureName = $Matches[2]
            $selected = $selectedNames -ccontains $featureName

            if ($selected -eq $negated) {
                $applies = $false
            }
            continue
        }

        throw "Unsupported predicate term '$term' for $($requirement.RequirementId)."
    }

    if ($applies) {
        [pscustomobject]@{
            RequirementId = $requirement.RequirementId
            Applicability = $requirement.Applicability
            BindingIds    = $bindingIds
            ChannelIds    = $channelIds
        }
    }
}