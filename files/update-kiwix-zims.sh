#!/bin/bash
set -euo pipefail

ZIM_DIR="/var/lib/kiwix/zim"
SOURCES="/etc/kiwix-portal/zim-sources.txt"
MIRROR="https://download.kiwix.org/zim"

rebuild_library() {
    shopt -s nullglob
    local ZIMS=("$ZIM_DIR"/*.zim)
    shopt -u nullglob

    if [ ${#ZIMS[@]} -gt 0 ]; then
        echo "Rebuilding library.xml..."
        rm -f "$ZIM_DIR/library.new.xml"
        podman run --rm --user 0 --entrypoint /bin/sh \
            -v "$ZIM_DIR:/data:Z" \
            ghcr.io/kiwix/kiwix-serve:latest \
            -c "kiwix-manage /data/library.new.xml add /data/*.zim"
        # Overwrite in-place to preserve inode for --monitorLibrary, then restart as fallback
        cat "$ZIM_DIR/library.new.xml" > "$ZIM_DIR/library.xml"
        rm -f "$ZIM_DIR/library.new.xml"
    else
        printf '<library version="20110515"></library>\n' > "$ZIM_DIR/library.xml"
    fi

    restorecon -Rv "$ZIM_DIR"
    systemctl restart kiwix.service || true
}

if ! mountpoint -q "$ZIM_DIR"; then
    echo "External USB drive not mounted at $ZIM_DIR; skipping download."
    exit 0
fi

if ! ping -c 1 -W 3 download.kiwix.org >/dev/null 2>&1; then
    echo "Offline or mirror unreachable; skipping ZIM update."
    exit 0
fi

while IFS='|' read -r DIR PREFIX; do
    DIR=$(echo "$DIR" | xargs)
    PREFIX=$(echo "${PREFIX:-}" | xargs)
    [[ -z "$DIR" || "$DIR" =~ ^# || -z "$PREFIX" ]] && continue

    echo "Checking $DIR/$PREFIX..."
    LATEST=$(curl -fsSL "$MIRROR/$DIR/" \
        | grep -oE "${PREFIX}[0-9]{4}-[0-9]{2}\.zim" \
        | sort -V \
        | tail -n 1 || true)

    if [ -z "$LATEST" ]; then
        echo "No matching ZIM found for $PREFIX"
        continue
    fi

    if [ -f "$ZIM_DIR/$LATEST" ]; then
        echo "Already up to date: $LATEST"
        continue
    fi

    # Delete older version(s) first to free disk space, then refresh library.xml
    OLD_FILES=$(find "$ZIM_DIR" -maxdepth 1 -name "${PREFIX}*.zim" ! -name "$LATEST")
    if [ -n "$OLD_FILES" ]; then
        echo "Removing old ZIM(s) to free space: $OLD_FILES"
        find "$ZIM_DIR" -maxdepth 1 -name "${PREFIX}*.zim" ! -name "$LATEST" -delete
        rebuild_library
    fi

    echo "Downloading new ZIM: $LATEST"
    TMP_FILE="$ZIM_DIR/.${LATEST}.part"
    curl -fL --no-progress-meter --limit-rate 12M --retry 3 --continue-at - \
        "$MIRROR/$DIR/$LATEST" -o "$TMP_FILE"

    mv "$TMP_FILE" "$ZIM_DIR/$LATEST"
    rebuild_library
done < "$SOURCES"

if [ ! -f "$ZIM_DIR/library.xml" ]; then
    rebuild_library
fi
