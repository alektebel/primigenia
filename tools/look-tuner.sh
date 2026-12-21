#!/bin/bash
# Taller de aspecto (look tuner): opens the tool on the discrete GPU. For the owner; agents use `make look-tuner` (software GL).
# Guide: docs/guides/taller-de-aspecto.md. Edits are written to godot/data/looks/overrides.json when you press "Guardar".
# Optional: tools/look-tuner.sh -- --creature=merodeador   (start on one creature)   ...  -- --en   (English)
cd "$(dirname "$0")/.." || exit 1
DISPLAY="${DISPLAY:-:0}" __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only \
  exec godot --path godot --rendering-method forward_plus --rendering-driver vulkan res://devtools/look_tuner/look_tuner.tscn "$@"
