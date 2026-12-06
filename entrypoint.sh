#!/bin/bash

set -e
set -o pipefail

cd /home/container

# Update Rust only when enabled in the egg or server settings.
if [[ "${STEAMCMD_UPDATE_SERVER:-0}" == "1" ]]; then
    if [[ ! -x ./steamcmd/steamcmd.sh ]]; then
        printf 'Installing SteamCMD\n'
        mkdir -p ./steamcmd
        curl --fail --silent --show-error --location \
            'https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz' \
            | tar -xzf - -C ./steamcmd
    fi

    update_args=(258550 -beta new-engine)
    if [[ "${VALIDATE_SERVER_FILES:-0}" == "1" ]]; then
        update_args+=(validate)
    fi

    printf 'Updating Rust Dedicated Server from the new-engine branch\n'
    ./steamcmd/steamcmd.sh \
        +force_install_dir /home/container \
        +login anonymous \
        +app_update "${update_args[@]}" \
        +quit
fi

# Check the runtime binary before handing off to Rust or Carbon.
case "$(uname -m)" in
    x86_64|amd64) default_runtime=linux-x64 ;;
    aarch64|arm64) default_runtime=linux-arm64 ;;
    *) default_runtime="linux-$(uname -m)" ;;
esac

runtime="${FERRITE_RUNTIME:-$default_runtime}"
server_binary="/home/container/bin/$runtime/RustDedicated"

if [[ ! -x "$server_binary" ]]; then
    printf 'Ferrite executable is missing or non-executable at %s\n' \
        "$server_binary" >&2
    exit 1
fi

printf 'Ferrite executable check passed for %s\n' "$server_binary"

printf 'Looking for Ferrite ICU libraries\n'
find /home/container -name 'libicu*.so*' -print

icu_dir="/home/container/bin/$runtime"
icu_library="$icu_dir/libicuuc.so.79.1"

if [[ -f "$icu_library" ]]; then
    printf 'Checking dependencies of %s\n' "$icu_library"
    LD_LIBRARY_PATH="$icu_dir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        ldd "$icu_library" || true
else
    printf 'ICU library missing from %s\n' "$icu_dir"
fi

icu_dir="/home/container/bin/$runtime/shared/Microsoft.NETCore.App/11.0.0"

if [[ ! -r "$icu_dir/libicuuc.so.79.1" ]]; then
    printf 'Ferrite ICU library missing or unreadable in %s\n' "$icu_dir" >&2
    exit 1
fi

printf '\n--- ICU dependency check ---\n'
ldd --version | head -n 1 || true

for library in libicudata.so.79.1 libicuuc.so.79.1 libicui18n.so.79.1; do
    printf '\n--- %s ---\n' "$library"
    ls -l "$icu_dir/$library" || true
    ldd "$icu_dir/$library" 2>&1 || true
done

export LD_LIBRARY_PATH="$icu_dir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
printf 'Added Ferrite ICU directory to the library search path: %s\n' "$icu_dir"
# Diagnostic boot. Use W1's normal arguments without loading Carbon.
if [[ "${FERRITE_VANILLA_TEST:-0}" == "1" ]]; then
    printf 'Starting Ferrite without Carbon for this boot\n'
    exec env -u LD_PRELOAD /bin/bash /start_server.sh
fi

# Install the Carbon build made for Ferrite.
carbon_url='https://github.com/CarbonCommunity/Carbon/releases/download/edge_3.0_build/Carbon.Linux.Debug.Ferrite.tar.gz'
carbon_archive="$(mktemp)"
trap 'rm -f -- "$carbon_archive"' EXIT

printf 'Installing Carbon Ferrite\n'
curl --fail --silent --show-error --location "$carbon_url" \
    --output "$carbon_archive"
tar -xzf "$carbon_archive" -C /home/container

rm -f -- "$carbon_archive"
trap - EXIT

# Install the existing stdin patch.
mkdir -p ./HarmonyMods
cp /LinuxStdinSupport.dll ./HarmonyMods/LinuxStdinSupport.dll

# Use the image's launcher by default. Set this to 0 to use a custom launcher.
if [[ "${USING_ORIGINAL_START_SERVER_SCRIPT:-1}" == "1" ]]; then
    cp /start_server.sh ./start_server.sh
fi

if [[ ! -r ./start_server.sh || ! -f ./carbon.sh ]]; then
    printf 'Carbon startup requires carbon.sh and start_server.sh\n' >&2
    exit 1
fi

# Preserve Carbon's environment setup and hand off to the W1 launcher.
sed -i '10c\source ./start_server.sh' ./carbon.sh
exec /bin/bash ./carbon.sh
