#!/bin/bash
set -e

# Values come from .env via docker-compose.yaml
: "${MYSQL_HOST:?MYSQL_HOST is not set}"
: "${MYSQL_USER:?MYSQL_USER is not set}"
: "${MYSQL_PASSWORD:?MYSQL_PASSWORD is not set}"
: "${MYSQL_DATABASE:?MYSQL_DATABASE is not set}"
: "${MUD_PORT:?MUD_PORT is not set}"

# Generate config files if missing (src/ is volume-mounted from host)
if [ ! -f src/mysql_config.cpp ]; then
    echo "Generating src/mysql_config.cpp for Docker..."
    cat > src/mysql_config.cpp <<CPP
const char *mysql_host =     "${MYSQL_HOST}";
const char *mysql_password = "${MYSQL_PASSWORD}";
const char *mysql_user =     "${MYSQL_USER}";
const char *mysql_db =       "${MYSQL_DATABASE}";
CPP
fi

if [ ! -f src/github_config.cpp ]; then
    echo "Generating src/github_config.cpp..."
    cat > src/github_config.cpp <<'CPP'
const char *github_issues_url = "";
const char *github_authentication = "";
CPP
fi

mkdir -p bin

# Clean stale .d dependency files — container and host generate these with different
# absolute paths, and the shared volume mount means they cross-contaminate.
rm -f src/*.d

# DIES_IRAE is a compile-time switch, so changing it requires rebuilding every object.
# Record the value used for the last build and clear the objects if it changed.
DIES_IRAE="${DIES_IRAE:-0}"
EXTRA_CPPFLAGS=""
if [ "$DIES_IRAE" = "1" ]; then
    EXTRA_CPPFLAGS="-DDIES_IRAE"
fi
PREV_DIES_IRAE=$(cat src/.dies_irae_state 2>/dev/null || echo "0")
if [ "$PREV_DIES_IRAE" != "$DIES_IRAE" ]; then
    echo "=== DIES_IRAE changed ($PREV_DIES_IRAE -> $DIES_IRAE), cleaning old objects ==="
    make -C src clean
fi

# Build with Linux flags (overrides host Makefile settings without modifying the file)
echo "=== Building AwakeMUD (DIES_IRAE=$DIES_IRAE)... ==="
BUILD_START=$(date +%s)
make -C src -j"$(nproc)" \
    CXX="ccache clang++" \
    OS_CPPFLAGS="-Dlinux -DDEBUG_CRYPTO -DNO_CLS -DUSE_MYSQL_8 $EXTRA_CPPFLAGS"
echo "$DIES_IRAE" > src/.dies_irae_state
echo "=== Build succeeded in $(($(date +%s) - BUILD_START))s ==="

if [ "${DEBUGGER:-0}" = "1" ]; then
    echo "=== lldb-server listening on :2345 — connect with: lldb -o 'gdb-remote host:2345' ==="
    exec lldb-server gdbserver "*:2345" -- bin/awake "$MUD_PORT"
else
    exec bin/awake "$MUD_PORT"
fi
