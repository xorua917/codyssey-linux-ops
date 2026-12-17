#!/bin/bash
# Uses the process/port/firewall/resource functions of the supplied monitor.sh.
set -eu -o pipefail
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 027
AGENT_HOME=/home/agent-admin/agent-app
LOG_DIR=/var/log/agent-app
LOG_FILE=$LOG_DIR/monitor.log
WARN_FILE=$LOG_DIR/monitor-warn.log
PORT=15034
CPU_LIMIT=20
MEM_LIMIT=10
DISK_LIMIT=80
MAX_BYTES=$((10 * 1024 * 1024))

case "$(uname -m)" in
    x86_64) target=agent-app-linux-x86 ;;
    aarch64) target=agent-app-linux-arm64 ;;
    *) printf 'Unsupported architecture\n' >&2; exit 2 ;;
esac
maintenance=false
case "$#:${1:-}:${2:-}" in
    0::) ;;
    1:--maintain:) maintenance=true ;;
    2:--process:agent-app-leak) target=agent-app-leak ;;
    *) echo 'Usage: monitor.sh [--maintain | --process agent-app-leak]' >&2; exit 2 ;;
esac

[[ -d "$LOG_DIR" && -w "$LOG_DIR" && -x "$LOG_DIR" ]] || { echo "Cannot write to $LOG_DIR" >&2; exit 1; }
exec 9>>"$LOG_DIR/.monitor.lock"
flock -x 9
shopt -s nullglob

# Closed files carry a sortable timestamp. Count both active-directory and archive copies.
prune() {
    local base=$1 path stamp i
    local -a files=() sorted=()
    for path in "$LOG_DIR/$base".[0-9]* "$LOG_DIR/archive/$base".[0-9]*.gz; do
        stamp=${path##*/}; stamp=${stamp#"$base".}; stamp=${stamp%.gz}
        [[ -f "$path" && "$stamp" =~ ^[0-9]{8}T[0-9]{15}$ ]] || continue
        files+=("$stamp $path")
    done
    if (( ${#files[@]} > 9 )); then
        mapfile -t sorted < <(printf '%s\n' "${files[@]}" | sort)
        for ((i=0; i<${#sorted[@]}-9; i++)); do rm -- "${sorted[i]#* }"; done
    fi
}

maintain() {
    local archive=$LOG_DIR/archive base path target_path stamp now age tmp
    mkdir -p -- "$archive"
    [[ -w "$archive" && -x "$archive" ]] || { echo "Cannot write to $archive" >&2; return 1; }
    now=$(date +%s)
    for base in monitor.log monitor-warn.log; do
        for path in "$archive/$base".[0-9]*.gz "$LOG_DIR/$base".[0-9]*; do
            stamp=${path##*/}; stamp=${stamp#"$base".}; stamp=${stamp%.gz}
            [[ -f "$path" && "$stamp" =~ ^[0-9]{8}T[0-9]{15}$ ]] || continue
            age=$((now - $(stat -c %Y -- "$path")))
            if [[ "$path" == "$archive/"* ]]; then
                if (( age >= 30 * 86400 )); then rm -- "$path"; fi
            elif (( age >= 7 * 86400 )); then
                target_path="$archive/${path##*/}.gz"
                tmp=$(mktemp "$archive/.pending.XXXXXXXX")
                if gzip -c -- "$path" >"$tmp" && mv -- "$tmp" "$target_path"; then
                    rm -- "$path"
                else
                    rm -f -- "$tmp"; return 1
                fi
            fi
        done
        prune "$base"
    done
}
if "$maintenance"; then maintain; echo "Retention completed"; exit 0; fi

append_line() {
    local file=$1 line=$2 size=0
    if [[ -f "$file" ]]; then size=$(stat -c %s -- "$file"); fi
    if (( size + ${#line} + 1 > MAX_BYTES )); then
        mv -- "$file" "$file.$(date -u +%Y%m%dT%H%M%S%N)"
        prune "${file##*/}"
    fi
    printf '%s\n' "$line" >>"$file"
}
warn() {
    printf '[WARNING] %s\n' "$1"
    append_line "$WARN_FILE" "[$(date '+%F %T')] [WARNING] $1"
}

check_process() {
    local ids
    ids=$(pgrep -u agent-admin -f -x "$AGENT_HOME/$target" | paste -sd, -) || return 1
    [[ -n "$ids" ]] || return 1
    # For a bundled executable the worker and launcher may have the same argv.
    PID=$(ps -p "$ids" -o pid=,rss=,stat= | awk '$3 !~ /^Z/ && (!pid || $2 > max) {pid=$1; max=$2} END{if (pid) print pid; else exit 1}')
}
check_port() {
    local sockets
    sockets=$(ss -H -lnt "sport = :$PORT") && [[ -n "$sockets" ]]
}
check_firewall() {
    local status
    status=$(sudo -n /usr/sbin/ufw status 2>/dev/null) || { warn "firewall status unavailable"; return; }
    if grep -qx 'Status: active' <<<"$status"; then
        echo 'firewall active'
    else
        warn 'firewall inactive'
    fi
}
cpu_ticks() {
    awk '/^cpu / {for (i=2;i<=9;i++) total+=$i; printf "%.0f %.0f\n",total,$5+$6; exit}' /proc/stat
}
collect_usage() {
    local total0 idle0 total1 idle1
    read -r total0 idle0 < <(cpu_ticks)
    sleep 1
    read -r total1 idle1 < <(cpu_ticks)
    CPU=$(awk -v t="$((total1-total0))" -v i="$((idle1-idle0))" 'BEGIN{if(t<=0)exit 1; printf "%.1f",100*(t-i)/t}') || return 1
    MEM=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2; found=1} END{if(!t || !found)exit 1; printf "%.1f",100*(t-a)/t}' /proc/meminfo) || return 1
    DISK=$(df -P / | awk 'NR==2 {sub(/%$/,"",$5); print $5}')
    [[ "$DISK" =~ ^[0-9]+$ ]]
}
threshold() {
    if awk -v value="$2" -v limit="$3" 'BEGIN{exit !(value>limit)}'; then
        warn "$1 threshold exceeded ($2% > $3%)"
    fi
}

printf '[HEALTH CHECK]\n'
healthy=true
if check_process; then printf 'process %s [OK] PID:%s\n' "$target" "$PID"
else warn "process $target absent"; healthy=false; fi
if check_port; then echo "tcp/$PORT LISTEN [OK]"
else warn "port $PORT is not listening"; healthy=false; fi
"$healthy" || exit 1

check_firewall
if ! collect_usage; then warn 'resource sample unavailable'; exit 1; fi
printf '[RESOURCE MONITORING] CPU:%s%% MEM:%s%% DISK_USED:%s%%\n' "$CPU" "$MEM" "$DISK"
if [[ "$target" == agent-app-leak ]]; then
    ps -p "$PID" -o pid=,rss=,pcpu=,stat= | awk '{printf "[PROCESS] PID:%s RSS_KiB:%s CPU_lifetime:%s%% STAT:%s\n",$1,$2,$3,$4}'
fi
threshold CPU "$CPU" "$CPU_LIMIT"
threshold MEM "$MEM" "$MEM_LIMIT"
threshold DISK "$DISK" "$DISK_LIMIT"
append_line "$LOG_FILE" "[$(date '+%F %T')] PID:$PID CPU:$CPU% MEM:$MEM% DISK_USED:$DISK%"
