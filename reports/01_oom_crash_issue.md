# [Bug] OOM Crash - 힙(Heap) 메모리 누수로 인한 MemoryGuard 임계치 초과 강제 종료

> **Template: 현상/증거/원인/조치** (`1. Description` → `2. Evidence & Logs` → `3. Root Cause Analysis` → `4. Workaround & Verification`)
>
> **B04-02 장애 분석 리포트 파일 목록 (총 3건)**
> 1. `reports/01_oom_crash_issue.md` — **OOM Crash** *(현재 문서)*
> 2. [`reports/02_cpu_spike_issue.md`](./02_cpu_spike_issue.md) — CPU Spike
> 3. [`reports/03_deadlock_issue.md`](./03_deadlock_issue.md) — Deadlock

## 1. Description (현상 설명)
- **발생 일시**: 2026-12-04 22:09:59 ~ 22:10:10 (Before 기준)
- **실행 환경**: OrbStack Ubuntu 24.04 (`x86_64`), 일반 사용자 계정(`ghwo61351`), 포트 `0.0.0.0:15034`
- **실행 조건**: `MEMORY_LIMIT=100MB`, `CPU_MAX_OCCUPY=100%`, `MULTI_THREAD_ENABLE=False`
- **관측 현상**: `agent-app-leak` 기동 직후 약 3초 주기로 힙(Heap) 사용량이 `+25MB`씩 선형 증가하다가, 실행 **약 11초** 만에 `[CRITICAL] [MemoryGuard] Memory limit exceeded` 및 `Self-terminating process 10524` 로그를 출력하며 비정상 강제 종료되고 서비스 포트(`15034`)가 닫힘(`CLOSED`).

---

## 2. Evidence & Logs (증거 자료)

### 0) Before 재현 절차 (환경 구성 → 관제 실행 → 앱 실행)
```bash
# 1) 최초 1회 환경 구성 (디렉터리, /var/log/agent-app-leak 권한, secret.key, 바이너리 복사)
bash setup.sh

# 2) [터미널 A - 관제] PPID 기반 워커 자동 추적 모니터 실행 (1초 주기)
./monitor.sh evidence/OOM/oom_before_monitor.log 1

# 3) [터미널 B - 앱 실행] 환경변수 로드 후 OOM Before 조건 설정 및 실행
source ./env.sh
export MEMORY_LIMIT=100
export CPU_MAX_OCCUPY=100
export MULTI_THREAD_ENABLE=false
PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak" 2>&1 | tee evidence/OOM/oom_before_app.log
```

### ① `monitor.sh` 관제 로그 발췌 (`evidence/OOM/oom_before_monitor.log`)
- 부모 로더(`PPID:10522`)의 자식 워커(`PID:10524`)를 추적한 결과, CPU 점유율은 `1.4% ~ 2.6%`로 안정적인 반면 **물리 메모리(`RSS`)만 매 3초마다 `+25MB`씩 선형 상승**한 뒤 `22:10:10`에 종료됨.

```text
[2026-12-04 22:10:00] PROCESS:agent-app-leak PPID:10522 PID:10524 CPU:5.6% MEM:0.1% RSS:18.1MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:396G FIREWALL:inactive
[2026-12-04 22:10:02] PROCESS:agent-app-leak PPID:10522 PID:10524 CPU:2.6% MEM:0.2% RSS:43.1MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:396G FIREWALL:inactive
[2026-12-04 22:10:05] PROCESS:agent-app-leak PPID:10522 PID:10524 CPU:1.9% MEM:0.4% RSS:68.2MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:396G FIREWALL:inactive
[2026-12-04 22:10:08] PROCESS:agent-app-leak PPID:10522 PID:10524 CPU:1.7% MEM:0.5% RSS:93.2MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:396G FIREWALL:inactive
[2026-12-04 22:10:09] PROCESS:agent-app-leak PPID:10522 PID:10524 CPU:1.5% MEM:0.5% RSS:93.2MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:396G FIREWALL:inactive
[2026-12-04 22:10:10] PROCESS:agent-leak-app STATUS:TERMINATED_OR_EXITED PORT15034:CLOSED DISK:396G FIREWALL:inactive
```

### ② 프로그램 실행 로그 발췌 (`evidence/OOM/oom_before_app.log`)
- 외부 관제(`RSS`) 상승 시점과 정확히 동기화되어 내부 `MemoryWorker`의 `Current Heap`이 `25MB → 100MB`까지 증가한 직후 `MemoryGuard`가 프로세스 `10524`를 강제 종료함.

```text
2026-12-04 22:09:59,519 [INFO] [SafetyGuard] Process priority lowered (nice=10).
2026-12-04 22:09:59,519 [INFO] Agent listening at port 15034
...
2026-12-04 22:10:01,567 [INFO] [MemoryWorker] Current Heap: 25MB
2026-12-04 22:10:04,620 [INFO] [MemoryWorker] Current Heap: 50MB
2026-12-04 22:10:07,673 [INFO] [MemoryWorker] Current Heap: 75MB
2026-12-04 22:10:10,725 [INFO] [MemoryWorker] Current Heap: 100MB
2026-12-04 22:10:10,725 [CRITICAL] [MemoryGuard] Memory limit exceeded (100MB >= 100MB) / (Recommend Over 256MB)
2026-12-04 22:10:10,725 [CRITICAL] [MemoryGuard] Self-terminating process 10524 to prevent system instability.
```

### ③ 시스템 도구(`htop` / `watch`) 시각 증거
![htop 초기 메모리 상태](../img_for_md/htop_2_memory_low.png)
![htop 메모리 상승 상태](../img_for_md/htop_3_memory_high.png)
![watch 메모리 상승 비교 (Low)](../img_for_md/watch_1_memory_low.png)
![watch 메모리 상승 비교 (High)](../img_for_md/watch_2_memory_high.png)

---

## 3. Root Cause Analysis (원인 분석)

1. **힙(Heap) 영역 메모리 누수(Memory Leak)**:
   - 프로세스의 가상 메모리 구조(Code, Data, Heap, Stack) 중 **Stack**은 함수 반환 시 자동 회수되며 크기 제한(기본 약 8MB)이 있는 반면, **Heap**은 실행 중 동적으로 할당한 객체·버퍼가 명시적으로 해제되거나 가비지 컬렉션(GC) 대상이 되지 않으면 계속 유지됩니다.
   - `MemoryWorker`가 기본 런타임 메모리(`RSS ~18.1MB`) 위에 약 3초마다 `+25MB`의 힙 메모리를 새로 할당한 뒤 해제하지 않고 누적시키는 메모리 누수 패턴을 보였습니다.
2. **물리 메모리(`RSS`) 및 프로세스 계층(`PPID` → 자식 워커) 검증**:
   - `monitor.sh`로 부모 로더(`PPID:10522`)의 실제 자식 워커(`PID:10524`)를 추적한 결과, 내부 `Current Heap` 증가분(`+25MB/3s`)이 OS `/proc` 기반 **실제 물리 메모리 점유량(`RSS`)** 증가(`18.1MB → 43.1MB → 68.2MB → 93.2MB`)와 1:1로 일치함을 확인했습니다.
   - `MEM%`가 `0.1% → 0.5%`로 작게 보인 이유는 VM 전체 RAM(약 16GB) 대비 비율이기 때문이며, 실제 한계 판단은 절대량(`RSS MB`) 기준으로 이루어집니다.
3. **보호 메커니즘(`MemoryGuard`)과 OS OOM Killer 동작 원리**:
   - 한 프로세스의 메모리 누수를 방치하면 시스템 전체의 가용 RAM이 고갈되고 **Swap 스래싱(Thrashing) 및 Major Page Fault 급증**으로 서버 전체가 마비됩니다.
   - 이를 막기 위해 리눅스 커널에서는 **OOM Killer**가 `SIGKILL(9)`로 프로세스를 즉시 강제 종료시키며, 본 애플리케이션에서는 내부 보호 정책인 **`MemoryGuard`**가 설정된 `MEMORY_LIMIT` 도달을 감지해 동일하게 자가 강제 종료(`Self-terminating process`)를 수행했습니다.

---

## 4. Workaround & Verification (조치 및 검증)

### ① 임시 조치 (Workaround) 및 After 재현 절차
- `MEMORY_LIMIT` 환경변수를 `100MB` → **`256MB`**로 상향 조정하여 가용 메모리 한도를 확보한 뒤 재실행(`PID 11369`, `PPID 11367`).
- *(참고: `evidence/CPU/cpu_after_app.log` 및 `cpu_after_monitor.log`의 `[Healthy System Monitoring]` 조건 `MEMORY_LIMIT=512MB`, `CPU_MAX_OCCUPY=40%`에서는 `525MB` 도달 시 `Memory Cache Flushed`로 캐시가 비워지며 `RSS 518.3MB → 18.2MB`로 자동 회복됨을 추가 확인)*

```bash
# 1) [터미널 A - 관제] 기존 모니터 중단(Ctrl+C) 후 After용 로그로 재시작
./monitor.sh evidence/OOM/oom_after_monitor.log 1

# 2) [터미널 B - 앱 실행] MEMORY_LIMIT만 256MB로 상향 후 재실행
export MEMORY_LIMIT=256
PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak" 2>&1 | tee evidence/OOM/oom_after_app.log
```

### ② Before & After 비교 결과 (`evidence/OOM/oom_after_app.log`, `oom_after_monitor.log`)

| 비교 항목 | Before (`MEMORY_LIMIT=100MB`) | After (`MEMORY_LIMIT=256MB`) |
| --- | --- | --- |
| **워커 PID / PPID** | `10524` / `10522` | `11369` / `11367` |
| **생존 시간** | **약 11초** (`22:09:59 ~ 22:10:10`) | **약 33초** (`22:12:17 ~ 22:12:50`, **3배 증가**) |
| **최대 관측 `RSS`** | `93.2MB` (`MEM: 0.5%`) | **`268.1MB`** (`MEM: 1.6%`) |
| **종료 시 `Current Heap`** | `100MB` (`100MB >= 100MB`) | **`275MB`** (`275MB >= 256MB`) |
| **종료 시각 / 포트 상태** | `22:10:10` / `PORT15034:CLOSED` | `22:12:50` / `PORT15034:CLOSED` |

```text
# After 실행 로그 발췌 (evidence/OOM/oom_after_app.log)
2026-12-04 22:12:47,356 [INFO] [MemoryWorker] Current Heap: 250MB
2026-12-04 22:12:50,409 [INFO] [MemoryWorker] Current Heap: 275MB
2026-12-04 22:12:50,410 [CRITICAL] [MemoryGuard] Memory limit exceeded (275MB >= 256MB) / (Recommend Over 256MB)
2026-12-04 22:12:50,410 [CRITICAL] [MemoryGuard] Self-terminating process 11369 to prevent system instability.

# After monitor.sh 발췌 (evidence/OOM/oom_after_monitor.log)
[2026-12-04 22:12:47] PROCESS:agent-app-leak PPID:11367 PID:11369 CPU:1.3% MEM:1.6% RSS:268.1MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:396G FIREWALL:inactive
[2026-12-04 22:12:50] PROCESS:agent-leak-app STATUS:TERMINATED_OR_EXITED PORT15034:CLOSED DISK:396G FIREWALL:inactive
```

### ③ 근본 해결을 위한 추가 제안 (Root Fix)
- `MEMORY_LIMIT` 상향은 장애 발생 시점을 늦춰주는 **임시 조치(Workaround)**일 뿐, 3초마다 `+25MB`씩 증가하는 누수 현상 자체는 동일하게 발생했습니다.
- 근본 해결을 위해서는 ① `tracemalloc` 등 메모리 프로파일링으로 누수 객체 특정, ② 불필요한 힙 데이터 명시적 해제(`del`/`pop`) 및 참조 제거, ③ 캐시 상한(LRU `maxsize`) 및 TTL 만료 정책 적용, ④ Docker `--memory`/K8s `limits.memory` 기반 자원 격리가 필요합니다.

---

## 참고 문서 (Related Study & Deep-Dive)
- [OOM 로그 비교 및 `PPID` 워커 추적 트러블슈팅](../AI_DOC/2026-12-04_2028_OOM_%EB%A1%9C%EA%B7%B8%EB%B9%84%EA%B5%90_%EB%B0%8F_PPID_%EC%9B%8C%EC%BB%A4%EC%B6%94%EC%A0%81_%ED%8A%B8%EB%9F%AC%EB%B8%94%EC%8A%88%ED%8C%85_%EC%A7%88%EB%AC%B8.md) — 부모 로더 vs 자식 워커 `PPID` 추적 트러블슈팅
- [프로세스 vs 스레드 `PID`별 `RSS` 메모리 추적 원리](../AI_DOC/2026-12-05_1508_%ED%94%84%EB%A1%9C%EC%84%B8%EC%8A%A4_vs_%EC%8A%A4%EB%A0%88%EB%93%9C_PID%EB%B3%84_RSS_%EB%A9%94%EB%AA%A8%EB%A6%AC%EC%B6%94%EC%A0%81_%EC%9B%90%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — PID별 물리 메모리(`RSS`) 추적 원리
- [Swap · 페이지 폴트 · OOM Killer 개념 정리](../AI_DOC/2026-12-07_2157_Swap_%ED%8E%98%EC%9D%B4%EC%A7%80%ED%8F%B4%ED%8A%B8_OOM_Killer_%EA%B0%9C%EB%85%90%EC%A0%95%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — Swap · Page Fault · 커널 OOM Killer 원리
- [OOM · CPU Spike · Deadlock 근본 해결 방법(Root Fix) 상세 설명](../AI_DOC/2026-12-07_2004_OOM_CPU_Deadlock_%EA%B7%BC%EB%B3%B8%ED%95%B4%EA%B2%B0%EB%B0%A9%EB%B2%95_%EC%83%81%EC%84%B8%EC%84%A4%EB%AA%85_%EC%A7%88%EB%AC%B8.md) — 메모리 누수 근본 해결(Root Fix) 가이드
