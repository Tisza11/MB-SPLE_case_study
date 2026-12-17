$ErrorActionPreference = 'Stop'

$evidenceDir = 'docs/evidence'
$baselinePath = "$evidenceDir/threshold-before.json"
$baseline = Get-Content -LiteralPath $baselinePath -Raw | ConvertFrom-Json

function Get-FileVersion([string]$Path) {
    [ordered]@{
        path   = $Path
        sha256 = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    }
}

$rule = Get-FileVersion $baseline.transformation.path
if ($rule.sha256 -ne $baseline.transformation.sha256) {
    throw "Transformation differs from the baseline: $($rule.path)"
}

foreach ($id in 'P1', 'P2', 'P3', 'P4') {
    $entries = @($baseline.products | Where-Object { $_.productId -ceq $id })
    if ($entries.Count -ne 1) {
        throw "Expected one baseline entry for $id."
    }

    $propertiesPath = "models/ecore/$id.run.properties"
    $settings = Get-Content -LiteralPath $propertiesPath -Raw | ConvertFrom-StringData
    $inputs = [ordered]@{
        runProperties = Get-FileVersion $propertiesPath
        variant       = Get-FileVersion $settings.'variant.model'
        domain        = Get-FileVersion $settings.'domain.model'
        bindings      = Get-FileVersion $settings.'bindings.model'
    }

    $outputs = foreach ($role in 'product', 'sysml', 'html', 'svg') {
        $files = @($entries[0].files | Where-Object { $_.role -ceq $role })
        if ($files.Count -ne 1) {
            throw "Expected one $role output for $id."
        }

        $file = $files[0]
        if ($role -ceq 'product' -and $file.path -cne $settings.'product.model') {
            throw "Product path differs between the baseline and $propertiesPath."
        }

        $current = Get-FileVersion $file.path
        if ($current.sha256 -ne $file.sha256) {
            throw "Restored output differs from the baseline: $($file.path)"
        }

        [ordered]@{
            role   = $role
            path   = $current.path
            sha256 = $current.sha256
        }
    }

    $record = [ordered]@{
        productId      = $id
        check          = 'restored-baseline'
        baseline       = Get-FileVersion $baselinePath
        profileInputs  = $inputs
        transformation = $rule
        outputs        = @($outputs)
        status         = 'baseline-hashes-match'
    }

    $outputPath = "$evidenceDir/$id.run.json"
    $record | ConvertTo-Json -Depth 6 |
        Set-Content -LiteralPath $outputPath -Encoding UTF8

    "$id | $($record.status) | outputs=$(@($outputs).Count) | $outputPath"
}