#!/usr/bin/env bash
# ==============================================================================
# monitor.sh - B04-02 agent-leak-app 실시간 리소스 관제 스크립트 (PPID 자동 추적)
#
# 사용법:
#   ./monitor.sh                         # 기본: monitor.log, 2초 주기
#   ./monitor.sh oom_before_monitor.log 1 # 로그 파일명 및 관측 주기(초) 지정
#
# 특징:
#   - 부모 로더(Parent) 프로세스만 찍히는 문제를 해결하기 위해,
#     PPID(pgrep -P)를 따라 최하위 실제 워커(자식) 프로세스를 매 주기 자동 추적
#   - 100% 리눅스 표준 명령어만 사용 (pgrep, ps, df, ss, date, awk, tee)
# ==============================================================================
set -uo pipefail

LOG_FILE="${1:-monitor.log}"
INTERVAL="${2:-2}"
TARGET_PATTERN="${TARGET_PATTERN:-agent-app-leak|agent-leak-app}"
TARGET_PORT="${AGENT_PORT:-15034}"

# 종료 시그널 처리 (Ctrl+C 시 깔끔하게 종료)
trap 'echo ""; echo "[$(date "+%Y-%m-%d %H:%M:%S")] [INFO] 관제 종료 (로그 저장 위치: $LOG_FILE)"; exit 0' SIGINT SIGTERM

# 방화벽 상태 확인 함수
get_firewall_status() {
    if command -v ufw >/dev/null 2>&1; then
        local state
        state=$(ufw status 2>/dev/null | awk 'NR==1 {print $2}')
        if [[ -n "$state" ]]; then
            echo "$state"
            return
        fi
    fi
    if command -v systemctl >/dev/null 2>&1; then
        if systemctl is-active --quiet ufw 2>/dev/null || systemctl is-active --quiet firewalld 2>/dev/null; then
            echo "active"
            return
        fi
    fi
    echo "inactive"
}

# 대상 포트 리스닝 여부 확인 함수
get_port_status() {
    if command -v ss >/dev/null 2>&1; then
        if ss -tln 2>/dev/null | grep -q ":${TARGET_PORT}[[:space:]]"; then
            echo "LISTEN"
            return
        fi
    fi
    echo "CLOSED"
}

# PPID를 따라 실제 워커(자식) 프로세스 PID를 자동으로 찾는 함수
resolve_worker_pid() {
    local curr_pid="$1"
    local child_pid=""

    # 현재 PID를 PPID로 갖는 자식 프로세스가 있으면 계속 내려감
    while true; do
        child_pid="$(pgrep -P "$curr_pid" 2>/dev/null | tail -n 1 || true)"
        if [[ -z "$child_pid" ]]; then
            break
        fi
        curr_pid="$child_pid"
    done

    echo "$curr_pid"
}

echo "================================================================="
echo " [B04-02] 프로세스 관제 시작 (PPID 기반 워커 자동 추적)"
echo " - 감시 패턴 : $TARGET_PATTERN"
echo " - 관측 주기 : ${INTERVAL}s"
echo " - 로그 파일 : $LOG_FILE"
echo " - 종료 방법 : Ctrl + C"
echo "================================================================="

PREV_RUNNING=0

while true; do
    TS="$(date '+%Y-%m-%d %H:%M:%S')"
    DISK="$(df -h / | awk 'NR==2 {print $4}')"
    FIREWALL="$(get_firewall_status)"
    PORT_STATE="$(get_port_status)"

    # 1) 대상 패턴의 가장 먼저 뜬 부모(루트) PID 탐색 (자기 자신 제외)
    ROOT_PID="$(pgrep -f "$TARGET_PATTERN" 2>/dev/null | grep -v "^$$\$" | head -n 1 || true)"

    if [[ -z "$ROOT_PID" ]]; then
        if [[ "$PREV_RUNNING" -eq 1 ]]; then
            echo "[$TS] PROCESS:agent-leak-app STATUS:TERMINATED_OR_EXITED PORT${TARGET_PORT}:$PORT_STATE DISK:$DISK FIREWALL:$FIREWALL" | tee -a "$LOG_FILE"
            PREV_RUNNING=0
        else
            echo "[$TS] PROCESS:agent-leak-app STATUS:NOT_RUNNING PORT${TARGET_PORT}:$PORT_STATE DISK:$DISK FIREWALL:$FIREWALL" | tee -a "$LOG_FILE"
        fi
    else
        # 2) PPID를 따라 실제 워커(자식) PID 자동 추적
        WORKER_PID="$(resolve_worker_pid "$ROOT_PID")"

        # 3) 워커 프로세스 지표 수집 (조회 직전 종료 대비 안전 처리)
        STATS="$(ps -p "$WORKER_PID" -o ppid=,comm=,%cpu=,%mem=,rss=,stat= 2>/dev/null || true)"
        if [[ -n "$STATS" ]]; then
            PREV_RUNNING=1
            PPID_VAL="$(echo "$STATS" | awk '{print $1}')"
            PNAME="$(echo "$STATS" | awk '{print $2}')"
            CPU="$(echo "$STATS" | awk '{print $3}')"
            MEM="$(echo "$STATS" | awk '{print $4}')"
            RSS_MB="$(echo "$STATS" | awk '{printf "%.1f", $5/1024}')"
            STAT="$(echo "$STATS" | awk '{print $6}')"
            THREADS="$(ps -L -p "$WORKER_PID" --no-headers 2>/dev/null | wc -l | tr -d ' ')"

            echo "[$TS] PROCESS:$PNAME PPID:$PPID_VAL PID:$WORKER_PID CPU:${CPU}% MEM:${MEM}% RSS:${RSS_MB}MB THREADS:$THREADS STAT:$STAT PORT${TARGET_PORT}:$PORT_STATE DISK:$DISK FIREWALL:$FIREWALL" | tee -a "$LOG_FILE"
        fi
    fi

    sleep "$INTERVAL"
done
