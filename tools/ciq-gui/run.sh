#!/usr/bin/env bash
# Run a Garmin GUI tool inside the ciq-gui container, as you, on your X display,
# with ~/.Garmin shared so downloads and settings land on the host.
#   tools/ciq-gui/run.sh sdkmanager      -> Garmin SDK Manager (sign in, download devices)
#   tools/ciq-gui/run.sh simulator       -> Connect IQ simulator
#   tools/ciq-gui/run.sh <any command>
set -euo pipefail
SDK_DIR=$(ls -d "$HOME"/.Garmin/ConnectIQ/Sdks/connectiq-sdk-lin-* | sort | tail -1)
case "${1:-}" in
  sdkmanager) set -- "$HOME/.Garmin/sdk-manager/bin/sdkmanager" ;;
  simulator)  set -- "$SDK_DIR/bin/simulator" ;;
esac
XAUTH=${XAUTHORITY:-$HOME/.Xauthority}
exec docker run --rm ${CIQ_DETACH:+-d} --name "ciq-$(basename "$1")" \
  --user "$(id -u):$(id -g)" -e HOME="$HOME" -e DISPLAY="$DISPLAY" \
  -e XAUTHORITY="$XAUTH" -v "$XAUTH:$XAUTH:ro" \
  -v /tmp/.X11-unix:/tmp/.X11-unix \
  -v "$HOME/.Garmin:$HOME/.Garmin" \
  -v "$PWD:$PWD" -w "$PWD" \
  --network host --ipc host \
  ciq-gui "$@"
