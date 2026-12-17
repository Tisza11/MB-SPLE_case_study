# P3 diagnostic binding in Cameo

`ACC_CleanDirect.mdszip` contains two SysML v2 representations of the
P3 Fusion diagnostic example. In both representations, `confidenceCheck`
is owned by `monitor-cameraFront`. The radar monitor has no such element.

In `Direct`, the documentation attached to `confidenceCheck` states the
presence condition and identifies `cameraFront` as the target of binding
`B0`. A reader inspecting the camera monitor can reach this explanation
by opening its `confidenceCheck` element.

In `Clean`, the product structure and the variability mapping are held in
separate packages. Inspecting the `B0` dependency shows `EnhancedDiag`
as its client and `cameraFront` as its supplier. The channel and its
monitor are associated by their names in this example.

The Cameo inspection established which information could be recovered
from the model tree, documentation and dependency endpoints. The earlier
`verify-p3-binding.eol` run separately confirmed that `B0` resolves to
exactly one channel and that this channel supports confidence.

## Abbreviations

- ACC — Adaptive Cruise Control
- SysML — Systems Modeling Language