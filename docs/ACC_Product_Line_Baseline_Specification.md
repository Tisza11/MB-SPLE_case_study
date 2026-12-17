# ACC Product Line Baseline Specification

**Version 0.7**

This specification defines the scope, requirements, and acceptance conditions for the Adaptive Cruise Control (ACC) case study. The four reference products are to be derived from the same model assets and rules.

## 1. Scope and approved decisions

The case study covers an ACC product line with four reference configurations (P1–P4). Each product is to have a SysML v2 structural model, a structural view, and accompanying documentation. Lane centering (`LaneCentering`) and curve adaptation (`CurveAdaptation`) are possible extensions with reserved interface points. Controller code, physical vehicle simulation, certification, and raw sensor processing are outside the current scope. A UML class diagram would require a separate mapping and verification if it became a required output.

The table records the approved decisions that govern all four profiles.

| Decision | Approved baseline |
| --- | --- |
| J1 | `ACTIVE` indicates that the ACC has active control authority. Without `StopAndGo`, an active session transitions to `SUSPENDED` below 8 m/s with a distinct reason. |
| J2 | `RadarCamera` requires both sensor channels. Loss of either channel does not trigger an automatic switch to `RadarOnly`. |
| J3 | Restart from `HOLD` uses a dedicated starting substate and a brake-hold handshake. The starting substate prevents immediate return to `HOLD`. Target loss requires manual confirmation before a subsequent restart. |
| J4 | Bind `EnhancedDiag` directly to a `SensorChannel` instance. The confidence check is the local realization of that binding. |
| J5 | The ACC computes the following-distance reference and the resulting speed reference. The speed reference is the sole longitudinal control reference sent to the vehicle platform. |
| J6 | Pedal override leads to `SUSPENDED`. Throttle release can lead to a conditional return after coasting without an ACC braking request. Manual suspension and invalid required inputs lead to `UNAVAILABLE`. |

When project material conflicts, apply approved project decisions first, followed by this specification, the process and coverage plan, and earlier experiments. The derivation must follow the approved decisions through explicit rules. The speed boundaries, timings, and recovery policies are design choices for this case study. The [references](#11-references-revision-history-and-notation) provide the methodological basis.

The diagram identifies the ACC inputs and shows where the speed reference and driver feedback are sent.

```mermaid
flowchart TD
    driver["Driver commands and override"] --> acc["ACC product line"]
    sensors["Radar or radar and camera"] --> acc
    acc -->|vRef| platform["Vehicle platform"]
    acc --> feedback["Driver feedback and diagnostics"]
```

## 2. Reference products and common core

All configurations share `CruiseControl`, `DistanceKeeping`, `DriverOverride`, `ClusterDisplay`, `AcousticWarning`, input validation, and ACC state supervision. The profile IDs identify reference examples. Requirement applicability and derivation rules are evaluated from configuration choices and bindings, independently of profile IDs.

The table compares the selected features and operating range across the four reference configurations.

| Characteristic | P1 Highway | P2 Traffic | P3 Fusion | P4 Connected |
| --- | --- | --- | --- | --- |
| Sensing | `RadarOnly` | `RadarOnly` | `RadarCamera` | `RadarCamera` |
| ECU | `StandardECU` | `StandardECU` | `HighPerfECU` | `HighPerfECU` |
| `StopAndGo` | No | Yes | Yes | Yes |
| `AutoResume` | No | No | No | Yes |
| `restartPolicy` | `None` | `ManualConfirm` | `ManualConfirm` | `AutoWindowThenConfirm` |
| Diagnostics | `StandardDiag` | `StandardDiag` | `EnhancedDiag` | `EnhancedDiag` |
| `EnhancedDiag` bindings | None | None | `cameraFront` | `cameraFront`, `radarFront` |
| `HeadUpDisplay` | No | No | Yes | Yes |
| `HapticWarning` | No | Yes | No | Yes |
| `EventRecorder` | No | Yes | Yes | Yes |
| `OTAUpdate` | No | No | No | Yes |
| Active speed range (m/s) | [8, 36] | [0, 36] | [0, 36] | [0, 36] |

The expected structural consequences of those selections are listed by product below.

| Product | Expected structural result |
| --- | --- |
| P1 Highway | No `StopGoCoordinator`. |
| P2 Traffic | `StopGoCoordinator` with manual restart. |
| P3 Fusion | Camera adapter, fusion asset, head-up display, and one channel-level confidence check. |
| P4 Connected | Two channel-level confidence checks, the automatic restart window policy, and an `UpdateManager`. |

These are expected derivation results. The total number of valid configurations in this product line has yet to be measured. The previously reported count of 1,120 referred to a different model.

## 3. Variability rules

- **Sensing and platform.** Select exactly one of `RadarOnly` and `RadarCamera`, and exactly one of `StandardECU` and `HighPerfECU`. The radar is present in every configuration. `RadarCamera` adds a camera channel and requires a fusion asset.
- **Driving capabilities.** `StopAndGo` and `AutoResume` are optional, subject to the feature constraints. The active speed profile (highway or full range) and `restartPolicy` are derived from the selected capabilities.
- **Diagnostics and output.** Select exactly one of `StandardDiag` and `EnhancedDiag`. `HeadUpDisplay`, `HapticWarning`, `EventRecorder`, and `OTAUpdate` are optional, subject to the constraints below. `HeadUpDisplay` and `HapticWarning` can be selected independently. `EnhancedDiag` requires at least one valid local binding.

The rules below distinguish configuration checks from derived parameters.

| ID | Rule | Evaluation |
| --- | --- | --- |
| D3 groups | Exactly one feature in each of the sensing, ECU, and diagnostics groups above. | Feature validator |
| C01 | `RadarCamera ⇒ HighPerfECU` | Feature validator |
| C02 | `AutoResume ⇒ StopAndGo` | Feature validator |
| C03 | `AutoResume ⇒ EnhancedDiag` | Feature validator. Case-study packaging decision. |
| C04 | `OTAUpdate ⇒ EventRecorder` | Feature validator. Logging is required by ACC-29. |
| C05 | `¬StopAndGo ⇒ restartPolicy = None` | Parameter derivation |
| C06 | `StopAndGo ∧ ¬AutoResume ⇒ restartPolicy = ManualConfirm` | Parameter derivation |
| C07 | `AutoResume ⇒ restartPolicy = AutoWindowThenConfirm` | Parameter derivation |
| C08 | For `EnhancedDiag`, bind at least one distinct `SensorChannel` and at most as many as are available. | D4 constraint, checked on instances in A3 |
| C09 | For `StandardDiag`, the number of `EnhancedDiag` bindings is zero. | D4 constraint, checked on instances in A3 |

`restartPolicy` is an enum with values `None`, `ManualConfirm`, and `AutoWindowThenConfirm`. With C02 in force, C05–C07 give exactly one value for every valid feature selection. Feature selection and typed parameter computation have separate sources of authority. Parameter computation does not depend on the feature tool's attribute-evaluation capabilities.

## 4. Input and output contracts

A tick lasts 100 ms. Transitions use the input snapshot taken at the beginning of the tick. The resulting state determines the output. “Current tick” and “next tick” deadlines refer to the end of the respective tick.

The following contracts define the signals and concepts used by the state model.

| Input, output, or concept | Contract |
| --- | --- |
| Basic inputs | `enabled`, `brakeOverride`, and `throttleOverride` are level signals. `engage`, `resume`, and `cancel` are one-tick events. Basic inputs also include `vEgo` and its timestamp and the driver-selected `vSet` and `h`. Missing required data are invalid. |
| Ranges | Valid `vEgo` lies in [0, 36] m/s. The activation and active operating range and the permitted range for `vSet` are [0, 36] m/s with `StopAndGo` and [8, 36] m/s otherwise. At 7 m/s, P1 has a valid measurement outside its operating range. |
| `SensorChannel` | Stable ID, `kind` (radar or camera), `valid`, `sampleTime`, and `targetPresent`. With a target, it also carries `targetId`, `distance ≥ 0 m`, and `leadSpeed ∈ [0, 36] m/s`. Channels that support confidence provide `confidence ∈ [0, 1]`. |
| `RequiredChannels` | The configuration defines the required set. `RadarOnly` requires `radarFront`. `RadarCamera` requires `radarFront` and `cameraFront`. |
| Freshness | Each required sample satisfies `0 ≤ now − sampleTime ≤ 0.2 s`. Use a common model clock. Validate the basic inputs and channel inputs separately. |
| `TargetState` | One record per tick with `tick`, `valid`, `reasonCodes`, `sourceIds`, `sourceTimes`, and `oldestSourceTime`. Valid records include `targetPresent` and, with a target, `targetId`, `distance`, and `leadSpeed`. Target fields in invalid records are unusable. |
| Aggregation and fusion | Each required channel must be fresh and valid, and the `Perception` result must be consistent. `oldestSourceTime` is the minimum timestamp among the required samples used. `Perception` handles target matching and numerical fusion. An inconsistency has reason `FUSION_INCONSISTENT`. |
| `ControlRequest` | Contains `tick` and `controlActive`. It includes `vRef` in m/s only when `controlActive = true`, which is exactly when the tick ends in `ACTIVE`. An inactive request invalidates the previously active reference at the platform. Section 6 defines the separate `HOLD` handshake. |

In `ACTIVE` with a valid `TargetState` and `targetPresent = false`, the ACC sets `vRef = vSet`. A valid record can represent the absence of a target. If the state is `HOLD`, use the rules in [Section 6](#6-hold-restart-and-external-brake-hold).

In `ACTIVE` with a valid target, the ACC computes the internal distance reference `dRef = 3 m + h × vEgo`. The time gap `h` is 1.5, 2.0, or 2.5 s, with a default of 2.0 s. The ACC derives `vRef` in the range [0, `vSet`] from the measured gap, lead vehicle speed, ego vehicle speed, and `dRef`. The following control law and physical controller are outside the structural case study.

For the longitudinal control interface, the following mode, `vSet`, `h`, measured gap, and `dRef` remain internal to the ACC. A confidence value below 0.7 is a local diagnostic condition and does not by itself invalidate `TargetState`.

## 5. State model and transition priority

The states are `OFF`, `STANDBY`, `ACTIVE`, `HOLD`, `SUSPENDED`, and `UNAVAILABLE`. `ACTIVE` has the substates `STARTING` and `TRACKING`. Speed and gap modes are internal decisions in `TRACKING`. An ACC control session includes `ACTIVE` and `HOLD`.

The lowest numbered applicable row wins. With no applicable row, retain the current state.

```text
G = enabled ∧ requiredInputsValid ∧ activeRange(vEgo)
    ∧ ¬brakeOverride ∧ ¬throttleOverride ∧ ¬cancel
```

Accept `engage` when `G` is true, the external handshake fault has cleared, and at `vEgo = 0` both `StopAndGo` and brake hold are available. In an enabled state other than `OFF`, `cancel` latches `manualPause` even if a simultaneous fault takes priority. Disabling the ACC or accepting an `engage` clears the latch.

Read the transition table in priority order when several guards hold during the same tick.

| Priority | Source | Event or guard | Target and action |
| --- | --- | --- | --- |
| 0 | Any | `enabled = false` | `OFF`. Clear manual pause and armed return after throttle override. |
| 1 | Enabled | A required input is invalid or the active brake-hold contract fails. | `UNAVAILABLE` with the applicable fault reason. Clear armed return after throttle override. |
| 2 | `OFF` | `enabled = true` | `STANDBY`. The initial state is `OFF`. |
| 3 | Any state other than `OFF` | `manualPause` is latched and no new `engage` can be accepted. | `UNAVAILABLE` with `MANUAL_PAUSE`. Clear any pending return. |
| 4 | `ACTIVE`, `HOLD`, or throttle-related `SUSPENDED` | `brakeOverride` | `SUSPENDED` with `BRAKE_OVERRIDE`. Clear armed return after throttle override. |
| 5 | `ACTIVE` or `HOLD` | `throttleOverride` | `SUSPENDED` with `THROTTLE_OVERRIDE`. Arm automatic return only if the override started in `ACTIVE/TRACKING`. |
| 6 | `ACTIVE` | Valid `vEgo` outside the active range. | `SUSPENDED` with `OPERATING_RANGE_EXIT`. |
| 7 | `SUSPENDED` | `G`, vehicle moving, throttle return armed, and `vEgo ≤ current vSet`. | `ACTIVE/TRACKING`. Compute `vRef` from fresh inputs in this tick. |
| 8 | `STANDBY`, `SUSPENDED`, or manually paused `UNAVAILABLE` | A new `engage` can be accepted. Apply the coasting rule while throttle return is armed. | While moving, enter `ACTIVE/TRACKING`. At 0 m/s, enter `HOLD` and request brake hold if `StopAndGo` and brake hold are available. Clear manual pause. |
| 9 | Fault-related `UNAVAILABLE` | Required inputs are valid again, the external handshake fault has cleared, and `manualPause` is clear. | `STANDBY`. A new `engage` is required. |
| 10 | `ACTIVE/TRACKING` | `StopAndGo`, `standstill = true`, and `movingSeen = true`. | `HOLD`. Set `holdTime = 0` and `movingSeen = false`. Issue `holdRequest`. |
| 11 | `HOLD` | `restartEligible`, an allowed trigger, and `releaseAck = true`. | `ACTIVE/STARTING`. Monitor the start. |
| 12 | `ACTIVE/STARTING` | `vEgo > 0` and valid samples. | `ACTIVE/TRACKING`. Set `movingSeen = true`. |
| 13 | `ACTIVE/STARTING` | `vEgo` has not become positive within 2 s. | `HOLD`. Issue a hold request, set `autoBlocked = true`, and require manual `resume`. |

After throttle release, the ACC remains in `SUSPENDED` while `vEgo > vSet`. With `controlActive = false` throughout this period, the ACC requests no braking to return to the selected speed. The system accepts valid changes to the target speed and time gap. The latest `vSet` sets the return condition, and the latest `h` is used for following. Standstill clears armed return after throttle override.

`standstill` is true when valid `vEgo = 0`. `movingSeen` records that `vEgo > 0` has been observed in the current movement phase. In `STARTING`, a persistent standstill can trigger the return to `HOLD` once the 2 s timeout expires. A session transition to `UNAVAILABLE` triggers ACC-09 and, where applicable, ACC-20.

## 6. HOLD, restart, and external brake hold

On entry to `HOLD`, store `targetId` and set `targetDeparted = false`. Keep the observation that the valid lead vehicle is moving (`leadSpeed > 0`) while the ACC stays in `HOLD` and the target remains fresh, unchanged, and moving. Clear it on lead vehicle standstill, ID change, target loss, or invalid data. This lets a subsequent `resume` use a still-valid departure observation.

Restart eligibility requires `G`, `holdAccepted`, `targetDeparted`, `targetPresent`, and the same fresh target. A manual trigger is a `resume` event in the current tick. An automatic trigger requires `AutoResume ∧ holdTime ≤ 2 s ∧ ¬autoBlocked`. Keep the accepted trigger and its `requestId` during the handshake. Check the automatic time window when accepting the trigger and recheck eligibility each tick.

If the target disappears or changes in `HOLD`, remain in `HOLD`, set `autoBlocked = true`, clear `targetDeparted`, and show `RESTART_CONFIRMATION_REQUIRED`. Manual `resume` becomes possible after valid identification and departure of the target. Restart requires a target for both the automatic and `resume` paths. If no target is present, the driver can move off manually or override the ACC and then issue a new `engage`.

The table assigns each step of the brake-hold interaction to the ACC or the platform.

| Step | ACC and platform responsibilities |
| --- | --- |
| Entry to `HOLD` | The ACC issues `holdRequest(requestId)`. The platform replies with `holdAccepted` or `holdRejected` by the end of the next tick. Restart waits for acceptance. |
| Holding | `holdAccepted` means the platform owns the continuous brake-hold service. ACC `controlActive` is false while the platform maintains physical hold. |
| Restart request | After accepting a restart trigger, the ACC sends `releaseRequest`. `releaseAck` signals readiness for coordinated transfer of longitudinal control. The physical brakes stay applied until handover. |
| Handover | A fresh `releaseAck` and continued eligibility allow `ACTIVE/STARTING` with `controlActive = true`. The first active `ControlRequest` carries `vRef`. The platform coordinates release with that tick, keeping control ownership defined throughout handover. |
| Rejection or timeout | A rejection or missing reply by the end of the next tick leads to `UNAVAILABLE`. If eligibility is lost while release is pending, cancel the pending release and keep hold active. A new manual request takes a new `resume` event. |
| Disable, fault, or override | The ACC passes the interruption reason to the platform. The platform retains brake-hold responsibility or transfers it to the driver under its own contract. Physical release remains coordinated by the platform. |

The platform's brake-hold and release handshake is separate from longitudinal speed reference requests. The product model represents the division of responsibility and these interface dependencies.

## 7. Normative requirements for common behavior

The applicability predicate determines which products receive each requirement. `true` means every valid configuration. Interpret the requirements with Sections 4–6 and decisions J1–J6.

The following register associates each common requirement with its applicability predicate.

| ID | Applicability | Requirement |
| --- | --- | --- |
| `ACC-01` | `true` | The ACC system SHALL PROVIDE the driver WITH THE ABILITY TO select a target speed within the configured active speed range. |
| `ACC-02` | `true` | The ACC system SHALL PROVIDE the driver WITH THE ABILITY TO select a time gap from {1.5 s, 2.0 s, 2.5 s}. |
| `ACC-03` | `true` | When the tick-end state is ACTIVE and TargetState is valid with targetPresent=false, the ACC system SHALL publish vRef equal to vSet in the current ControlRequest. |
| `ACC-04` | `true` | When the tick-end state is ACTIVE and TargetState is valid with targetPresent=true, the ACC system SHALL calculate dRef = 3 m + h × vEgo internally and publish vRef computed from the current following inputs and dRef, with 0 ≤ vRef ≤ vSet. |
| `ACC-05` | `true` | When brakeOverride is sampled in ACTIVE or HOLD, or during throttle-related suspension, the ACC system SHALL enter or remain in SUSPENDED with reason BRAKE_OVERRIDE by the end of the current tick unless a higher-priority transition applies. |
| `ACC-06` | `true` | When cancel is sampled while enabled in a non-OFF state, the ACC system SHALL latch the manual pause and enter or remain in UNAVAILABLE by the end of the current tick. The active fault reason takes priority while an input or handshake fault is present. |
| `ACC-07` | `true` | When an enabled ACC system has an invalid required input, it SHALL enter or remain in UNAVAILABLE and set controlActive to false by the end of the current tick. |
| `ACC-08` | `true` | When a required sample timestamp lies outside [now−0.2 s, now], the input validator SHALL classify that sample as invalid within the current tick. |
| `ACC-09` | `true` | When an ACTIVE or HOLD session enters UNAVAILABLE, the HMI manager SHALL issue an acoustic interruption warning with the reason code by the end of the next tick. |
| `ACC-10` | `true` | The cluster interface SHALL BE ABLE TO represent target speed, time gap, ACC state, operating mode and interruption reason in one status record. |
| `ACC-11` | `true` | When throttleOverride is sampled in ACTIVE or HOLD, the ACC system SHALL enter SUSPENDED with reason THROTTLE_OVERRIDE by the end of the current tick unless a higher-priority transition applies. |
| `ACC-12` | `true` | After brake override, or throttle override for which automatic return is unarmed or cleared under Section 5, the ACC system SHALL accept a new engage satisfying the activation conditions before returning to an active session. |
| `ACC-24` | `true` | At the end of every tick, the ACC system SHALL set controlActive to true if and only if its state is ACTIVE. |
| `ACC-25` | `¬StopAndGo` | When the ACC system is ACTIVE and valid vEgo is below 8 m/s, the ACC system SHALL enter SUSPENDED with reason OPERATING_RANGE_EXIT by the end of the current tick unless a higher-priority transition applies. |
| `ACC-26` | `true` | When the ACC state changes, the HMI manager SHALL publish the new state and transition reason to the cluster by the end of the next tick. |
| `ACC-31` | `true` | The ACC system SHALL publish a ControlRequest each tick with tick and controlActive, plus vRef only when controlActive=true. On receipt of controlActive=false, the vehicle platform SHALL invalidate the preceding active speed reference. |
| `ACC-32` | `true` | While automatic return after throttle override is armed, the ACC system SHALL remain SUSPENDED with no active speed request while the pedal is pressed or vEgo is above the latest selected vSet, subject to higher-priority transitions. It SHALL return to ACTIVE/TRACKING when the automatic-return conditions in Section 5 apply. |
| `ACC-33` | `true` | While manual pause is latched, the ACC system SHALL remain UNAVAILABLE until it accepts a new engage under Section 5 or the system is switched off. |

## 8. Normative requirements for variable behavior

The following requirements apply when their feature or binding predicates hold for a product.

| ID | Applicability | Requirement |
| --- | --- | --- |
| `ACC-13` | `StopAndGo` | When the ACC system is in ACTIVE/TRACKING and standstill=true and movingSeen=true, the ACC system SHALL enter HOLD and issue holdRequest by the end of the current tick unless a higher-priority transition applies. |
| `ACC-14` | `StopAndGo ∧ ¬AutoResume` | While no valid manual restart trigger has been accepted, the ACC system SHALL remain in HOLD unless a higher-priority transition applies. |
| `ACC-15` | `AutoResume` | When restartEligible=true in HOLD and holdTime≤2 s and autoBlocked=false, the ACC system SHALL initiate the release handshake by the end of the current tick without requiring resume. |
| `ACC-16` | `StopAndGo` | When no restart handshake is pending and (holdTime>2 s or autoBlocked=true), the ACC system SHALL require a new resume event before initiating release. |
| `ACC-17` | `RadarCamera` | For each tick, the perception subsystem SHALL produce exactly one TargetState record satisfying the required-channel, freshness and failure-reason contract in Section 4. |
| `ACC-18` | `EnhancedDiag ∧ bound(channel, EnhancedDiag)` | When a bound channel has a fresh valid confidence value below 0.7, the diagnostic subsystem SHALL emit a low-confidence record containing its channel ID by the end of the current tick. |
| `ACC-19` | `HeadUpDisplay` | The HUD interface SHALL BE ABLE TO represent the current ACC state and target speed in one display record. |
| `ACC-20` | `HapticWarning` | When an ACTIVE or HOLD session enters UNAVAILABLE, the HMI manager SHALL vibrate the steering wheel by the end of the next tick. |
| `ACC-21` | `EventRecorder` | When the ACC state changes, the recorder SHALL append product ID, model version, tick and transition reason by the end of the next tick. |
| `ACC-22` | `OTAUpdate` | When an installation request is received and (parked=false or state≠OFF or authenticationAccepted=false or rollbackAvailable=false), the update manager SHALL reject that request before handover to the external update service. |
| `ACC-23` | `OTAUpdate` | When an installation request is received and parked=true and state=OFF and authenticationAccepted=true and rollbackAvailable=true, the update manager SHALL accept that request for external handover by the end of the current tick. |
| `ACC-27` | `StopAndGo` | When resume is sampled in HOLD and restartEligible=true and no restart handshake is pending, the ACC system SHALL initiate release by the end of the current tick. |
| `ACC-28` | `StopAndGo` | When a pending valid release request receives releaseAck and restartEligible remains true, the ACC system SHALL enter ACTIVE/STARTING by the end of the current tick unless a higher-priority transition applies. |
| `ACC-29` | `OTAUpdate` | For every installation request, the recorder SHALL append request ID, decision and reason by the end of the next tick, and SHALL append each subsequently received external outcome with the same request ID by the end of the next tick after receipt. |
| `ACC-30` | `StopAndGo` | When hold acceptance or release readiness is rejected or times out as defined in Section 6, the ACC system SHALL enter UNAVAILABLE by the end of the current tick unless enabled=false. |

OTA installation is handled by an external service. It returns `Accepted` or `Rejected`. An accepted request can later receive `Success`, `Failed`, or `RolledBack`. A missing outcome remains `Pending`. The platform enforces the `OFF` precondition for installation and prevents ACC enablement while installation is in progress. The full update lifecycle is outside the implementation scope. ACC-29 makes C04 logging independent of changes in the ACC state.

## 9. Local bindings and domain inputs

In FieSta, a binding has the form `B = [E, F]`, where `E` is a concrete model element and `F` is a feature (X1, section 5.2.1, PDF page 148). The P3 binding comparison uses the same feature selection for both cases.

The table compares the target channel and the resulting diagnostic configuration in each binding case.

| Case | Local binding | `radarFront` | `cameraFront` |
| --- | --- | --- | --- |
| B0, P3 reference configuration | `[vehicle.cameraFront, EnhancedDiag]` | Basic validation | Basic validation and confidence check |
| B1, supplementary binding case | `[vehicle.radarFront, EnhancedDiag]` | Basic validation and confidence check | Basic validation |

The `EnhancedDiag` binding enables the confidence check without a separate `ConfidenceCheck` feature. Constraint `C_ED` has `M = SensorChannel` and `F = EnhancedDiag`. The target must be an available and confidence-capable channel of the product. Limit the binding to one per channel. `EnhancedDiag` requires at least one binding, and `StandardDiag` uses none. The radar adapter must provide normalized confidence when bound. The global count and capability predicates adapt the FieSta `C = [M, F, A, D]` constraint for this case study (X1, sections 5.2.2–5.2.4).

Each accepted binding yields a target `ChannelMonitor` with `confidenceCheckEnabled = true` and `threshold = 0.7`. Its trace refers to the binding, `C_ED`, and ACC-18. Common validation continues on all channels. D5 defines the operation, D6 defines the binding-dependent guard, D7 prepares the executable family plan, and A4 applies it to the product.

The table identifies which information is supplied as input and which results the derivation must produce.

| Origin | Manually provided | What counts as a derivation result |
| --- | --- | --- |
| D2 domain library | `VehicleContext`, `SensorChannel`, and `InterfaceContract` types, stable IDs, and interface schema | These are hand-designed inputs. |
| Shared assets | `ACCController`, `Monitor`, `HMI`, `StopGo`, `Fusion`, `Recorder`, and `Update` templates and feature-to-asset mappings | The reference architecture and templates are hand-designed inputs. |
| A1 domain instance | Vehicle context, available radar and camera channels, channel types and capabilities, and platform services | The physical channel inventory is supplied as domain data. |
| A2 configuration and binding | Feature selection, global profile, and concrete channel bindings | Selection and binding are configuration inputs. |
| A4 target model | A4 uses the supplied assets, configuration, and bindings to generate the target model. | Asset selection and instantiation, port connections, policies, monitor parameters, applicable requirements, and trace entries count when produced by executed rules. |

A1 provides the context and channel inventory. Validate the inventory against the feature selection and reject missing required channels before derivation. A4 carries the required channel references into a new target model namespace and derives the ACC assembly. Trace entries distinguish copied, derived, and manually authored elements.

## 10. Derivation contract and acceptance

When `HapticWarning` is selected, include the relationship between `HMIManager` and the platform service that vibrates the steering wheel (ACC-20).

The diagram shows the intended structural paths from sensor channels through control and diagnostics to the platform and driver interfaces.

```mermaid
flowchart TD
    sensor["SensorChannel (1–2 radar or camera adapters)"] --> perception["Perception / target selection"]
    sensor --> monitor["ChannelMonitor (1–2, extra check when bound)"]
    perception --> controller["ACCController / speed and gap"]
    monitor --> supervisor["Supervisor / diagnostics"]
    controller --> vehicle["VehicleInterface / ControlRequest (vRef)"]
    supervisor --> vehicle
    supervisor --> hmi["HMIManager / cluster and acoustic warnings"]
    hmi --> logging["EventRecorder / UpdateManager"]
    stopgo["StopGoCoordinator"] --> vehicle
```

The requirements below define the acceptance criteria for derivation.

| ID | Requirement |
| --- | --- |
| `DER-01` | For each valid input set, the derivation system SHALL produce a resolved structural product model containing no unresolved mandatory variation point. |
| `DER-02` | For every generated model element, the derivation system SHALL record its source asset or domain element, transformation rule and configuration or binding decision. |
| `DER-03` | For each product model, the documentation generator SHALL produce the selected features, derived parameters, applicable requirement IDs, structure and trace references from that same model. |
| `DER-04` | When feature, domain or binding validation fails, the derivation system SHALL reject the input set without publishing a valid product result. |
| `DER-05` | For identical versioned inputs and rule sets, the derivation system SHALL produce semantically identical normalized product models and documentation content. |
| `DER-06` | When a selected feature or valid binding has no required transformation mapping, the derivation system SHALL reject derivation with an unresolved-mapping diagnostic before publication. |
| `DER-07` | When a requirement applicability predicate evaluates to true, the derivation system SHALL include that requirement in the product documentation independently of the product ID. |
| `DER-08` | When any mandatory output check fails, the derivation system SHALL mark the run as failed and keep its outputs outside the accepted-product directory. |

The case-study outputs are a SysML v2 model that can be read back in the native tool, a structural view and documentation generated from the model, and a trace record. Assess parsing, binding predicate evaluation, and vehicle-level requirement satisfaction separately.

### Observed verification status

The following table compares each derivation requirement with the evidence obtained for the four reference products. Each assessment identifies what was checked and how far the result supports the requirement.

| Requirement | Assessment | Evidence and scope |
| --- | --- | --- |
| `DER-01` | Verified for the inspected structural decisions in P1–P4. | All four profiles produced a structural product model. SysML v2 read-back checks confirmed the expected modules, monitor settings, speed limits, restart policy and HMI structure. Coverage of every mandatory variation point for arbitrary valid inputs remains open. |
| `DER-02` | Partially verified. | The product traces record the origins of channel monitors, selected architecture modules and restart policies. For example, the P3 camera monitor can be traced to `cameraFront`, binding `B0`, the monitor transformation rule and `ACC-18`. Element-level trace coverage remains incomplete for HMI parts and endpoints. |
| `DER-03` | Verified for P1–P4 with requirement-to-binding references. | Each product XMI supplied the data for its HTML report and SVG structural view. The outputs were checked for selected features, derived parameters, applicable requirement IDs and product structure. For P3 and P4, the report also identifies `B0` and `cameraFront` alongside `ACC-18`. Broader element-level provenance is assessed under `DER-02`. |
| `DER-04` | Partially verified. | An invalid P3 binding caused the Ant workflow to stop at `validate-bindings`, before transformation. A separate pure::variants trial rejected an invalid feature configuration. End-to-end rejection before publication was demonstrated for the binding failure; equivalent feature- and domain-failure runs remain unverified. |
| `DER-05` | Verified in the P1–P4 restoration experiment. | After the shared threshold was restored to `0.7` and all four profiles were regenerated, the recorded SHA-256 values matched the baseline for the transformation file and all 16 product outputs. The run records captured profile-input hashes retrospectively, which limits the evidence for input identity across runs. |
| `DER-06` | Partially supported; the missing-mapping case remains unverified. | The asset resolver reports an error if a mapping names an asset that does not resolve to exactly one catalog entry. A missing mapping rule for a selected feature or valid binding is a distinct failure case. No recorded trial demonstrates rejection before publication for that case. |
| `DER-07` | Verified for the implemented predicates and P1–P4. | The resolver evaluates the applicability predicates from the baseline using feature selections and local bindings. The resulting reports contain 18, 25, 27 and 31 applicable ACC requirements for P1 through P4, respectively. Inspection of the resolver confirmed that applicability is determined independently of the product ID. |
| `DER-08` | Output error detection demonstrated; publication handling remains unverified. | Product validation detected the deliberately incorrect P3 camera threshold of `0.8`. The trial did not establish that a failed mandatory output check marks the entire run as failed and keeps its outputs outside the accepted-product directory. |

## 11. References, revision history, and notation

### References

- **X1.** Hugo Arboleda and Jean-Claude Royer, *Model-Driven and Software Product Line Engineering*. Section 1.4 (PDF page 17), binding and constraints (PDF pages 148–153), process (PDF pages 168–170), and rules, decisions, and workflow (PDF pages 190–196). The printed-to-PDF page offset varies across chapters.
- **X3.** Tim Weilkiens, Marco Forlingieri, and Vince Molnár, *Next Generation MBPLE with SysML v2: Feature Modeling, Variability Modeling, and API Potentials*, PDF pages 5–12. Native variability, specialization, and standalone product models. [DOI 10.1002/iis2.70058](https://doi.org/10.1002/iis2.70058)
- **N1.** Kang et al., *Feature-Oriented Domain Analysis (FODA) Feasibility Study*, CMU/SEI-90-TR-021, sections 5.1.1–5.1.4, PDF pages 40–45. Methodological basis for defining features, groups, and rules.

### Revision history

- **Since 0.3.** Clarified the active-state invariant, leaving the operating range, transition priorities, the starting substate, retention and invalidation of the lead vehicle departure observation, manual restart, warnings from `HOLD`, platform handshakes, fusion data, OTA logging, feature-based applicability, typed restart policies, local bindings, and the boundary between manual input and derivation. The detailed review is recorded in the implementation atlas.
- **0.6.** Incorporated J5 and J6 into Sections 4–7.
- **0.7.** Specified steering-wheel vibration in ACC-20 and added the corresponding model relationship in Section 10. The D1 project description (R01) records the reference profiles.

### Notation

The notation used in the requirements and constraint registers is summarized below.

| Notation | Meaning |
| --- | --- |
| Rxx | Project work product, possibly comprising multiple files. |
| Cxx, C_ED | Project rule or constraint. |
| ACC-xx | ACC product requirement. |
| DER-xx | Derivation system requirement. |
| D / A | Domain- or application-engineering phase. |
| J | Approved case-study decision. |

R and C are project identifiers. For example, R04 is produced in the D3 extension and contains the parameter rules C05–C07. An interface contract describes what a component can expect and what it provides, including preconditions and postconditions. A constraint is one checkable part of such an agreement. For example, `Perception` produces one `TargetState` record per tick, with fields, timestamps, and fault reasons. Sample freshness limits the age of a required sample to 0.2 s.

## Appendix A. Work products R00–R15

File names are planned implementation names. P1 is used as the file-name example for all four profiles. Edit the native model as the source of truth and produce its verified export from that model.

The table maps work-product identifiers to their planned files and roles in the process.

| ID / phase | Work product | Planned files and status |
| --- | --- | --- |
| R00 / Baseline | Scope, requirements, and decisions | Approved baseline. This Markdown file is the readable specification. Planned structured inputs include `ACC_scope.md` and `ACC_requirements.json`. |
| R01 / D1 | Project description and tool settings | `project.json`, `README.md`. Track versions, directories, and tool paths in Git. |
| R02 / D2 | Domain, intermediate, and target types | `ACCDomain.sysml`, `ACCDomain.ecore`, `Product.ecore`, `Binding.ecore`, `Decision.ecore`, `mapping.md`. Manually define types and the explicit SysML v2-to-EMF mapping. |
| R03 / D3 | Feature model and selection constraints | `ACC_features.xfm`. pure::variants is the authoritative feature source for the groups and C01–C04. |
| R04 / D3 extension | Typed parameter derivation | `parameter_rules.json`. C05–C07 derive `restartPolicy`. |
| R05 / D4 | Binding constraints and evaluation | `binding_constraints.json`, `binding_validation.evl`. Check agreement between the JSON declaration and EVL evaluation of C08–C09 and C_ED. |
| R06 / ARCH | Shared assets and mappings | `ACC_assets.sysml`, `ACC_assets.xmi`, `feature_asset_map.json`, optional `ACC_CleanDirect.mdzip`. XMI is a versioned projection of the SysML assets. The Cameo model supports the comparison. |
| R07 / D5 | Transformation and documentation rules | `rules.etl`, `product_validation.evl`, `documentation.egl`, `catalog.json`, `adapter/`. Project-authored ACC rules, import/export, and adapters. |
| R08 / D6 | Rule application decision model | `decisions.json`. Guards, local binding matches, ordering, and conflict policy. |
| R09 / D7 | Generated family workflow | `workflow.generated.xml`. Executable Ant/Epsilon workflow generated from the decision model for the product family. |
| R10 / A1 | Concrete environmental domain model | `P1.domain.sysml`, `P1.domain.xmi`. Channel inventory and platform services. XMI is the verified export of the SysML v2 input. |
| R11 / A2 | Product selection, parameters, and bindings | `P1.vdm`, `P1.selection.json`, `P1.parameters.json`, `P1.bindings.xmi`. VDM holds the selection, JSON holds the exported selection and derived parameters, and the binding file holds the manual local decisions. |
| R12 / A3 and its input checks | Input validation report | `P1.validation.json`. Separate feature, domain, and binding statuses and exact input hashes. |
| R13 / A4 | Derived product model | `P1.product.xmi`, `P1.product.sysml`. ETL produces XMI. Check the serialized, read-back SysML v2 equivalent against it. |
| R14 / A4 | Model-derived view and documentation | `P1.structure.svg`, `P1.documentation.html`. View export depends on the modeling tool pilot. EGL generates the HTML. Both reflect the same R13 model. |
| R15 / A4 | Trace and run evidence | `P1.trace.json`, `P1.run.json`. Origins in rules, assets, requirements, and bindings plus input and output versions and statuses. Use no separate creation date. |

## Appendix B. Constraint register

Use the register below to locate the source and evaluation of each constraint.

| ID | Constraint | Source and evaluation |
| --- | --- | --- |
| C01 | `RadarCamera ⇒ HighPerfECU` | R03 / D3. Checked in A2 and before A3. |
| C02 | `AutoResume ⇒ StopAndGo` | R03 / D3. Checked in A2 and before A3. |
| C03 | `AutoResume ⇒ EnhancedDiag` | R03 / D3. Case-study packaging decision. |
| C04 | `OTAUpdate ⇒ EventRecorder` | R03 / D3. Logging per ACC-29. |
| C05 | `¬StopAndGo ⇒ restartPolicy = None` | R04 / D3 extension. Computed in A2. |
| C06 | `StopAndGo ∧ ¬AutoResume ⇒ restartPolicy = ManualConfirm` | R04 / D3 extension. Computed in A2. |
| C07 | `AutoResume ⇒ restartPolicy = AutoWindowThenConfirm` | R04 / D3 extension. Computed in A2. |
| C08 | For `EnhancedDiag`, one or more distinct bound channels, up to the number available. | R05 / D4. Checked in A3. |
| C09 | For `StandardDiag`, zero `EnhancedDiag` bindings. | R05 / D4. Checked in A3. |
| C_ED | Each binding is `[existing confidence-capable SensorChannel, EnhancedDiag]`. Each pair is unique. | R05 / D4. Checked in A3. |

## Appendix C. Phase inputs and outputs

R01 appears explicitly wherever the shared project environment and versions are required. K01 is the external vehicle channel and platform-service inventory that A1 turns into a domain model. The table records versioned data dependencies. Ordering follows these dependencies where a phase needs an earlier result.

| Phase | Required inputs | New outputs |
| --- | --- | --- |
| D1 | R00 | R01 |
| D2 | R00, R01 | R02 |
| D3 | R00, R01, R02 | R03, R04 |
| D4 | R00, R01, R02, R03 | R05 |
| ARCH | R00, R01, R02, R03, R04 | R06 |
| D5 | R00, R01, R02, R03, R04, R05, R06 | R07 |
| D6 | R01, R02, R03, R04, R05, R07 | R08 |
| D7 | R01, R02, R07, R08 | R09 |
| A1 | R00, R01, R02, R07, K01 | R10 |
| A2 | R00, R01, R03, R04, R05, R10 | R11 |
| A3 | R01, R02, R03, R04, R05, R10, R11 | R12 |
| A4 | R01, R02, R06, R07, R09, R10, R11, R12 | R13, R14, R15 |

## Appendix D. Windows toolchain plan

The primary work environment is Windows with local file exchange. pure::variants is the primary feature and configuration tool. Cameo is planned for the small Clean/Direct comparison and any available connector trial. Eclipse SysML v2 Pilot is planned for the native domain and target models. Direct Cameo-to-SysML v2 and pure::variants-to-SysML v2 connections remain unverified.

Epsilon supports validation, transformation, and documentation. The ACC EVL, ETL, and EGL rules, pure::variants export, SysML–EMF adapter, and D7 compiler require project implementation. The E0 pilot is intended to verify the exact build, plugin access, and view export. The Windows workflow can run without a parallel Debian environment. EML is the Epsilon model-merging language. Use the planned project manifest format in R01.

## Abbreviations

The table expands the abbreviations used throughout this specification.

| Abbreviation | Meaning |
| --- | --- |
| ACC | Adaptive Cruise Control |
| AE, DE | Application Engineering, Domain Engineering |
| AEBS | Advanced Emergency Braking System |
| AO-MD-PLE | Aspect-Oriented Model-Driven Product Line Engineering |
| API, CI | Application Programming Interface, Continuous Integration |
| ARCH, UTÓ | Architecture design and supplementary output verification |
| ASIL, ODD | Automotive Safety Integrity Level, Operational Design Domain |
| ATL | Atlas Transformation Language |
| AUT0–AUT3 | Automation scale relative to the intended outcome |
| BAPO | Business, Architecture, Process, Organization |
| BoF, VP, RQ, ID | Bill of Features, Variation Point, Research Question, Identifier |
| COPA, DSSA | Component-Oriented Platform Architecting, Domain-Specific Software Architecture |
| D1–D7, A1–A4 | FieSta domain and application engineering phases |
| DE4SDV, AAOS | Digital Engineering for Software-Defined Vehicles, Android Automotive OS |
| DOI, ISBN | Digital Object Identifier, International Standard Book Number |
| ECU | Electronic Control Unit |
| Ecore, EMF | EMF metamodel representation, Eclipse Modeling Framework |
| EGL, EGX | Epsilon Generation Language, EGL orchestration language |
| EML, ETL, EVL | Epsilon Merging Language, Epsilon Transformation Language, Epsilon Validation Language |
| FAST | Family-Oriented Abstraction, Specification and Translation |
| FieSta | Fine-grained scope definition, configuration, and derivation of model-driven and software product lines |
| FODA, FORM | Feature-Oriented Domain Analysis, Feature-Oriented Reuse Method |
| FTS, V&V | Featured Transition Systems, Verification and Validation |
| HMI, HUD | Human–Machine Interface, Head-Up Display |
| KobrA, QADA | Komponentenbasierte Anwendungsentwicklung, Quality-driven Architecture Design and Analysis |
| M / Terv / K | Management, design, and detailed elaboration |
| M2M, M2T, DSL, IR | Model-to-Model, Model-to-Text, Domain-Specific Language, Intermediate Representation |
| MB-SPLE, MBPLE, MD-SPL | Model-Based Software Product Line Engineering, Model-Based Product Line Engineering, Model-Driven Software Product Line |
| MOFLT | Mission, Operational, Functional, Logical, Technical |
| oAW, OSGi | openArchitectureWare, Open Services Gateway initiative |
| OTA | Over-the-Air |
| PDF, JSON, XML, YAML | Portable Document Format, JavaScript Object Notation, Extensible Markup Language, YAML Ain't Markup Language |
| PLEML, SYSMOD | Product Line Engineering Modeling Language, The Systems Modeling Toolbox |
| PV, VDM | pure::variants, Variant Description Model |
| SEI, CMU, VTT | Software Engineering Institute, Carnegie Mellon University, VTT Technical Research Centre of Finland |
| SHA | Secure Hash Algorithm |
| SysML, UML, OCL | Systems Modeling Language, Unified Modeling Language, Object Constraint Language |
| T / R / N / ? / * | Direct support, partial support, no demonstrated direct support, undetermined, limited or inherited audit |
| XMI | XML Metadata Interchange |
