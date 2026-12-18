#!/usr/bin/env bash

# Open the GUI after the drone exists, so its visuals load with the scene.
WORLD="${1:?Usage: start_gz_gui.sh WORLD}"
PX4_ROOT="/root/PX4-Autopilot"
export GZ_IP=127.0.0.1

printf 'Waiting for harpia_0 in %s...\n' "$WORLD"
model_ready=false
for ((attempt = 0; attempt < 60; attempt++)); do
    scene=$(gz service -s "/world/$WORLD/scene/info" \
        --reqtype gz.msgs.Empty --reptype gz.msgs.Scene \
        --timeout 1000 --req '' 2>/dev/null)
    if [[ "$scene" == *'name: "harpia_0"'* ]]; then
        model_ready=true
        break
    fi
    sleep 1
done
if [[ "$model_ready" != true ]]; then
    printf 'Drone not found in %s; check the PX4 pane.\n' "$WORLD" >&2
    exit 1
fi

# Use the same resource paths as the simulator server.
if [[ -f "$PX4_ROOT/build/px4_sitl_default/rootfs/gz_env.sh" ]]; then
    source "$PX4_ROOT/build/px4_sitl_default/rootfs/gz_env.sh"
else
    export GZ_SIM_RESOURCE_PATH="$GZ_SIM_RESOURCE_PATH:$PX4_ROOT/Tools/simulation/gz/models:$PX4_ROOT/Tools/simulation/gz/worlds"
    export GZ_SIM_SYSTEM_PLUGIN_PATH="$GZ_SIM_SYSTEM_PLUGIN_PATH:$PX4_ROOT/build/px4_sitl_default/src/modules/simulation/gz_plugins"
fi
gz sim -g &
gui_pid=$!
trap 'kill -INT "$gui_pid" 2>/dev/null || true' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Frame the takeoff platform once, allowing free camera movement afterwards.
for ((attempt = 0; attempt < 30; attempt++)); do
    if ! kill -0 "$gui_pid" 2>/dev/null; then
        wait "$gui_pid"
        exit $?
    fi
    if gz service -s /gui/move_to/pose \
        --reqtype gz.msgs.GUICamera --reptype gz.msgs.Boolean \
        --timeout 1000 \
        --req 'pose: {position: {x: -1.6, y: -1.6, z: 1.3}, orientation: {x: -0.095, y: 0.23, z: 0.371, w: 0.895}}' \
        >/dev/null 2>&1; then
        break
    fi
    sleep 1
done
wait "$gui_pid"
