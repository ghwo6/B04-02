# [Bug] CPU Spike - CpuWorker 과점유 임계치 초과에 따른 Watchdog 보호 종료 (SIGTERM)

> **Template: 현상/증거/원인/조치** (`1. Description` → `2. Evidence & Logs` → `3. Root Cause Analysis` → `4. Workaround & Verification`)
>
> **B04-02 장애 분석 리포트 파일 목록 (총 3건)**
> 1. [`reports/01_oom_crash_issue.md`](./01_oom_crash_issue.md) — OOM Crash
> 2. `reports/02_cpu_spike_issue.md` — **CPU Spike** *(현재 문서)*
> 3. [`reports/03_deadlock_issue.md`](./03_deadlock_issue.md) — Deadlock

## 1. Description (현상 설명)
- **발생 일시**: 2026-12-05 20:21:50 ~ 20:22:24 (Before 기준)
- **실행 환경**: OrbStack Ubuntu 24.04 (`x86_64`), 일반 사용자 계정(`ghwo61351`), 포트 `0.0.0.0:15034`
- **실행 조건**: `MEMORY_LIMIT=512MB`, `CPU_MAX_OCCUPY=100%`, `MULTI_THREAD_ENABLE=False`
- **관측 현상**: 메모리는 `[ OK ]` 상태이나 `CPU Limit: 100% [ WARNING: Recommend Under 50% ]` 조건에서 `CpuWorker`가 동작하며 약 3초 주기로 CPU 부하가 급상승함. 실행 **약 33~34초** 만에 `[CRITICAL] [CpuWorker] CPU Threshold Violated! (51.87%)` 로그 직후 프로세스(`PID 1910`)가 보호 종료(`TERMINATED_OR_EXITED`)되고 포트 `15034`가 닫힘(`CLOSED`).

---

## 2. Evidence & Logs (증거 자료)

### 0) Before 재현 절차 (환경 구성 → 관제 실행 → 앱 실행)
```bash
# 1) 최초 1회 환경 구성
bash setup.sh

# 2) [터미널 A - 관제] 실시간 모니터 실행 (1초 주기)
./monitor.sh evidence/CPU/cpu_before_monitor.log 1

# 3) [터미널 B - 앱 실행] 환경변수 로드 후 CPU Spike Before 조건 설정 및 실행
source ./env.sh
export MEMORY_LIMIT=512
export CPU_MAX_OCCUPY=100
export MULTI_THREAD_ENABLE=false
PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak" 2>&1 | tee evidence/CPU/cpu_before_app.log

# 4) [터미널 C - 보조 관제] 대화형 도구로 단독 프로세스 CPU 상승 확인
htop   # F4 필터(agent-app-leak) 적용 후 상승 구간 캡처
top    # 전체 프로세스 중 CPU 점유율 순위 확인
```

### ① 프로그램 실행 로그 발췌 (`evidence/CPU/cpu_before_app.log`)
- `Current Load`가 `5.00%`에서 시작해 약 3.1초 간격으로 가파르게 상승하다 `51.87%`에 도달하자 임계치 위반(`[CRITICAL]`) 직후 프로세스가 종료됨.

```text
2026-12-05 20:21:52,443 [INFO] [CpuWorker] Started. Maximum CPU Limit: 100%
2026-12-05 20:21:52,443 [INFO] [CpuWorker] Current Load: 5.00%
2026-12-05 20:21:58,685 [INFO] [CpuWorker] Current Load: 8.88%
2026-12-05 20:22:01,806 [INFO] [CpuWorker] Current Load: 17.20%
2026-12-05 20:22:04,926 [INFO] [CpuWorker] Current Load: 26.82%
2026-12-05 20:22:08,046 [INFO] [CpuWorker] Current Load: 33.41%
2026-12-05 20:22:14,286 [INFO] [CpuWorker] Current Load: 40.29%
2026-12-05 20:22:20,528 [INFO] [CpuWorker] Current Load: 47.96%
2026-12-05 20:22:23,649 [INFO] [CpuWorker] Current Load: 51.87%
2026-12-05 20:22:23,751 [CRITICAL] [CpuWorker] CPU Threshold Violated! (51.86999999999999%).
```

### ② `monitor.sh` 관제 로그 발췌 (`evidence/CPU/cpu_before_monitor.log`)
- 메모리(`RSS`)는 **`18.0MB`**로 전혀 증가하지 않았으며, `DISK:388G` 등 시스템 자원도 정상인 상태에서 단독 프로세스(`PID 1910`)의 CPU 부하 상승 후 `20:22:24`에 종료됨.

```text
[2026-12-05 20:21:50] PROCESS:agent-app-leak PPID:1908 PID:1910 CPU:9.3% MEM:0.1% RSS:18.0MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:388G FIREWALL:inactive
...
[2026-12-05 20:22:05] PROCESS:agent-app-leak PPID:1908 PID:1910 CPU:0.7% MEM:0.1% RSS:18.0MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:388G FIREWALL:inactive
[2026-12-05 20:22:14] PROCESS:agent-app-leak PPID:1908 PID:1910 CPU:0.9% MEM:0.1% RSS:18.0MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:388G FIREWALL:inactive
[2026-12-05 20:22:23] PROCESS:agent-app-leak PPID:1908 PID:1910 CPU:1.0% MEM:0.1% RSS:18.0MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:388G FIREWALL:inactive
[2026-12-05 20:22:24] PROCESS:agent-leak-app STATUS:TERMINATED_OR_EXITED PORT15034:CLOSED DISK:388G FIREWALL:inactive
```

### ③ 시스템 도구(`htop`, `top`, `top -b`) 교차 증거
- **`top -b` 배치 모드 시도 (x — 좋은 방법은 아니었음)**:
  ```bash
  ROOT_PID="$(pgrep -f 'agent-app-leak' | head -n 1)"
  WORKER_PID="$(pgrep -P "$ROOT_PID" | tail -n 1)"
  top -b -d 2 -p "${WORKER_PID:-$ROOT_PID}" | tee evidence/CPU/cpu_before_top.log
  ```
  - `evidence/CPU/cpu_before_top.log` (`PID 1910`, `NI 10`)에서 `%CPU 0.0% → 2.5%`, `TIME+ 0:00.04 → 0:00.33`, `R` 상태(`20:22:17`) 및 `Tasks: 0 total`(`20:22:25`)을 기록했으나, **매 주기마다 상단 헤더가 반복 출력되어 로그가 길어지고 가독성이 떨어져 CPU 급상승을 직관적으로 검증하기에는 좋은 방법이 아니었음.** 대신 대화형 `htop` / `top` 캡처와 `monitor.sh` 조합이 훨씬 명확했음.

![htop CPU 상승 전](../evidence/CPU/cpu_1_htop_low.png)
![htop CPU 상승 후](../evidence/CPU/cpu_2_htop_high.png)
![top CPU 상승 전](../evidence/CPU/cpu_3_top_cpu_low.png)
![top CPU 상승 후](../evidence/CPU/cpu_4_top_high.png)

---

## 3. Root Cause Analysis (원인 분석)

1. **단독 프로세스의 CPU 연산 증가 및 지연 유발 원리**:
   - `cpu_before_top.log`에서 `PID 1910`의 `%CPU`가 `0.0% → 2.5%`(`TIME+ 0:00.04 → 0:00.33`, `R` 상태 포착)로 상승하고, `htop`(`1.3% (R) → 3.3%`)과 `top`(`0.3% → 1.7%`, 전체 프로세스 중 **CPU 점유율 1위**)에서도 동일하게 단독 프로세스의 CPU 점유율 상승이 관측되었습니다. 반면 `RSS`는 `18.0MB`, `DISK`는 `388G`로 변동이 없어 메모리/디스크 병목이 아닌 CPU 부하 증가가 직접적인 원인임을 확인했습니다.
   - `top`/`htop` 절대 수치가 앱 내부 `Current Load(51.87%)`보다 작게 관측된 이유는 ① 멀티코어 가상머신 환경, ② 약 3초 주기로 연산 버스트 후 대기하는 동작, ③ `[SafetyGuard] nice=10` 우선순위 하향(`%Cpu(s)`의 `ni` 항목 상승 확인), ④ `ps %cpu`의 누적 평균 특성 때문입니다.
   - OS 스케줄링 관점에서 특정 프로세스가 CPU 코어를 과점유하면 다른 프로세스들이 **Run Queue(실행 대기 큐)**에서 대기하며 컨텍스트 스위칭 비용과 시스템 전체 **응답 지연(Latency)**이 커집니다.
2. **오류 크래시가 아닌 Watchdog 보호 조치(`SIGTERM`)**:
   - 이번 종료는 미처리 예외 크래시가 아니라, 시스템 전체 응답 불능을 막기 위해 내부 감시 루틴(**Watchdog**)이 CPU 임계치 초과를 감지하고 **`SIGTERM(15)`** 시그널을 보내 프로세스를 안전하게 내린 보호 조치입니다.
   - OOM(`SIGKILL(9)`)은 프로세스가 가로챌 수 없는 즉시 강제 종료인 반면, Watchdog의 `SIGTERM(15)`은 정상 정리(Graceful Shutdown) 경로를 통해 종료를 유도합니다.

---

## 4. Workaround & Verification (조치 및 검증)

### ① 임시 조치 (Workaround) 및 After 재현 절차
- `CPU_MAX_OCCUPY` 환경변수를 `100` → **`40`** (`Recommend Under 50%` 충족)으로 조정하여 재실행(`PID 3706`, `PPID 3704`).

```bash
# 1) [터미널 A - 관제] 기존 모니터 중단(Ctrl+C) 후 After용 로그로 재시작
./monitor.sh evidence/CPU/cpu_after_monitor.log 1

# 2) [터미널 B - 앱 실행] CPU_MAX_OCCUPY만 40%로 하향 조정 후 재실행
export CPU_MAX_OCCUPY=40
PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak" 2>&1 | tee evidence/CPU/cpu_after_app.log
```

### ② Before & After 비교 결과 (`evidence/CPU/cpu_after_app.log`, `cpu_after_monitor.log`)

| 비교 항목 | Before (`CPU_MAX_OCCUPY=100%`) | After (`CPU_MAX_OCCUPY=40%`) |
| --- | --- | --- |
| **Resource Check (`[ CPU ]`)** | `100% [ WARNING: Recommend Under 50% ]` | **`40% [ OK ]`** (전 항목 `[ OK ]`) |
| **실행 모드** | `CpuWorker` 단독 임계치 돌파 | **`[Healthy System Monitoring]`** |
| **부하 상한 및 쿨다운** | `5.00% → 51.87%` 폭주 후 `[CRITICAL]` | **`40.00%` 도달 시 자동 쿨다운(`5.00%`) 4회 반복** |
| **생존 시간 및 종료 여부** | **약 34초** 만에 `Watchdog (SIGTERM)` 종료 | **약 3분(`20:45:07 ~ 20:47:55`)간 무중단 생존** (`[CRITICAL]` 0건) |
| **포트 / 스레드 상태** | 종료 후 `PORT15034:CLOSED` | 전 구간 **`PORT15034:LISTEN`** 유지 (`THREADS:3`, `STAT:SNl+`) |

```text
# After 실행 로그 발췌 (evidence/CPU/cpu_after_app.log)
2026-12-05 20:45:46,553 [INFO] [CpuWorker] Peak reached (40.00%). Starting cooldown...
2026-12-05 20:46:02,167 [INFO] [CpuWorker] Cooldown complete (5.00%). Resuming load increase...
2026-12-05 20:46:24,013 [INFO] [CpuWorker] Peak reached (40.00%). Starting cooldown...
2026-12-05 20:46:42,793 [INFO] [CpuWorker] Cooldown complete (5.00%). Resuming load increase...
2026-12-05 20:47:01,514 [INFO] [CpuWorker] Peak reached (40.00%). Starting cooldown...
2026-12-05 20:47:29,597 [INFO] [CpuWorker] Cooldown complete (5.00%). Resuming load increase...
2026-12-05 20:47:51,438 [INFO] [CpuWorker] Peak reached (40.00%). Starting cooldown...

# After monitor.sh 발췌 (evidence/CPU/cpu_after_monitor.log)
[2026-12-05 20:45:07] PROCESS:agent-app-leak PPID:3704 PID:3706 CPU:15.3% MEM:0.1% RSS:18.0MB THREADS:1 STAT:SN+ PORT15034:LISTEN DISK:388G FIREWALL:inactive
[2026-12-05 20:47:55] PROCESS:agent-app-leak PPID:3704 PID:3706 CPU:1.8% MEM:1.8% RSS:292.9MB THREADS:3 STAT:SNl+ PORT15034:LISTEN DISK:388G FIREWALL:inactive
```

### ③ 근본 해결을 위한 추가 제안 (Root Fix)
- `CPU_MAX_OCCUPY=40` 설정으로 쿨다운 기반 안정 동작을 확보했으나, 근본 해결을 위해서는 ① `py-spy`/`perf` Flame Graph 프로파일링으로 핫스팟 함수 특정, ② 연산 알고리즘 시간복잡도 개선 및 Busy-Loop 제거(비동기 I/O 전환), ③ 고부하 작업의 메시지 큐(SQS/Kafka) 비동기 워커 분리 및 Auto Scaling(HPA/ASG) 구성이 필요합니다.

---

## 참고 문서 (Related Study & Deep-Dive)
- [`top` 전체 CPU 수치가 낮은 이유 및 CPU 부하 판별 지표](../AI_DOC/2026-12-05_2030_top_%EC%A0%84%EC%B2%B4CPU%EC%88%98%EC%B9%98_%EB%82%AE%EC%9D%80%EC%9D%B4%EC%9C%A0_%EB%B0%8F_CPU%EB%B6%80%ED%95%98_%ED%8C%90%EB%B3%84%EC%A7%80%ED%91%9C_%EC%A7%88%EB%AC%B8.md) — 멀티코어·`nice=10` 환경에서 `top` CPU 수치 해석
- [`top` 전체 항목 해석 및 프로세스 상태 구분](../AI_DOC/2026-12-05_2038_top_%EC%A0%84%EC%B2%B4%ED%95%AD%EB%AA%A9%ED%95%B4%EC%84%9D_%ED%94%84%EB%A1%9C%EC%84%B8%EC%8A%A4%EC%83%81%ED%83%9C%EA%B5%AC%EB%B6%84_%EC%A4%91%EA%B0%840%ED%8D%BC%EC%84%BC%ED%8A%B8%EC%9B%90%EC%9D%B8_%EC%A7%88%EB%AC%B8.md) — `top` 항목(`ni`, `R`/`S` 상태) 상세 해석
- [CPU After 로그 2종 변화 분석 및 Before 대비 검증](../AI_DOC/2026-12-05_2048_cpu_after_%EB%A1%9C%EA%B7%B82%EC%A2%85_%EB%B3%80%ED%99%94%EB%B6%84%EC%84%9D_%EB%B0%8F_Before%EB%8C%80%EB%B9%84_%EA%B2%80%EC%A6%9D_%EC%A7%88%EB%AC%B8.md) — Before/After 변화 교차 검증
- [실시간 CPU 사용량을 정확히 측정하는 리눅스 툴](../AI_DOC/2026-12-07_1516_%EC%8B%A4%EC%8B%9C%EA%B0%84_CPU_%EC%82%AC%EC%9A%A9%EB%9F%89_%EC%A0%95%ED%99%95%ED%9E%88_%EC%B8%A1%EC%A0%95%ED%95%98%EB%8A%94_%EB%A6%AC%EB%88%85%EC%8A%A4_%ED%88%B4_%EC%A7%88%EB%AC%B8.md) — 실시간 CPU 측정 도구 비교
- [OOM · CPU Spike · Deadlock 근본 해결 방법(Root Fix) 상세 설명](../AI_DOC/2026-12-07_2004_OOM_CPU_Deadlock_%EA%B7%BC%EB%B3%B8%ED%95%B4%EA%B2%B0%EB%B0%A9%EB%B2%95_%EC%83%81%EC%84%B8%EC%84%A4%EB%AA%85_%EC%A7%88%EB%AC%B8.md) — CPU 과점유 근본 해결(Root Fix) 가이드
