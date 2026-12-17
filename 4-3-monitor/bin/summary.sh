#!/bin/bash
set -eu -o pipefail
export LC_ALL=C
file=${1:-/var/log/agent-app/monitor.log}
[[ -r "$file" ]] || { echo "Cannot read $file" >&2; exit 1; }
awk '
$0 ~ /^\[[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\] PID:[0-9]+ CPU:[0-9]+(\.[0-9]+)?% MEM:[0-9]+(\.[0-9]+)?% DISK_USED:[0-9]+(\.[0-9]+)?%$/ {
    n++
    for(i=4;i<=6;i++) {
        v=$i; sub(/^[^:]+:/,"",v); sub(/%$/,"",v); v+=0
        sum[i]+=v
        if(n==1 || v<min[i]) min[i]=v
        if(n==1 || v>max[i]) max[i]=v
    }
}
END {
    if(!n) {print "No samples"; exit 0}
    split("CPU MEM DISK", labels)
    print "metric samples mean_pct max_pct min_pct"
    for(i=4;i<=6;i++) printf "%s %d %.2f %.1f %.1f\n",labels[i-3],n,sum[i]/n,max[i],min[i]
}' "$file"
