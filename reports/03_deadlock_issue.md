# [Bug] Deadlock - 멀티스레드 공유 자원 역순 락 획득(순환 대기)으로 인한 프로세스 무응답(Hang)

> **Template: 현상/증거/원인/조치** (`1. Description` → `2. Evidence & Logs` → `3. Root Cause Analysis` → `4. Workaround & Verification`)
>
> **B04-02 장애 분석 리포트 파일 목록 (총 3건)**
> 1. [`reports/01_oom_crash_issue.md`](./01_oom_crash_issue.md) — OOM Crash
> 2. [`reports/02_cpu_spike_issue.md`](./02_cpu_spike_issue.md) — CPU Spike
> 3. `reports/03_deadlock_issue.md` — **Deadlock** *(현재 문서)*

## 1. Description (현상 설명)
- **발생 일시**: 2026-12-07 16:05 ~ 16:07 (Before 기준)
- **실행 환경**: OrbStack Ubuntu 24.04 (`x86_64`), 일반 사용자 계정(`ghwo61351`), 포트 `0.0.0.0:15034`
- **실행 조건**: `MEMORY_LIMIT=512MB`, `CPU_MAX_OCCUPY=40%`, `MULTI_THREAD_ENABLE=True`
- **관측 현상**: 메모리와 CPU 설정이 모두 `[ OK ]`인 상태에서 `MULTI_THREAD_ENABLE=True`로 기동하자 `[AgentWorker]`가 2개의 워커 스레드를 생성함. 이후 두 스레드가 서로 다른 공유 자원을 점유한 채 상대방의 자원을 요청하며 **`WAITING ... (Status: BLOCKED)`** 로그를 마지막으로 프로세스가 종료되지 않고 **PID가 살아있는 채 완전히 정지(Hang)**함.

---

## 2. Evidence & Logs (증거 자료)

### 0) Before 재현 절차 (환경 구성 → 관제 실행 → 앱 실행)
```bash
# 1) 최초 1회 환경 구성
bash setup.sh

# 2) [터미널 A - 관제] 실시간 모니터 실행 (2초 주기)
./monitor.sh evidence/DEADLOCK/deadlock_before_monitor.log 2

# 3) [터미널 B - 앱 실행] 환경변수 로드 후 Deadlock Before 조건 설정 및 실행
source ./env.sh
export MEMORY_LIMIT=512
export CPU_MAX_OCCUPY=40
export MULTI_THREAD_ENABLE=true
PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak" 2>&1 | tee evidence/DEADLOCK/deadlock_before_app.log

# 4) [터미널 C - 스레드 정체 확인] 로그 출력이 멈춘 뒤 htop(H: 스레드 표시, F4: 필터)으로 상태 확인
htop
```

### ① 프로그램 마지막 실행 로그 발췌 (`evidence/DEADLOCK/deadlock_before_app.log`)
- `16:07:01`에 두 스레드가 각각 서로 다른 락을 점유(`Holding...`)한 뒤, `16:07:03`에 상대방의 락을 요구하며 `BLOCKED` 상태에 빠진 이후 추가 로그가 영구 중단됨.

```text
[ THREAD ] Concurrency: True 		[ WARNING ]
>>> SYSTEM WARNING: POTENTIAL DEADLOCK IN CONCURRENT MODE.
...
2026-12-07 16:07:01,081 [INFO] [AgentWorker][Worker-Thread-1] LOCK ACQUIRED: [Shared_Memory_A]. (Holding...)
2026-12-07 16:07:01,082 [INFO] [AgentWorker] Waiting for worker threads to complete transactions...
2026-12-07 16:07:01,082 [INFO] [AgentWorker][Worker-Thread-2] LOCK ACQUIRED: [Socket_Pool_B]. (Holding...)
2026-12-07 16:07:03,093 [INFO] [AgentWorker][Worker-Thread-1] Need resource [Socket_Pool_B] to finish job.
2026-12-07 16:07:03,094 [INFO] [AgentWorker][Worker-Thread-2] Need resource [Shared_Memory_A] to write logs.
2026-12-07 16:07:03,094 [INFO] [AgentWorker][Worker-Thread-1] WAITING for [Socket_Pool_B]... (Status: BLOCKED)
2026-12-07 16:07:03,095 [INFO] [AgentWorker][Worker-Thread-2] WAITING for [Shared_Memory_A]... (Status: BLOCKED)
```

### ② `monitor.sh` 관제 로그 발췌 (`evidence/DEADLOCK/deadlock_before_monitor.log`)
- 워커 스레드 생성 직후 `THREADS: 1 → 3`, `STAT: SN+ → SNl+`(`l` = 멀티스레드)로 전환되나, 프로세스가 종료되지 않고 **`CPU: 0.0%` 및 `RSS: 18.4MB` (또는 `18.3MB`)로 완전히 고정**된 채 `PORT15034:LISTEN`만 유지됨.

```text
[2026-12-07 16:05:10] PROCESS:agent-app-leak PPID:4891 PID:4893 CPU:5.0% MEM:0.1% RSS:18.3MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:389G FIREWALL:inactive
[2026-12-07 16:05:16] PROCESS:agent-app-leak PPID:4891 PID:4893 CPU:0.7% MEM:0.1% RSS:18.4MB THREADS:3 STAT:SNl+ PORT15034:LISTEN DISK:389G FIREWALL:inactive
...
[2026-12-07 16:06:01] PROCESS:agent-app-leak PPID:4891 PID:4893 CPU:0.0% MEM:0.1% RSS:18.4MB THREADS:3 STAT:SNl+ PORT15034:LISTEN DISK:389G FIREWALL:inactive
[2026-12-07 16:06:17] PROCESS:agent-app-leak PPID:4891 PID:4893 CPU:0.0% MEM:0.1% RSS:18.4MB THREADS:3 STAT:SNl+ PORT15034:LISTEN DISK:389G FIREWALL:inactive
```

### ③ 시스템 도구(`htop`) 스레드·프로세스 구조 증거
- **`htop` (`img_for_md/deadlock_before.png`)**: 4개 항목이 모두 상태 **`S` (Sleep)**, **`CPU% 0.0`**, **`RES` 고정** 상태로 정지해 있음.
  - `4891` (`NI 0`, `RES 2408K`): 부모 로더 프로세스
  - `4893` (`NI 10`, `RES 18832K`): 자식 앱 프로세스(메인 스레드 — `Waiting for worker threads...`)
  - `5038`, `5039` (초록색 스레드 표시, 메인 스레드 `4893`과 동일한 `VIRT 172M`, `RES 18832K`, `SHR 10360K`, `TIME+ 0:00.00`): 같은 프로세스 메모리를 공유하며 교착 상태에 빠진 `Worker-Thread-1`, `Worker-Thread-2`

![Deadlock 발생 시 앱 로그, htop 스레드 정체, monitor.sh 동시 관측](../img_for_md/deadlock_before.png)

### ④ 스레드 콜스택 덤프 및 커널 대기 함수(`WCHAN`) 증거 (재현 검증 `PID 27802`)
- 동일 조건(`MULTI_THREAD_ENABLE=True`)으로 데드락을 추가 재현하여 리눅스 표준 도구(`pstree`, `ps -eLo`, `/proc/<PID>/task/<TID>/stack`)로 **스레드별 커널 콜스택과 대기 채널(`WCHAN`)**을 직접 수집했습니다.

1. **`ps -eLo` 스레드별 커널 대기 함수 (`evidence/DEADLOCK/deadlock_before_wchan.log`)**

```text
    PID     TID STAT WCHAN                            COMMAND
  27800   27800 S+   do_wait                          agent-app-leak
  27802   27802 SNl+ futex_wait                       agent-app-leak
  27802   27803 SNl+ futex_wait                       agent-app-leak
  27802   27804 SNl+ futex_wait                       agent-app-leak
```
   - 부모 로더(`PID 27800`)는 `do_wait`로 자식 종료를 기다리고 있으며, 자식 워커(`PID 27802`)의 메인 스레드(`27802`)와 워커 스레드 2개(`27803`, `27804`) **전원이 `futex_wait`(뮤텍스 락 대기)** 상태에서 정지해 있습니다.
- cf) ps -eLo중에 
   -e : 모든 프로세스조회
   -L : 프로세스 내부 개별스레드까지 펼쳐서 출력함
   -o : 출력할 형식 지정(output format)

2. **각 스레드 커널 콜스택 덤프 (`evidence/DEADLOCK/deadlock_tid_stack`)**
```text
=== TID: 27802 ===
[<0>] futex_wait+0x252/0x3b0
[<0>] do_futex+0xe7/0x140
[<0>] __se_sys_futex+0x108/0x1b0
[<0>] do_syscall_64+0xf0/0x380
[<0>] entry_SYSCALL_64_after_hwframe+0x71/0x79
=== TID: 27803 ===
[<0>] futex_wait+0x252/0x3b0
[<0>] do_futex+0xe7/0x140
[<0>] __se_sys_futex+0x108/0x1b0
[<0>] do_syscall_64+0xf0/0x380
[<0>] entry_SYSCALL_64_after_hwframe+0x71/0x79
=== TID: 27804 ===
[<0>] futex_wait+0x252/0x3b0
[<0>] do_futex+0xe7/0x140
[<0>] __se_sys_futex+0x108/0x1b0
[<0>] do_syscall_64+0xf0/0x380
[<0>] entry_SYSCALL_64_after_hwframe+0x71/0x79
```
   - 3개 스레드 모두 시스템 콜(`do_syscall_64` → `__se_sys_futex` → `do_futex`)을 거쳐 **`futex_wait`**에 머물러 있어, 락을 해제할 활성 스레드가 전무한 OS 커널 레벨의 영구 교착상태임을 입증합니다.

3. **`pstree` 프로세스·스레드 계층 대조 (`evidence/DEADLOCK/deadlock_pgrep_pstree.png`)**
   - `agent-app-leak(27800)` → `agent-app-leak(27802)` → `{agent-app-leak}(27803)`, `{agent-app-leak}(27804)` 구조가 위 `ps -eLo` 및 `/proc/27802/task/*/stack`의 `TID`와 1:1 일치합니다.

![Deadlock 발생 시 pstree 프로세스·스레드 계층 (PID 27800/27802, TID 27803/27804)](../evidence/DEADLOCK/deadlock_pgrep_pstree.png)

---

## 3. Root Cause Analysis (원인 분석)

### ① 스레드 간 순환 자원 대기(Circular Wait) 추론
```text
[Worker-Thread-1] ──(점유: Holding)──▶ [Shared_Memory_A]
        ▲                                      │
   (대기: BLOCKED)                        (대기: BLOCKED)
        │                                      ▼
[Socket_Pool_B]   ◀──(점유: Holding)── [Worker-Thread-2]
```

### ② 교착상태 4대 필요조건(Coffman Conditions) 충족 여부
1. **상호 배제 (Mutual Exclusion)**: `Strict resource locking` 정책에 의해 `[Shared_Memory_A]`와 `[Socket_Pool_B]`는 한 번에 하나의 스레드만 배타적으로 점유할 수 있음.
2. **점유 대기 (Hold and Wait)**: `Worker-Thread-1`은 `Shared_Memory_A`를 점유한 채 `Socket_Pool_B`를 기다리고, `Worker-Thread-2`는 `Socket_Pool_B`를 점유한 채 `Shared_Memory_A`를 기다림.
3. **비선점 (No Preemption)**: 다른 스레드가 보유 중인 락을 OS나 상대 스레드가 강제로 빼앗을 수 없고, 보유 스레드가 작업을 끝내고 반납해야만 풀림.
4. **순환 대기 (Circular Wait)**: `Thread-1 → Socket_Pool_B → Thread-2 → Shared_Memory_A → Thread-1`의 원형 대기 고리가 형성되어 양쪽 모두 영구 `BLOCKED` 상태에 빠짐.

### ③ 운영상 위험성
- OOM이나 Watchdog처럼 프로세스가 아예 종료되면 `PID` 소멸과 포트 닫힘으로 즉시 장애가 드러나지만, Deadlock은 **PID와 TCP `LISTEN` 소켓이 살아있는 채 무응답(Hang)**이므로 단순 포트 체크만으로는 장애를 탐지하기 어렵습니다.

---

## 4. Workaround & Verification (조치 및 검증)

### ① 임시 조치 (Workaround) 및 After 재현 절차
1. 무응답 상태에 빠진 워커·부모 프로세스를 `kill -9`로 정리한 뒤, `MULTI_THREAD_ENABLE` 환경변수를 `True` → **`False`**로 변경해 재실행(`2026-12-07 16:24:44`, `PPID:7737`, `PID:7739`).

```bash
# 1) 멈춘 워커 및 부모 프로세스 강제 종료 후 잔여 프로세스 확인
ROOT_PID="$(pgrep -f 'agent-app-leak' | head -n 1)"
WORKER_PID="$(pgrep -P "$ROOT_PID" | tail -n 1)"
kill -9 "$WORKER_PID" "$ROOT_PID" 2>/dev/null || true
ps -ef | grep -E "agent-app-leak|agent-leak-app" | grep -v grep

# 2) [터미널 A - 관제] 기존 모니터 중단(Ctrl+C) 후 After용 로그로 재시작
./monitor.sh evidence/DEADLOCK/deadlock_after_monitor.log 2

# 3) [터미널 B - 앱 실행] MULTI_THREAD_ENABLE=false 변경 후 재실행
export MULTI_THREAD_ENABLE=false
PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak" 2>&1 | tee evidence/DEADLOCK/deadlock_after_app.log
```

### ② Before & After 비교 결과 (`evidence/DEADLOCK/deadlock_after_app.log`, `deadlock_after_monitor.log`)

| 비교 항목 | Before (`MULTI_THREAD_ENABLE=True`) | After (`MULTI_THREAD_ENABLE=False`) |
| --- | --- | --- |
| **Resource Check (`[ THREAD ]`)** | `Concurrency: True [ WARNING ]` | **`Concurrency: False [ OK ]`** |
| **실행 결과 (`app.log`)** | `Worker-Thread-1/2` 상호 **`BLOCKED` 후 영구 멈춤** | **`[Healthy System Monitoring]` 진입, `Thread-A/B/C` 100% 완료** |
| **CPU / RSS 변화 (`monitor.log`)** | `CPU: 0.0%`, `RSS: 18.4MB` 완전 정체 | **`CPU: 1.8% ~ 3.3%`, `RSS: 43.6MB → 268.6MB` 정상 동작** |
| **데드락 발생 여부** | **Deadlock 발생 (Hang)** | **0건 (정상 동작)** |

```text
# After 실행 로그 발췌 (evidence/DEADLOCK/deadlock_after_app.log)
2026-12-07 16:24:46,314 [INFO] [Scheduler] Registered Tasks: ['Thread-A', 'Thread-B', 'Thread-C']
2026-12-07 16:24:46,522 [INFO] [Thread-A] Task Completed. (100%)
2026-12-07 16:24:46,780 [INFO] [Thread-B] Task Completed. (100%)
2026-12-07 16:24:47,037 [INFO] [Thread-C] Task Completed. (100%)
2026-12-07 16:24:47,088 [INFO] [Scheduler] All tasks completed.
2026-12-07 16:24:47,127 [INFO] [MemoryWorker] Current Heap: 25MB
2026-12-07 16:24:47,127 [INFO] [CpuWorker] Started. Maximum CPU Limit: 40%
```

### ③ 근본 해결을 위한 추가 제안 (Root Fix)
- `MULTI_THREAD_ENABLE=False`는 멀티스레드 동시성 이점을 포기하는 **임시 조치(Workaround)**입니다.
- 멀티스레드 환경에서도 Deadlock을 원천 차단하려면 ① 모든 스레드가 항상 같은 순서(`Shared_Memory_A` → `Socket_Pool_B`)로 락을 획득하는 **Lock Ordering(순환 대기 제거)**, ② `tryLock(timeout)`을 통한 타임아웃 후 보유 락 즉시 반납, ③ 로그 기록을 `Queue` 기반 비동기 워커로 분리해 임계 구역 중첩 제거, ④ 워커 Heartbeat 기반 Liveness Probe 도입이 필요합니다.

---

## 참고 문서 (Related Study & Deep-Dive)
- [평가 항목 #15 보완: 데드락 스레드 콜스택 추적 및 `futex_wait` 커널 분석](../AI_DOC/2026-12-11_2038_%ED%8F%89%EA%B0%8015%EB%B2%88_%EB%8D%B0%EB%93%9C%EB%9D%BD_%EC%8A%A4%EB%A0%88%EB%93%9C_%EC%BD%9C%EC%8A%A4%ED%83%9D_%EC%B6%94%EC%A0%81_%EB%B0%8F_futex_wait_%EB%B6%84%EC%84%9D_%EC%A7%88%EB%AC%B8.md) — `pstree` · `ps -eLo` · `/proc/<PID>/task/*/stack` 커널 콜스택 교차 검증
- [Deadlock `htop` · `pstree` 4개 항목(프로세스·스레드) 해석](../AI_DOC/2026-12-07_1622_Deadlock_htop_pstree_4%EA%B0%9C%ED%95%AD%EB%AA%A9_%ED%94%84%EB%A1%9C%EC%84%B8%EC%8A%A4_%EC%8A%A4%EB%A0%88%EB%93%9C_%ED%95%B4%EC%84%9D_%EC%A7%88%EB%AC%B8.md) — `htop`/`pstree` 4개 항목(부모·메인·워커 2스레드) 해석
- [Deadlock 로그 기반 심화 추론 3가지](../AI_DOC/2026-12-07_2154_Deadlock_%EB%A1%9C%EA%B7%B8%EA%B8%B0%EB%B0%98_%EC%8B%AC%ED%99%94%EC%B6%94%EB%A1%A0_3%EA%B0%80%EC%A7%80_%EC%A7%88%EB%AC%B8.md) — 데드락 로그 기반 심화 추론
- [OOM · CPU Spike · Deadlock 근본 해결 방법(Root Fix) 상세 설명](../AI_DOC/2026-12-07_2004_OOM_CPU_Deadlock_%EA%B7%BC%EB%B3%B8%ED%95%B4%EA%B2%B0%EB%B0%A9%EB%B2%95_%EC%83%81%EC%84%B8%EC%84%A4%EB%AA%85_%EC%A7%88%EB%AC%B8.md) — Lock Ordering · `tryLock` 등 근본 해결(Root Fix) 가이드
