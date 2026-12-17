# MB-SPLE_case_study

This repository contains the case study for my thesis,
*Assessment of Model-Based Product Line Engineering Tools and Methodologies*.

## Case-study scope

This case study covers an Adaptive Cruise Control (ACC) product line for
longitudinal speed and following-distance control. It defines four reference
configurations: P1 Highway, P2 Traffic, P3 Fusion, and P4 Connected.

The case study focuses on deriving product-specific structural models.
Lane centering and curve adaptation are potential extensions beyond the
current scope.

## D1 — Baseline specification

The [ACC Product Line Baseline Specification](docs/ACC_Product_Line_Baseline_Specification.md) defines the common behavior, profile decisions, applicability rules and acceptance criteria.

## D2 — Domain models and model exchange

D2 defines the shared ACC domain concepts in SysML v2 and the EMF
schemas for domain data, feature bindings, product models, and rule
decisions.

For P3 Fusion, an Epsilon script reads the SysML v2 domain model and
generates an EMF/XMI representation. A second script compares the two
sensor channels with a manually prepared reference model.

See [Model mapping and verification](docs/mapping.md) for the mapping,
execution order, and expected results.

Import this repository as an existing Eclipse project and import
`sysml.library` as a separate project in the same workspace.

## D3 — Feature model and reference configurations

`ACCVariability.xfm` defines the common and variable ACC features and their
cross-tree constraints. Four pure::variants Variant Description Models
(`P1.vdm` to `P4.vdm`) record the feature selections for the reference profiles.

The `RadarCamera` feature requires `HighPerfECU` (C01). With Auto Resolve
disabled, changing the sensor selection from `RadarOnly` to `RadarCamera`
while keeping `StandardECU` and `StandardDiag` changed the evaluation result
from valid to invalid.

`parameter_rules.json` defines how to derive `RestartPolicy` from the
`StopAndGo` and `AutoResume` selections of a valid configuration.

The table gives the expected restart policy for the two feature selections in each profile.

| Reference profile | StopAndGo | AutoResume | Expected RestartPolicy |
| --- | --- | --- | --- |
| P1 Highway | No | No | `None` |
| P2 Traffic | Yes | No | `ManualConfirm` |
| P3 Fusion | Yes | No | `ManualConfirm` |
| P4 Connected | Yes | Yes | `AutoWindowThenConfirm` |

The two feature selections were checked in each reference configuration,
and manual application of rules C05–C07 yielded the four values shown above.

## D4 and ARCH — Binding validation and shared architecture

`binding_constraints.json` defines the binding rules for `EnhancedDiag`.
The EVL checks in `binding_validation.evl` accepted the P3 camera binding
and reported a capability violation for the radar binding. The binding
count checks also distinguished an empty binding set under `EnhancedDiag`
from the same binding set under `StandardDiag`. The diagnostic feature
selection was supplied manually for these checks.

`read-acc-assets.eol` projects the part definitions from `ACC_assets.sysml`
into a typed catalog, `ACC_assets.xmi`, using `ACCAssets.ecore`. The saved
catalog contains nine qualified names. Each of the seven asset references
in `feature_asset_map.json` resolves to exactly one catalog entry.
The SysML model also records the ports and their connection for the P3
camera diagnostics review.

### P3 camera diagnostics — scenario-based architecture review

In `P3.samples.sysml`, the sample refers to `cameraFront` and has a
`confidence` value of `0.3`. The channel supports confidence and its
identifier matches the target of binding `B0` in `P3.bindings.xmi`.

In `ACC_assets.sysml`, both ends of the connection from `source.sampleOut`
to `monitor.sampleIn` resolved. The receiving port accepts `SensorSample`,
which provides both the confidence value and the source-channel reference.
The review traced the data to the monitor input. Within the inspected
monitor definition, no element was found that compares the value with the
`0.7` threshold or emits the channel-specific record required by `ACC-18`.

## D5 — P3 diagnostic monitor derivation

`rules.etl` created one `ChannelMonitor` per sensor channel in the P3 domain
model. Binding `B0` in `P3.bindings.xmi` selected `cameraFront` for the
confidence check with a threshold of `0.7`. The `radarFront` monitor had
the check disabled and its threshold unset. The product ID and diagnostic
feature selection were supplied manually for this trial.

`product_validation.evl` reported zero violations for `P3.product.xmi`.
Changing only the camera threshold to `0.8` in a copy produced exactly
one `P3CameraConfidence` violation.

## Common core and variability

All configurations share cruise control, distance keeping, driver override,
input validation, ACC state supervision, instrument cluster status, and
acoustic warnings. The ACC computes the following-distance reference internally
and sends a speed reference to the vehicle platform when longitudinal control
is active.

Configurations can differ in their sensors and ECU, operating speed range,
Stop & Go and restart behavior, diagnostics, driver displays and warnings,
event logging, and over-the-air updates. Configurations with haptic warnings
signal an interruption through steering-wheel vibration.

## Reference configurations

The four reference configurations illustrate different needs within the same ACC product line. P1 Highway supports motorway driving, where the driver wants to maintain a set speed and following distance. P2 Traffic addresses stop-and-go traffic, where the vehicle may come to a standstill and the driver confirms restart. P3 Fusion addresses the need to monitor camera data quality in a vehicle equipped with both radar and a front camera. P4 Connected represents a vehicle that supports remote software updates and records update-related events. The table below links each use case to its expected structural result.

| Configuration | Focus | Expected result in the derived model |
| --- | --- | --- |
| P1 Highway | Highway cruise control | The active operating range is 8–36 m/s. The model has no `StopGoCoordinator`. |
| P2 Traffic | Stop & Go with manual restart | The model includes a `StopGoCoordinator` with `restartPolicy = ManualConfirm`. |
| P3 Fusion | Radar and camera sensing with channel-specific diagnostics | The model includes radar and camera adapters and a `HighPerfECU`. In this reference configuration, `EnhancedDiag` is bound to `cameraFront`. |
| P4 Connected | Integration with an external update service | The model includes an `UpdateManager` connected to the external update service, along with the required `EventRecorder`. |

## Product derivation and observed outputs

The four evaluated pure::variants configurations were exported as P1–P4 VRM
files. The PowerShell scripts under `models/variability/` read configuration
data and resolve selected assets, the restart policy and applicable
requirements. The family workflow uses an Ant plan and Epsilon transformations
to produce the profile-specific models.

For each profile, inspect the product XMI in `models/ecore/`, its SysML v2
structural model in `models/sysml/`, and its HTML documentation and SVG
structural view in `docs/products/`. The P3 binding check can be followed
from the [domain mapping](docs/mapping.md) to the camera monitor.

## Evaluation evidence

In the controlled change to the transformation, the configured confidence
threshold increased from 0.7 to 0.75. The comparison identified changes
for the P3 and P4 camera monitors. Radar thresholds remained unset in all
four products. Product XMI, SysML, HTML and SVG outputs were unchanged for
P1 and P2 and changed for P3 and P4. See [derivation evidence](docs/evidence/).

The [Cameo comparison](models/cameo/README.md) examines two representations
of the same P3 diagnostic decision. In Direct, the presence condition is
documented on the camera monitor's confidence check. In Clean, the B0
dependency identifies EnhancedDiag and cameraFront as model elements.
The comparison was inspected separately from the executable derivation.

## Abbreviations

- **ACC** — Adaptive Cruise Control
- **ECU** — Electronic Control Unit
- **MB-SPLE** — Model-Based Software Product Line Engineering
- **SysML** — Systems Modeling Language
