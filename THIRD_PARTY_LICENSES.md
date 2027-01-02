# Third-party source and resource notices

## RVC Native engine

VoiceTone integrates source derived from `w-okada/voice-changer`, branch `v.3`,
referenced commit `0907c0c8089aa62c79e95a885483b9190167843e`.

- Project: https://github.com/w-okada/voice-changer
- Integrated component: `src/engines/rvc`
- License: MIT
- Copyright: Copyright (c) 2026 w-okada
- Complete upstream MIT license: `Engine/RVCNative/LICENSE`

The MIT license covers this source code. It does not grant rights to any
third-party RVC `.pth`, `.pt`, `.index`, dataset, audio, image, or metadata
resource that may be imported by a user.

No voice model or HuBERT/RMVPE dependency is bundled in VoiceTone. A user
must verify the rights and license of each model and dependency before use.

## Component inventory

| Component | Source | Version/Commit | License | Copyright/notice | Distribution |
|---|---|---|---|---|---|
| VoiceTone original source | BeruXBoss/VoiceTone | Repository current commit | Not claimed as a repository-wide MIT license | BeruXBoss | Source/distribution as provided |
| RVC Native engine | w-okada/voice-changer `src/engines/rvc` | branch `v.3`, commit `0907c0c8089aa62c79e95a885483b9190167843e` | MIT | Copyright (c) 2026 w-okada | Source notice and license included |
| RVC static library | Built from integrated RVC Native source | Repository current commit | MIT for source-derived code | w-okada attribution retained | Binary linked into package |
| MobileSubstrate dependency | External jailbreak dependency | Not bundled; workflow dependency declared | External license terms | Third-party owner | Not redistributed in DEB |
| PreferenceLoader dependency | External jailbreak dependency | Not bundled; workflow dependency declared | External license terms | Third-party owner | Not redistributed in DEB |
| RVC `.pth`/`.pt` models | User supplied | Version varies | Model-owner license required | Model-owner attribution required | Not bundled |
| HuBERT/ContentVec dependencies | User supplied | Version varies | Dependency-owner license required | Dependency-owner attribution required | Not bundled |
| RMVPE/AstraF0 dependencies | User supplied | Version varies | Dependency-owner license required | Dependency-owner attribution required | Not bundled |
| RVC `.index` files | User supplied | Version varies | File-owner license required | File-owner attribution required | Not bundled |
| Dataset, audio, image, and font resources | No third-party resources are knowingly bundled for inference | N/A | N/A | N/A | No bundled model/data claim |

The repository-wide license is not asserted as MIT. MIT attribution above
applies only to the identified upstream RVC source component.
