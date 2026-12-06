#!/bin/bash

cd /home/container || exit 1

if [[ -z "${SERVER_PORT:-}" ]]; then
    printf 'SERVER_PORT is missing\n' >&2
    exit 1
fi

mkdir -p logs/archive || exit 1
shopt -s nullglob
old_logs=(logs/*.log)
if (( ${#old_logs[@]} > 0 )); then
    mv -- "${old_logs[@]}" logs/archive/ || exit 1
fi

log_file="logs/$(date +%Y-%m-%d_%H-%M-%S).log"

if [[ ! -x ./RustDedicated ]]; then
    printf 'The RustDedicated launcher is missing or non-executable\n' >&2
    exit 1
fi

args=(-logFile - -batchmode +server.port "$SERVER_PORT")

add_arg() {
    if [[ -n "$2" ]]; then
        args+=("$1" "$2")
    fi
}

add_arg +server.queryport "${QUERY_PORT:-}"
add_arg +server.identity "${SERVER_IDENTITY:-}"
add_arg +server.gamemode "${GAMEMODE:-}"
add_arg +server.hostname "${HOSTNAME:-}"
add_arg +server.description "${DESCRIPTION:-}"
add_arg +server.url "${SERVER_URL:-}"
add_arg +server.headerimage "${SERVER_IMG:-}"
add_arg +server.logoimage "${SERVER_LOGO:-}"
add_arg +server.maxplayers "${MAX_PLAYERS:-}"
add_arg +server.tags "${SERVER_TAGS:-}"

if [[ -n "${MAP_URL:-}" ]]; then
    args+=(+server.levelurl "$MAP_URL")
else
    add_arg +server.worldsize "${WORLD_SIZE:-}"
    add_arg +server.seed "${WORLD_SEED:-}"
fi

# Preserve the existing convention of space-separated extra arguments.
if [[ -n "${ADDITIONAL_ARGS:-}" ]]; then
    read -r -a extra_args <<< "$ADDITIONAL_ARGS"
    args+=("${extra_args[@]}")
fi

printf 'Launching RustDedicated on port %s\n' "$SERVER_PORT" | tee -a "$log_file"

./RustDedicated "${args[@]}" 2>&1 \
    | ts '[%Y-%m-%d %H:%M:%.S]' \
    | tee -a "$log_file"

rust_exit=${PIPESTATUS[0]}
printf 'RustDedicated exited with code %s\n' "$rust_exit" | tee -a "$log_file"
exit "$rust_exit"
