#!/bin/bash

cd /home/container

# setup log stuff
mkdir -p logs/archive
mv ./logs/*.log logs/archive

SERVER_STARTED_AT=$(date +%Y-%m-%d_%H:%M:%S)

runtime="${FERRITE_RUNTIME:-linux-x64}"
target="/home/container/bin/$runtime/RustDedicated"

printf 'Ferrite runtime: %s\nFerrite executable: %s\n' "$runtime" "$target"
id
ls -ld /home/container/bin "/home/container/bin/$runtime" "$target"

if [[ ! -f "$target" ]]; then
    printf 'Ferrite executable is missing at the selected path\n'
    exit 1
fi

if [[ ! -x "$target" ]]; then
    printf 'Ferrite executable cannot be run by the container user\n'
    exit 1
fi

printf 'Ferrite executable check passed\n'

./RustDedicated -logFile - -batchmode \
	+server.port ${SERVER_PORT} \
    $( [ -n "${QUERY_PORT}" ] && printf "+server.queryport ${QUERY_PORT}" ) \
    $( [ -n "${SERVER_IDENTITY}" ] && printf "+server.identity ${SERVER_IDENTITY}" ) \
    +server.gamemode "${GAMEMODE}" \
    +server.hostname "${HOSTNAME}" \
    +server.description "${DESCRIPTION}" \
    +server.url "${SERVER_URL}" \
	+server.headerimage "${SERVER_IMG}" \
	+server.logoimage "${SERVER_LOGO}" \
	+server.maxplayers ${MAX_PLAYERS} \
	$( [ -z ${MAP_URL} ] && printf "+server.worldsize \"${WORLD_SIZE}\" +server.seed \"${WORLD_SEED}\"" || printf "+server.levelurl ${MAP_URL}" ) \
	$( [ -n "${SERVER_TAGS}" ] && printf "+server.tags \"${SERVER_TAGS}\"" ) \
	${ADDITIONAL_ARGS} \
    | ts '[%Y-%m-%d %H:%M:%.S]' | tee -a ./logs/${SERVER_STARTED_AT}.log

# if the "Log ended" string is not in the logs, the docker container was killed forcefully
if [ $? -eq 0 ]; then
	printf "### Log ended. Server stopped cleanly @ $(date +%Y-%m-%d\ %H:%M:%S)" | ts '[%Y-%m-%d %H:%M:%.S]' | tee -a ./logs/${SERVER_STARTED_AT}.log
else
	printf "### Log ended. Server crashed with exit code '$?' @ $(date +%Y-%m-%d_%H:%M:%S)" | ts '[%Y-%m-%d %H:%M:%.S]' | tee -a ./logs/${SERVER_STARTED_AT}.log
fi

cd /home/container
runtime=${FERRITE_RUNTIME:-linux-x64}
target="./bin/$runtime/RustDedicated"
printf 'Runtime: %s\nTarget: %s\n' "$runtime" "$target"
ls -ld ./bin "./bin/$runtime" "$target"
test -x "$target" && echo "Executable: yes" || echo "Executable: no"

rust_exit=${PIPESTATUS[0]}
printf 'RustDedicated exited with code %s\n' "$rust_exit" \
    | tee -a "./logs/${SERVER_STARTED_AT}.log"
exit "$rust_exit"
