#!/bin/sh
# Copyright (C) 2026 RouteKernel contributors
# SPDX-License-Identifier: GPL-3.0-or-later
# OpenWrt Mirror - package feed selector, compatible with BusyBox ash.

VERSION=1.0.3
OFFICIAL=https://downloads.openwrt.org
CDN=https://downloads.cdn.openwrt.org
INFRA=https://mirror-03.infra.openwrt.org
GERMANY=https://ftp.halifax.rwth-aachen.de/openwrt
FRANCE=https://openwrt.tetaneutral.net
ARCHIVE=https://archive.openwrt.org
ROOTS="$OFFICIAL $CDN $INFRA $GERMANY $FRANCE $ARCHIVE https://openwrt.tetaneutral.net/openwrt"

GREEN='\033[32m'
RED='\033[31m'
RESET='\033[0m'

fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || fail 'Run as root.'
[ -r /etc/openwrt_release ] || fail 'OpenWrt was not detected.'
. /etc/openwrt_release
[ "${DISTRIB_ID:-}" = OpenWrt ] || fail 'Only OpenWrt is supported.'

if command -v apk >/dev/null 2>&1 && [ -f /etc/apk/repositories.d/distfeeds.list ]; then
    PM=apk
    FEED=/etc/apk/repositories.d/distfeeds.list
elif command -v opkg >/dev/null 2>&1 && [ -f /etc/opkg/distfeeds.conf ]; then
    PM=opkg
    FEED=/etc/opkg/distfeeds.conf
else
    fail 'No supported default package feed file found.'
fi
[ ! -L "$FEED" ] || fail 'Feed file is a symbolic link; refusing to replace it.'

if [ "${1:-}" = --install ]; then
    tmp=$(mktemp /usr/bin/.openwrt-mirror.XXXXXX) || fail 'Cannot create installation file.'
    if ! cp "$0" "$tmp" || ! chmod 755 "$tmp" || ! mv -f "$tmp" /usr/bin/openwrt-mirror; then
        rm -f "$tmp"
        fail 'Installation failed.'
    fi
    printf 'Installed: openwrt-mirror\n'
    exit 0
fi
[ "$#" -eq 0 ] || fail 'Usage: openwrt-mirror [--install]'

# Only known OpenWrt URL prefixes in active distribution feeds are changed.
# Keep release, architecture, target, kernel ABI and every suffix unchanged.
feeds() {
    awk -v pm="$PM" -v roots="$ROOTS" -v mode="$1" -v dest="${2:-}" '
    BEGIN { n = split(roots, r, " ") }
    {
        url = ""; found = ""; suffix = ""
        if (pm == "opkg" && ($1 == "src/gz" || $1 == "src")) url = $3
        if (pm == "apk") {
            if ($1 ~ /^https?:\/\//) url = $1
            else if ($1 ~ /^@/ && $2 ~ /^https?:\/\//) url = $2
        }
        for (i=1; i<=n && url != ""; i++) {
            base = r[i]; host = substr(base, 9)
            for (j=1; j<=2; j++) {
                prefix = (j == 1 ? "https://" : "http://") host
                if (index(url, prefix "/") == 1) {
                    tail = substr(url, length(prefix)+1)
                    if (tail ~ /^\/(releases|snapshots)\//) {
                        found = base; suffix = tail; break
                    }
                }
            }
            if (found != "") break
        }
        if (mode == "show") {
            if (found != "") print found
        } else if (mode == "snapshot") {
            if (found != "" && (suffix ~ /^\/snapshots\// || suffix ~ /^\/releases\/[^\/]*-SNAPSHOT\//)) print suffix
        } else {
            if (found != "") {
                pos = index($0, url)
                $0 = substr($0, 1, pos-1) dest suffix substr($0, pos+length(url))
            }
            print
        }
    }' "$FEED"
}

lan_ip() {
    addr=''
    if command -v ubus >/dev/null 2>&1 && command -v jsonfilter >/dev/null 2>&1; then
        addr=$(ubus call network.interface.lan status 2>/dev/null | jsonfilter -e '@["ipv4-address"][0].address' 2>/dev/null)
    fi
    if [ -z "$addr" ]; then
        addr=$(ip -4 addr show br-lan 2>/dev/null | awk '$1 == "inet" { sub(/\/.*/, "", $2); print $2; exit }')
    fi
    if [ -z "$addr" ]; then
        addr=$(uci -q get network.lan.ipaddr 2>/dev/null)
    fi
    printf '%s' "${addr:-Unknown}"
}

internet_status() {
    # HTTPS probes are more useful for package downloads than ping alone.
    for url in 'https://www.cloudflare.com/cdn-cgi/trace' "$OFFICIAL/" "$GERMANY/"; do
        if command -v timeout >/dev/null 2>&1; then
            timeout 5 wget -q -T 4 -O /dev/null "$url" 2>/dev/null && return 0
        else
            wget -q -T 4 -O /dev/null "$url" 2>/dev/null && return 0
        fi
    done
    return 1
}

switch_feed() {
    target=$1
    if [ -z "$(feeds show)" ]; then
        printf 'No recognized OpenWrt feeds found. Nothing changed.\n'
        return 1
    fi
    if [ "$target" = "$ARCHIVE" ] && { [ -n "$(feeds snapshot)" ] || case "${DISTRIB_RELEASE:-}" in *SNAPSHOT*) true;; *) false;; esac; }; then
        printf 'The archive is not suitable for snapshots. Nothing changed.\n'
        return 1
    fi
    candidate=$(mktemp "$FEED.mirror.XXXXXX") || return 1
    if ! cp -p "$FEED" "$candidate" || ! feeds change "$target" > "$candidate" || [ ! -s "$candidate" ]; then
        rm -f "$candidate"
        printf 'Could not prepare feeds. Nothing changed.\n'
        return 1
    fi
    if cmp -s "$FEED" "$candidate"; then
        rm -f "$candidate"
        printf 'This source is already selected.\n'
        return 0
    fi
    backup=$(mktemp "$FEED.backup.XXXXXX") || { rm -f "$candidate"; return 1; }
    if ! cp -p "$FEED" "$backup" || ! mv -f "$backup" "$FEED.openwrt-mirror.bak"; then
        rm -f "$candidate" "$backup"
        printf 'Backup failed. Nothing changed.\n'
        return 1
    fi
    if ! mv -f "$candidate" "$FEED"; then
        rm -f "$candidate"
        printf 'Could not replace feed file.\n'
        return 1
    fi
    printf '%bSource changed successfully.%b\n' "$GREEN" "$RESET"
    printf 'Source: %s\nBackup: %s\n' "$target" "$FEED.openwrt-mirror.bak"
    printf 'Select 7 to refresh package lists and check availability.\n'
}

# Keep the selected row separate from the currently configured source.
HIGHLIGHT='\033[7m'
selected=1
interactive=0
# Test the shell's built-in single-character input without touching the tty.
# OpenWrt may omit stty; ash can handle terminal input itself.
if [ -t 0 ] && [ -t 1 ] &&
    (printf x | (IFS= read -r -s -n 1 -t 1 probe && [ "$probe" = x ])) 2>/dev/null; then
    interactive=1
fi

# Fixed screen rows: redraw only the old and new selection.
# Use ASCII menu text so character counts match terminal columns.
menu_cols=80
menu_rows=24
if [ "$interactive" = 1 ] && command -v stty >/dev/null 2>&1; then
    size=$(stty size 2>/dev/null) || size=''
    case "$size" in
        *' '*)
            h=${size%% *}; w=${size#* }
            case "$h:$w" in *[!0-9:]*|:*|*:) ;; *)
                if [ "$h" -gt 0 ] && [ "$w" -gt 0 ]; then
                    menu_rows=$h; menu_cols=$w
                fi;;
            esac;;
    esac
fi
# A short terminal cannot contain the fixed screen; keep numeric input usable.
if [ "$menu_rows" -lt 23 ] || [ "$menu_cols" -lt 40 ]; then interactive=0; fi

option_row() {
    case "$1" in
        [1-6]) printf '%s' "$((9 + $1))";;
        7) printf 17;;
        8) printf 18;;
        0) printf 19;;
    esac
}

option_text() {
    case "$1" in
        1) label='Official (default)'; url=$OFFICIAL;;
        2) label='Official CDN'; url=$CDN;;
        3) label='OpenWrt infrastructure'; url=$INFRA;;
        4) label='RWTH Aachen - Germany'; url=$GERMANY;;
        5) label='Tetaneutral - France'; url=$FRANCE;;
        6) label='Official archive'; url=$ARCHIVE;;
        7) printf '  7) Update package lists (%s update)' "$PM"; return;;
        8) printf '  8) Refresh status'; return;;
        0) printf '  0) Exit'; return;;
    esac
    marker=' '
    if printf '%s\n' "$current" | grep -Fxq "$url"; then marker='*'; fi
    printf '%s %s) %-23s %s' "$marker" "$1" "$label" "$url"
}

paint_line() {
    printf '\033[%s;1H\033[2K%.*s' "$1" "$menu_cols" "$2"
}

paint_option() {
    line=$(option_row "$1")
    text=$(option_text "$1")
    printf '\033[%s;1H\033[2K' "$line"
    if [ "$selected" = "$1" ]; then
        printf '%b%.*s%b' "$HIGHLIGHT" "$menu_cols" "> $text" "$RESET"
    else
        printf '%.*s' "$menu_cols" "  $text"
    fi
}

park_cursor() {
    printf '\033[23;1H'
}

refresh_status() {
    router_ip=$(lan_ip)
    if internet_status; then
        internet='CONNECTED'
        internet_color=$GREEN
    else
        internet='DISCONNECTED / NOT VERIFIED'
        internet_color=$RED
    fi
    current=$(feeds show | sort -u)
}

draw_menu() {
    if [ -z "$current" ]; then
        source_text='Unknown / custom'
    else
        case "$current" in
            *'
'*) source_text='Multiple sources (see *)';;
            *) source_text=$current;;
        esac
    fi
    if [ "$interactive" = 1 ]; then
        printf '\033[2J\033[H'
        paint_line 1 " OpenWrt Mirror v$VERSION | RouteKernel"
        paint_line 2 '------------------------------------------------------'
        paint_line 3 " Router IP (LAN)  : $router_ip"
        paint_line 4 " OpenWrt version  : ${DISTRIB_RELEASE:-Unknown}"
        paint_line 5 " Architecture     : ${DISTRIB_ARCH:-Unknown}"
        paint_line 6 " Package manager  : $PM"
        printf '\033[7;1H Internet         : %b%s%b' "$internet_color" "$internet" "$RESET"
        paint_line 8 " Current source   : $source_text"
        paint_line 9 '------------------------------------------------------'
        for item in 1 2 3 4 5 6 7 8 0; do paint_option "$item"; done
        paint_line 20 ' * = active source | Copyright (C) 2026 RouteKernel contributors'
        paint_line 21 ' License: GPL-3.0-or-later | Telegram: https://t.me/routekernel1'
        paint_line 22 ' YouTube: https://youtube.com/@routekernel'
        paint_line 23 ' Up/Down or 0-8: select | Enter: confirm | q: exit'
        park_cursor
    else
        printf '\nOpenWrt Mirror v%s | RouteKernel\n' "$VERSION"
        printf ' Router IP (LAN)  : %s\n' "$router_ip"
        printf ' OpenWrt version  : %s\n' "${DISTRIB_RELEASE:-Unknown}"
        printf ' Architecture     : %s\n' "${DISTRIB_ARCH:-Unknown}"
        printf ' Package manager  : %s\n' "$PM"
        printf ' Internet         : %b%s%b\n' "$internet_color" "$internet" "$RESET"
        printf ' Current source   : %s\n' "$source_text"
        for item in 1 2 3 4 5 6 7 8 0; do printf '  %s\n' "$(option_text "$item")"; done
        printf ' * = active source | Copyright (C) 2026 RouteKernel contributors\n'
        printf ' License: GPL-3.0-or-later\n Telegram: https://t.me/routekernel1\n YouTube: https://youtube.com/@routekernel\n'
        printf ' Select an option: '
    fi
}

# ash read -n/-s handles noncanonical input and restores terminal settings.
# Accept both normal CSI and application-cursor SS3 escape sequences.
select_menu() {
    draw_menu
    if [ "$interactive" = 0 ]; then
        IFS= read -r choice || exit 0
        case "$choice" in q|Q) choice=0;; esac
        return
    fi
    esc=$(printf '\033')
    while :; do
        previous=$selected
        key=''
        IFS= read -r -s -n 1 key || exit 0
        case "$key" in
            '') choice=$selected; break;;
            [0-8]) selected=$key;;
            q|Q) choice=0; break;;
            "$esc")
                prefix=''
                IFS= read -r -s -n 1 -t 1 prefix || continue
                case "$prefix" in
                    '['|'O')
                        direction=''
                        IFS= read -r -s -n 1 -t 1 direction || continue
                        case "$direction" in
                            A) case "$selected" in 1) selected=0;; 0) selected=8;; *) selected=$((selected - 1));; esac;;
                            B) case "$selected" in 8) selected=0;; 0) selected=1;; *) selected=$((selected + 1));; esac;;
                            [0-9]|';'|'?'|'>'|'<'|'=')
                                # Discard extended escape sequences, including their final byte.
                                remaining=16
                                while [ "$remaining" -gt 0 ]; do
                                    remaining=$((remaining - 1))
                                    extra=''
                                    IFS= read -r -s -n 1 -t 1 extra || break
                                    case "$extra" in ''|[A-Za-z~]) break;; esac
                                done;;
                        esac;;
                esac;;
            *) continue;;
        esac
        if [ "$previous" != "$selected" ]; then
            paint_option "$previous"
            paint_option "$selected"
            park_cursor
        fi
    done
    printf '\033[23;1H\033[2K\n'
}

while :; do
    refresh_status
    select_menu
    case "$choice" in
        1) switch_feed "$OFFICIAL";;
        2) switch_feed "$CDN";;
        3) switch_feed "$INFRA";;
        4) switch_feed "$GERMANY";;
        5) switch_feed "$FRANCE";;
        6) switch_feed "$ARCHIVE";;
        7) if "$PM" update; then
               printf '%bPackage update command succeeded.%b\n' "$GREEN" "$RESET"
           else
               printf '%bPackage update failed. Try another source.%b\n' "$RED" "$RESET"
           fi;;
        8) continue;;
        0) exit 0;;
        *) printf 'Invalid option.\n';;
    esac
    printf '\nPress Enter to return to the menu...'
    IFS= read -r unused || exit 0
done
