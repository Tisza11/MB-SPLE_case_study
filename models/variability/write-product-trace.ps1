$ErrorActionPreference = 'Stop'

function Assert-RecordedVersion($entry) {
    $actual = (Get-FileHash -LiteralPath $entry.path -Algorithm SHA256).Hash
    if ($actual -ne $entry.sha256) {
        throw "File differs from recorded run: $($entry.path)"
    }
}

function Read-XmlFile([string]$path) {
    $doc = New-Object System.Xml.XmlDocument
    $doc.XmlResolver = $null
    $doc.Load((Get-Item -LiteralPath $path).FullName)
    return ,$doc
}

$mapFiles = @(Get-ChildItem -Recurse -File -Filter 'feature_asset_map.json')
$catalogFiles = @(Get-ChildItem -Recurse -File -Filter 'ACC_assets.xmi')
if ($mapFiles.Count -ne 1 -or $catalogFiles.Count -ne 1) {
    throw 'Expected one feature_asset_map.json and one ACC_assets.xmi.'
}

$mapPath = (Resolve-Path -LiteralPath $mapFiles[0].FullName -Relative).Replace('\', '/')
$catalogPath = (Resolve-Path -LiteralPath $catalogFiles[0].FullName -Relative).Replace('\', '/')
$policyPath = 'models/variability/parameter_rules.json'

$assetMap = Get-Content -LiteralPath $mapPath -Raw -Encoding UTF8 | ConvertFrom-Json
$catalog = (Read-XmlFile $catalogPath).DocumentElement
$definitions = @($catalog.SelectNodes("./*[local-name()='definitions']"))

$policyResolver = Join-Path $PSScriptRoot 'resolve-restart-policy.ps1'

$decisionSources = @(
    foreach ($path in @($mapPath, $catalogPath, $policyPath)) {
        [ordered]@{
            path   = $path
            sha256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        }
    }
)

foreach ($id in 'P1', 'P2', 'P3', 'P4') {
    $runPath = "docs/evidence/$id.run.json"
    $run = Get-Content -LiteralPath $runPath -Raw | ConvertFrom-Json
    if ($run.productId -cne $id) {
        throw "Unexpected product ID in $runPath."
    }

    $outputs = @($run.outputs | Where-Object { $_.role -ceq 'product' })
    if ($outputs.Count -ne 1) {
        throw "Expected one product output for $id."
    }

    $productFile = $outputs[0]
    $domainFile = $run.profileInputs.domain
    $bindingFile = $run.profileInputs.bindings

    foreach ($entry in @($productFile, $domainFile, $bindingFile, $run.transformation)) {
        Assert-RecordedVersion $entry
    }

    $product = (Read-XmlFile $productFile.path).DocumentElement
    $domain = (Read-XmlFile $domainFile.path).DocumentElement
    $bindings = (Read-XmlFile $bindingFile.path).DocumentElement

    $channels = @($domain.SelectNodes("./*[local-name()='sensorChannels']"))
    $monitors = @($product.SelectNodes("./*[local-name()='channelMonitors']"))
    $bindingEntries = @($bindings.SelectNodes("./*[local-name()='bindings']"))
    $selectedNames = @(
        foreach ($node in $product.SelectNodes("./*[local-name()='selectedFeatureNodes']")) {
            $node.GetAttribute('name')
        }
    )

    $diagnostics = @($selectedNames | Where-Object {
        $_ -cin @('StandardDiag', 'EnhancedDiag')
    })
    if ($diagnostics.Count -ne 1) {
        throw "Expected one selected diagnostic feature for $id."
    }
    $diagnostic = $diagnostics[0]

    $traces = @(
        foreach ($monitor in $monitors) {
            $channelId = $monitor.GetAttribute('channelId')
            $source = @($channels | Where-Object {
                $_.GetAttribute('channelId') -ceq $channelId
            })
            if ($source.Count -ne 1) {
                throw "Expected one source channel for $id/$channelId."
            }

            $matched = @($bindingEntries | Where-Object {
                $_.GetAttribute('featureId') -ceq 'EnhancedDiag' -and
                $_.GetAttribute('targetChannelId') -ceq $channelId
            })
            if ($matched.Count -gt 1) {
                throw "Duplicate EnhancedDiag binding for $id/$channelId."
            }

            $enabled = $false
            if ($monitor.HasAttribute('confidenceCheckEnabled')) {
                $enabled = [System.Xml.XmlConvert]::ToBoolean(
                    $monitor.GetAttribute('confidenceCheckEnabled')
                )
            }

            $expectedEnabled = ($diagnostic -ceq 'EnhancedDiag' -and $matched.Count -eq 1)
            if ($enabled -ne $expectedEnabled) {
                throw "Monitor setting disagrees with selection and binding: $id/$channelId"
            }

            $bindingId = $null
            $requirementId = $null
            if ($enabled) {
                $bindingId = $matched[0].GetAttribute('bindingId')
                $refs = @($product.SelectNodes(
                    "./*[local-name()='applicableRequirements' and @requirementId='ACC-18']" +
                    "/*[local-name()='bindingReferences']"
                ) | Where-Object {
                    $_.GetAttribute('bindingId') -ceq $bindingId -and
                    $_.GetAttribute('targetChannelId') -ceq $channelId
                })
                if ($refs.Count -ne 1) {
                    throw "Missing or ambiguous ACC-18 reference for $id/$channelId."
                }
                $requirementId = 'ACC-18'
            }

            [ordered]@{
                monitorId              = $monitor.GetAttribute('monitorId')
                sourceChannelId        = $channelId
                rule                   = 'SensorChannelToMonitor'
                selectedDiagnostic     = $diagnostic
                bindingId              = $bindingId
                requirementId          = $requirementId
                confidenceCheckEnabled = $enabled
            }
        }
    )

    if ($traces.Count -eq 0) {
        throw "No monitors found for $id."
    }
    
    $moduleDecisions = @(
        foreach ($asset in $assetMap.alwaysPresent) {
            [ordered]@{
                asset         = $asset
                mapping       = 'alwaysPresent'
                sourceFeature = $null
            }
        }

        foreach ($mapping in $assetMap.whenFeatureSelected) {
            if ($selectedNames -ccontains $mapping.feature) {
                [ordered]@{
                    asset         = $mapping.asset
                    mapping       = 'whenFeatureSelected'
                    sourceFeature = $mapping.feature
                }
            }
        }
    )

    # EMF can serialize a multi-valued EString as repeated XML elements.
    $savedAssets = @(
        foreach ($node in $product.SelectNodes("./*[local-name()='selectedAssetNames']")) {
            $node.InnerText
        }
    )
    if ($product.HasAttribute('selectedAssetNames')) {
        $savedAssets += @(
            $product.GetAttribute('selectedAssetNames') -split '\s+' |
                Where-Object { $_ }
        )
    }

    $expectedAssets = @($moduleDecisions | ForEach-Object { $_.asset } | Select-Object -Unique)
    if ($savedAssets.Count -ne $expectedAssets.Count) {
        throw "Module count differs between the mapping and the saved product: $id"
    }

    foreach ($asset in $expectedAssets) {
        $catalogMatches = @($definitions | Where-Object {
            $_.GetAttribute('qualifiedName') -ceq $asset
        })
        $productMatches = @($savedAssets | Where-Object { $_ -ceq $asset })

        if ($catalogMatches.Count -ne 1 -or $productMatches.Count -ne 1) {
            throw "Expected one catalog definition and one saved product module: $id/$asset"
        }
    }

    $policy = & $policyResolver -SelectedFeatures $selectedNames
    $savedPolicy = $product.GetAttribute('restartPolicy')
    if ($savedPolicy -cne $policy.RestartPolicy) {
        throw "Restart policy mismatch for ${id}: saved=$savedPolicy, derived=$($policy.RestartPolicy)"
    }

    $restartDecision = [ordered]@{
        parameter     = 'restartPolicy'
        ruleId        = $policy.RuleId
        value         = $savedPolicy
        selectedInputs = [ordered]@{
            StopAndGo  = ($selectedNames -ccontains 'StopAndGo')
            AutoResume = ($selectedNames -ccontains 'AutoResume')
        }
    }

    $trace = [ordered]@{
        productId          = $id
        runRecord          = $runPath
        scope = @('channel monitors', 'selected architecture modules', 'restart policy')
        sourceDomain       = $domainFile.path
        sourceBindings     = $bindingFile.path
        transformation     = $run.transformation.path
        targetProduct      = $productFile.path
        monitorDerivations = $traces
        decisionSources   = $decisionSources
        moduleDerivations = $moduleDecisions
        restartDecision   = $restartDecision
    }

    $tracePath = "docs/evidence/$id.trace.json"
    $trace | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $tracePath -Encoding UTF8
    "$id | monitors=$($traces.Count) | $tracePath"
}