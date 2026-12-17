# ACC Domain Model Mapping

The verified P3 projection transfers the channel inventory from
`models/sysml/P3.domain.sysml` to `models/ecore/P3.domain.xmi` using
`models/ecore/ACCDomain.ecore`.

The table pairs each source element with the Ecore feature populated by the projection.

| SysML v2 source | Ecore target | Mapping |
| --- | --- | --- |
| `vehicle : VehicleContext` | `VehicleContext` | Create one root object. |
| Parts that subset `sensorChannels` | `VehicleContext.sensorChannels` | Contain one `SensorChannel` per source part. The reference has multiplicity `1..2`. |
| `SensorChannel.channelId` | `channelId : EString` | Copy the stable channel identifier. |
| `SensorChannel.kind` | `kind : SensorKind` | Match the SysML enum value to the Ecore literal by name (`radar` or `camera`). |
| `SensorChannel.supportsConfidence` | `supportsConfidence : EBoolean` | Copy the Boolean value from the channel usage. |

`models/ecore/read-p3.eol` generates the XMI. In a separate run,
`models/ecore/verify-p3-domain.eol` reloads the generated file and
`P3.domain.manual.xmi`, matches the channels by `channelId`, and checks
`kind` and `supportsConfidence`. The check passed for `radarFront`
and `cameraFront`.

## D2 verification

The P3 Fusion example verifies the mapping from the SysML v2 domain
model to EMF/XMI and the resolution of the B0 feature binding.

1. Run `read-p3.eol` to read `P3.domain.sysml` and regenerate
   `P3.domain.xmi`.
2. Run `verify-p3-domain.eol` to compare the generated
   `P3.domain.xmi` with the manually prepared `P3.domain.manual.xmi`.
   The comparison checks the identifiers, kinds, and confidence
   capabilities of both sensor channels.

The manual reference provides the following expected values for the two channels.

| Channel | Sensor kind | `supportsConfidence` |
| --- | --- | --- |
| `radarFront` | `radar` | `false` |
| `cameraFront` | `camera` | `true` |

Observed domain verification output:

```text
PASS: Both P3 channels match the manual reference.
```

Run `models/ecore/verify-p3-binding.eol` using the regenerated `P3.domain.xmi`
   and `P3.bindings.xmi`. The check resolves the `EnhancedDiag`
   binding to `cameraFront` and verifies that the target channel
   supports confidence values.

Observed binding verification output:

```text
PASS: B0 | EnhancedDiag -> cameraFront | supportsConfidence=true
```

The D2 verification covers the two P3 sensor channels and the
resolution of the B0 binding. D4 defines the full binding
validation rules.

## Abbreviations

- ACC — Adaptive Cruise Control
- EMF — Eclipse Modeling Framework
- EOL — Epsilon Object Language
- SysML — Systems Modeling Language
- XMI — XML Metadata Interchange
