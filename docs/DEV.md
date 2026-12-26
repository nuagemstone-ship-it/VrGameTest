# Development notes

## Locked versions
All in `ci/versions.env`: Godot 4.8, OpenXR Vendors 5.2.1, Blender (`bpy`) 5.3.1. Godot 4.8's own Android build config names Vendors 5.2.1 as its match.

## Set up a new machine
`tools/setup.sh --blender --pictures` installs Godot to `~/.local/bin`, the vendors plugin to `addons/` (git-ignored), Blender's Python module, and a software Vulkan driver (without it pictures come out in the wrong colours). Then run `godot --headless --import`.

The cloud machine cannot build APKs, because Google's Android downloads are blocked there. GitHub Actions builds them.

## Checks before a push
- `godot --headless --import` shows no errors
- `for t in tests/*_test.gd; do godot --headless --xr-mode off --fixed-fps 72 -s $t; done` all PASS
- Pictures: `xvfb-run -a godot --xr-mode off -s tools/shot.gd -- res://scenes/test_room.tscn progress/name.png [camera x,y,z] [look at x,y,z]`
- Models: `python3 art/<name>.py`, then import again
- Sounds: after changing `music_parts.gd`, `sfx_parts.gd`, `sound_parts.gd` or `synth.gd`, run `godot --headless --xr-mode off -s tools/render_audio.gd` and commit `assets/audio/`
- Tests running side by side need their own empty `XDG_DATA_HOME`, because they share the save and settings files

## Builds
`.github/workflows/build-apk.yml` runs on every push to main and from the "Run workflow" button.
- Every push is built as a check. A release is published only for the manual button or a commit message containing `[release]`.
- Version is `0.1.<run number>` and the Android version code is the run number, so both always go up.
- Secrets `QUEST_KEYSTORE_BASE64` and `QUEST_KEYSTORE_PASSWORD` hold the signing key. Without them it does a check build with a throwaway key and makes no release.
- `ci/signing_cert_sha256.txt` is the public fingerprint of the key. The build fails if a different key is used.
- Never change the package name `com.vrgametest.game` or the key: updates would stop installing.

## Rendering
Mobile (Vulkan) renderer, which the Godot 4.8 XR setup page recommends for Quest 3. MSAA 4x, foveation on, 90 Hz target. No full-screen effects, which would also turn foveation off.

## Official docs when the sites are blocked
- Godot: `github.com/godotengine/godot-docs`, branch `4.8`, `tutorials/xr` and `tutorials/export`
- Vendors plugin: `github.com/GodotVR/godot_openxr_vendors`, tag `5.2.1-stable`, `docs/`
