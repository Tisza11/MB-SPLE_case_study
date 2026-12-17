param(
    [Parameter(Mandatory)]
    [string]$BaselinePath,

    [Parameter(Mandatory)]
    [string]$ProductPath,

    [Parameter(Mandatory)]
    [string]$BindingsPath
)

$ErrorActionPreference = 'Stop'

$productFile = Get-Item -LiteralPath $ProductPath
$resolver = Join-Path $PSScriptRoot 'resolve-applicable-requirements.ps1'

$requirements = @(
    & $resolver -BaselinePath $BaselinePath `
                -ProductPath $productFile.FullName `
                -BindingsPath $BindingsPath
)

if ($requirements.Count -eq 0) {
    throw "No applicable requirements found for $($productFile.Name)."
}

$document = New-Object System.Xml.XmlDocument
$document.XmlResolver = $null
$document.Load($productFile.FullName)

$root = $document.DocumentElement
if ($root.LocalName -cne 'ACCProduct') {
    throw "Expected an ACCProduct root in $($productFile.Name)."
}

# Replace the previous result so that repeated runs produce one list.
$previous = @($root.SelectNodes("./*[local-name()='applicableRequirements']"))
foreach ($entry in $previous) {
    [void]$root.RemoveChild($entry)
}

foreach ($requirement in $requirements) {
    $entry = $document.CreateElement('applicableRequirements')
    $entry.SetAttribute('requirementId', $requirement.RequirementId)
    $entry.SetAttribute('applicability', $requirement.Applicability)

    $bindingIds = @($requirement.BindingIds)
    $channelIds = @($requirement.ChannelIds)

    if ($bindingIds.Count -ne $channelIds.Count) {
        throw "Unpaired binding and channel IDs for $($requirement.RequirementId)."
    }

    for ($i = 0; $i -lt $bindingIds.Count; $i++) {
        $reference = $document.CreateElement('bindingReferences')
        $reference.SetAttribute('bindingId', $bindingIds[$i])
        $reference.SetAttribute('targetChannelId', $channelIds[$i])
        [void]$entry.AppendChild($reference)
    }

    [void]$root.AppendChild($entry)
}

# Publish only after the complete XML has been written.
$tempPath = Join-Path $productFile.DirectoryName ([IO.Path]::GetRandomFileName())
try {
    $settings = New-Object System.Xml.XmlWriterSettings
    $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
    $settings.Indent = $true

    $writer = [System.Xml.XmlWriter]::Create($tempPath, $settings)
    try {
        $document.Save($writer)
    } finally {
        $writer.Dispose()
    }

    [System.IO.File]::Replace($tempPath, $productFile.FullName, [NullString]::Value)
} finally {
    if (Test-Path -LiteralPath $tempPath) {
        Remove-Item -LiteralPath $tempPath
    }
}

"Saved $($requirements.Count) applicable requirements to $($productFile.Name)."