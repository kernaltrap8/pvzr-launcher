#!/usr/bin/env bash
# pvz-launcher Copyright (C) 2025 kernaltrap8
# This program comes with ABSOLUTELY NO WARRANTY
# This is free software, and you are welcome to redistribute it
# under certain conditions
set -eou pipefail

# Launcher for patched/cracked PVZ:Reloaded
# Can be downloaded from https://archive.org/details/who_jerking_their_shit_off_to_pvz_porn
# (sorry about the link, I didn't upload it)

# Save original WINEPREFIX if set
if [[ -v WINEPREFIX ]]; then
    original_pfx="$WINEPREFIX"
fi
export WINEPREFIX="$PWD/pfx"
EA_KILL_WAIT_TIME=14
spinner_chars='|/-\'

# spinner function
# arguments:
#   1 -> optional condition command (as string)
#   2 -> optional interval in seconds (default 0.1)
#   3 -> optional fixed duration in seconds (if no condition provided)
spinner_wait() {
    local condition_cmd=${1:-}
    local interval=${2:-0.1}
    local duration=${3:-0}
    local spin_index=0
    local elapsed=0

    printf " "  # initial spinner space

    if [ -n "$condition_cmd" ]; then
        # spin until condition is true
        while ! eval "$condition_cmd"; do
            printf "\b${spinner_chars:spin_index:1}"
            spin_index=$(( (spin_index + 1) % 4 ))
            sleep "$interval"
        done
    else
        # spin for fixed duration
        while (( $(echo "$elapsed < $duration" | bc -l) )); do
            printf "\b${spinner_chars:spin_index:1}"
            spin_index=$(( (spin_index + 1) % 4 ))
            sleep "$interval"
            elapsed=$(echo "$elapsed + $interval" | bc)
        done
    fi

    printf "\b \b"  # erase spinner
}

# Check if the prefix directory exists
if [ ! -d "$WINEPREFIX" ]; then
    echo "Creating Wine prefix..."
    mkdir -p "$WINEPREFIX"
    WINEPREFIX="$PWD/pfx" wineboot -i
fi

if ! [ -f "$WINEPREFIX/.pvz_dlls_installed" ]; then
  echo "This is a file used by the PVZ:Replanted launcher." >"$WINEPREFIX/.pvz_dlls_installed"
  echo "Installing required libraries..."
  winetricks -q vcrun2019 corefonts dotnet48 directx9 dxvk
fi

# -----------------------
# Start installer
# -----------------------
wine "$PWD/EAappInstaller.exe" >/dev/null 2>&1 &

echo -n "Waiting for EA Desktop to initialize... "
# Wait until exactly 8 EA Desktop processes exist
spinner_wait "[ \$(pgrep -f 'EA Desktop' | wc -l) -eq 8 ]" 0.016
echo -e "\nDone."
sleep 1

# -----------------------
# Launch game
# -----------------------
echo -e "Launching PVZ:Replanted.\nThe EA App will be closed after the game has launched."
wine "$PWD/Replanted.exe" >/dev/null 2>&1 &

# -----------------------
# Wait a bit and clean up EA Desktop
# -----------------------
echo -n "Waiting until it's safe to terminate the EA App... "
spinner_wait "" 0.016 "$EA_KILL_WAIT_TIME" || true
echo -ne "\n"

echo -n "Terminating EA Desktop processes... "
spin_index=0
interval=0.1

while true; do
    # get all matching PIDs
    mapfile -t ea_pids < <(pgrep -f "EA Desktop" || true)
    
    # if no more processes, break
    if [ ${#ea_pids[@]} -eq 0 ]; then
        break
    fi

    # kill each PID individually
    for pid in "${ea_pids[@]}"; do
        kill -SIGKILL "$pid" || true
    done

    # spinner update
    printf "\b${spinner_chars:spin_index:1}"
    spin_index=$(( (spin_index + 1) % 4 ))

    sleep "$interval"
done

# erase spinner cleanly
printf "\b \b"

echo -e "\nAll EA Desktop processes terminated."

# -----------------------
# Reset WINEPREFIX if it was originally set
# -----------------------
if [[ -v original_pfx ]]; then
    export WINEPREFIX="$original_pfx"
fi
