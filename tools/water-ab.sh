#!/bin/bash
# Agua A/B: opens the water A/B pond on the discrete GPU (Forward+), for the owner. Agents never run this (they capture with
# software GL: godot/devtools/water_ab/capture.gd). Brief: docs/briefs/water-look.md.
# Keys: 1-4 variant A-D (Shift+1-4: right side), 0 no water, TAB split screen (the line follows the mouse), T time of day, W wind,
# V next fixed view, R a splash, H help, Esc quit. Mouse: drag to orbit, wheel to zoom. The frame time and the GPU time are on screen.
# To see a variant in the real valley instead:  CPORE_WATER=c ./primigenia.x86_64   (or make godot-play with CPORE_WATER=c)
cd "$(dirname "$0")/.." || exit 1
DISPLAY="${DISPLAY:-:0}" __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only \
  exec godot --path godot --rendering-method forward_plus --rendering-driver vulkan res://devtools/water_ab/water_ab.tscn "$@"
