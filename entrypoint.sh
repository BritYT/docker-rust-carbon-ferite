#!/bin/bash

# Change Directory
cd /home/container

# Install steamdcmd
mkdir -p ./steamcmd
curl -sqL "https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz" | tar zxf - -C ./steamcmd/.

shopt -s nullglob # allow pattern matching failure to omit result instead of returning the pattern used

# Update server

if [[ "${STEAMCMD_UPDATE_SERVER}" == "1" ]]; then
	rm -rf /home/container/steamapps

	if [[ "${VALIDATE_SERVER_FILES}" == "1" ]]; then
		./steamcmd/steamcmd.sh +force_install_dir /home/container +login anonymous +app_update 258550 validate -beta new-engine +quit
	else
		./steamcmd/steamcmd.sh +force_install_dir /home/container +login anonymous +app_update 258550 -beta new-engine +quit
	fi
fi

carbon_url="https://github.com/CarbonCommunity/Carbon/releases/download/edge_3.0_build/Carbon.Linux.Debug.Ferrite.tar.gz"
carbon_archive="$(mktemp)" || exit 1

if ! curl --fail --silent --show-error --location "$carbon_url" -o "$carbon_archive" \
    || ! tar -xzf "$carbon_archive" -C /home/container; then
    rm -f "$carbon_archive"
    echo "Failed to install Carbon Ferrite" >&2
    exit 1
fi

rm -f "$carbon_archive"

# Copy harmony mod to fix the stdin
mkdir -p HarmonyMods
cp /LinuxStdinSupport.dll ./HarmonyMods/LinuxStdinSupport.dll


# Hijack carbon's startup command so we can inject our own script
sed -i "10c\
source ./start_server.sh
" carbon.sh
if [[ "${USING_ORIGINAL_START_SERVER_SCRIPT}" == "1" ]]; then
	cp /start_server.sh ./start_server.sh
fi

# Run server
chmod +x ./carbon.sh
./carbon.sh
