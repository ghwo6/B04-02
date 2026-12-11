# [Runbook] 동시·복합 장애(OOM / CPU Spike / Deadlock) 우선순위 결정 기준 및 대응 절차

> **Template: 현상/증거/원인/조치** (`1. Description` → `2. Evidence & Detection Metrics` → `3. Priority Criteria & Root Rationale` → `4. Triage Procedure & Verification`)
>
> **B04-02 리포트 전체 목록**
> 1. [`reports/01_oom_crash_issue.md`](./01_oom_crash_issue.md) — OOM Crash
> 2. [`reports/02_cpu_spike_issue.md`](./02_cpu_spike_issue.md) — CPU Spike
> 3. [`reports/03_deadlock_issue.md`](./03_deadlock_issue.md) — Deadlock
> 4. [`reports/04_bonus_scheduling_analysis.md`](./04_bonus_scheduling_analysis.md) — [보너스] 스케줄링 알고리즘 추론
> 5. `reports/05_concurrent_incident_triage.md` — **동시 장애 우선순위 결정 기준 및 대응 절차 (Triage & Runbook)** *(현재 문서)*

---

## 1. Description (동시·복합 장애 상황 정의 및 핵심 원칙)

### ① 핵심 원칙: 우선순위의 정답은 프로그램과 운영 환경에 따라 달라진다
OOM Crash, CPU Spike, Deadlock 징후가 동시에 발생했을 때, **모든 시스템에 무조건 동일하게 적용되는 단 하나의 고정 우선순위는 존재하지 않습니다.**  
서비스의 특성(실시간 API vs 배치), 인프라 격리 수준(컨테이너/VM 격리 vs 공용 물리 서버), 다중화 구성 여부에 따라 **피해 전파 범위(Blast Radius), 서비스 가용성 영향, 복구 소요 시간(MTTR)**이 달라지므로 **운영 환경에 맞춰 대응 순서를 달리 결정**해야 합니다.

### ② 본 미션(`agent-app-leak`)에서 관측된 3대 장애 특성 비교
| 장애 유형 | 실제 관측 증상 | 프로세스·포트 생존 여부 | 외부 자동 탐지 난이도 |
| :--- | :--- | :---: | :---: |
| **OOM Crash** | 힙 `+25MB/3s` 선형 누수 → 약 11초 만에 `MemoryGuard` 강제 종료 | 종료됨 (`PORT15034:CLOSED`) | 쉬움 (PID 소멸·포트 닫힘 즉시 노출) |
| **CPU Spike** | `CpuWorker` 부하 상승 → 약 34초 만에 `Watchdog (SIGTERM)` 종료 | 종료됨 (`PORT15034:CLOSED`) | 보통 (`CPU%` 상승 후 종료 노출) |
| **Deadlock** | 두 워커 스레드 역순 락 대기로 영구 멈춤 (`futex_wait`) | **생존 (`PORT15034:LISTEN` 유지)** | **어려움 (Silent Failure — 정상인 척 무응답)** |

---

## 2. Evidence & Detection Metrics (동시 장애 교차 식별 지표)

`app.log`만 확인하면 **커널 OOM Killer(`SIGKILL`) 즉사 시 앱이 로그를 못 남기거나**, **Deadlock 시 로그 출력 자체가 멈추는 사각지대**가 발생합니다. 따라서 앱 로그와 외부 관제 도구(`monitor.sh`, `ps -eLo`, `dmesg`)를 반드시 교차 대조해 현재 활성 장애를 분리 식별합니다.

| 식별 대상 | `app.log` 핵심 신호 | `monitor.sh` / OS 외부 관제 신호 | 커널/스택 확정 증거 |
| :--- | :--- | :--- | :--- |
| **OOM Crash** | `[MemoryWorker] Current Heap` 급증, `[MemoryGuard] Memory limit exceeded` | `RSS(MB)` 선형 급증 후 `STATUS:TERMINATED_OR_EXITED`, `PORT15034:CLOSED` | `dmesg -T \| grep -i -E "oom\|killed"` (커널 OOM Killer 기록) |
| **CPU Spike** | `[CpuWorker] Current Load` 상승, `CPU Threshold Violated!` | 단독 `PID` `CPU%` 급상승(`htop`/`top` `R` 상태), `RSS` 변동 없음 | Watchdog `SIGTERM(15)` 종료 시점 동기화 |
| **Deadlock** | `WAITING for [...] (Status: BLOCKED)` 이후 로그 영구 정지 | `PID` 생존 + `PORT15034:LISTEN` 유지 + `THREADS:3` + `CPU:0.0%` + `RSS` 고정 | `ps -eLo` `WCHAN: futex_wait` 및 `/proc/<PID>/task/*/stack` 전원 `futex_wait` |

---

## 3. Priority Criteria & Root Rationale (우선순위 결정 기준 및 환경별 Triage 매트릭스)

### ① 4대 우선순위 결정 기준 (Triage Criteria)
1. **서비스 가용성 및 탐지 사각지대 (Availability & Silent Failure)**: 요청 처리가 완전히 막혔는지, 특히 `PID`와 포트가 살아있어 헬스체크가 놓치는 숨은 무응답(Silent Hang)인지 여부
2. **영향 범위 (Blast Radius)**: 단일 프로세스 장애로 끝나는지, 아니면 호스트 전체 RAM 고갈 → **Swap 스래싱(Thrashing)** → 커널 OOM Killer 발동으로 **같은 서버의 다른 정상 서비스까지 연쇄 종료**시키는지 여부
3. **예상 복구 시간 (MTTR, Mean Time To Recovery)**: 격리·설정 복구·재기동으로 서비스를 정상화하는 데 걸리는 시간
4. **데이터 및 원인 증거 유실 위험**: 강제 종료 시 처리 중 메모리 작업이 유실되는지, 반대로 `kill` 전에 휘발성 증거(스택·로그)를 먼저 보존해야 하는지 여부

### ② 운영 환경·프로그램별 우선순위 비교 (환경에 따라 달라지는 Triage 결과)

> **실제 업계 장애 사례 & 인터뷰 아티클**: 아래 3가지 환경별 우선순위가 실제 사건(NASA 패스파인더, Meta `oomd`, Cloudflare 글로벌 장애)에서 어떻게 나타났는지는 [정답 없는 장애의 밤: 동시 장애 우선순위 3대 실제 사례 인터뷰](../AI_DOC/2026-12-11_2138_%EB%8F%99%EC%8B%9C%EC%9E%A5%EC%95%A0_%EC%9A%B0%EC%84%A0%EC%88%9C%EC%9C%84_3%EB%8C%80%EC%8B%A4%EC%A0%9C%EC%82%AC%EB%A1%80_%EC%9D%B8%ED%84%B0%EB%B7%B0%EA%B8%B0%EC%82%AC_%EC%A7%88%EB%AC%B8.md)에서 자세히 읽을 수 있습니다.

| 운영 환경 / 프로그램 예시 | 결정 우선순위 | 순서를 이렇게 달리하는 기술적 근거 | 관련 실제 사례 |
| :--- | :--- | :--- | :--- |
| **예시 1. 자원 격리된 단일 실시간 앱** *(본 미션 `agent-app-leak` / Docker·VM 격리 환경 — 기본 적용안)* | **1. Deadlock**<br>**2. OOM Crash**<br>**3. CPU Spike** | 메모리 한도(`MEMORY_LIMIT`/cgroup)가 격리되어 호스트 전체 전파는 차단됨. 반면 **Deadlock은 `PID`와 `PORT15034:LISTEN`이 살아있어 자동 재시작도 안 되고 100% 무응답**이므로 최우선 격리 필요. 다음으로 즉시 종료되는 OOM, `nice=10`·Watchdog 완충이 있는 CPU Spike 순 | [사례 1: NASA 패스파인더 & 컨테이너 Silent Hang](../AI_DOC/2026-12-11_2138_%EB%8F%99%EC%8B%9C%EC%9E%A5%EC%95%A0_%EC%9A%B0%EC%84%A0%EC%88%9C%EC%9C%84_3%EB%8C%80%EC%8B%A4%EC%A0%9C%EC%82%AC%EB%A1%80_%EC%9D%B8%ED%84%B0%EB%B7%B0%EA%B8%B0%EC%82%AC_%EC%A7%88%EB%AC%B8.md#%EC%82%AC%EB%A1%80-1-deadlock-1%EC%88%9C%EC%9C%84-%EC%B4%88%EB%A1%9D%EB%B6%88%EC%9D%98-%EB%B0%B0%EC%8B%A0--nasa-%ED%99%94%EC%84%B1-%ED%83%90%EC%82%AC%EC%84%A0-%ED%8C%A8%EC%8A%A4%ED%8C%8C%EC%9D%B8%EB%8D%941997%EC%99%80-%EC%BB%A8%ED%85%8C%EC%9D%B4%EB%84%88-silent-hang) |
| **예시 2. 여러 서비스가 공존하는 공용 물리 서버** *(DB·웹·배치 혼재, 메모리 격리 미흡)* | **1. OOM Crash**<br>**2. Deadlock**<br>**3. CPU Spike** | 한 프로세스의 메모리 누수를 방치하면 호스트 전체 RAM 고갈 → **Swap 스래싱** → 커널 OOM Killer가 **같은 서버의 정상 DB·핵심 서비스까지 연쇄 사살(Blast Radius 최대)**할 수 있으므로 OOM 차단이 최우선 | [사례 2: Meta 30분 Swap 스래싱 & `oomd`](../AI_DOC/2026-12-11_2138_%EB%8F%99%EC%8B%9C%EC%9E%A5%EC%95%A0_%EC%9A%B0%EC%84%A0%EC%88%9C%EC%9C%84_3%EB%8C%80%EC%8B%A4%EC%A0%9C%EC%82%AC%EB%A1%80_%EC%9D%B8%ED%84%B0%EB%B7%B0%EA%B8%B0%EC%82%AC_%EC%A7%88%EB%AC%B8.md#%EC%82%AC%EB%A1%80-2-oom-1%EC%88%9C%EC%9C%84-30%EB%B6%84%EA%B0%84%EC%9D%98-%EC%8A%A4%EB%9E%98%EC%8B%B1-%EC%83%9D%EC%A7%80%EC%98%A5--metafacebook%EA%B0%80-%EC%BB%A4%EB%84%90%EC%9D%84-%EA%B8%B0%EB%8B%A4%EB%A6%AC%EC%A7%80-%EC%95%8A%EA%B3%A0-oomd%EB%A5%BC-%EB%A7%8C%EB%93%A0-%EC%9D%B4%EC%9C%A02018) |
| **예시 3. 다중화된 초저지연(Real-Time) 결제·트레이딩 서버** *(응답 SLA 최우선)* | **1. Deadlock**<br>**2. CPU Spike**<br>**3. OOM Crash** | 로드밸런서+다중화 환경에서는 OOM으로 1대가 죽으면 즉시 다른 정상 서버로 트래픽이 우회됨. 반면 Deadlock이나 CPU Spike로 응답 지연(P99 Latency)이 치솟으면 전체 결제 타임아웃 및 연쇄 장애로 직결됨 | [사례 3: Cloudflare 정규표현식 CPU 100% 27분 장애](../AI_DOC/2026-12-11_2138_%EB%8F%99%EC%8B%9C%EC%9E%A5%EC%95%A0_%EC%9A%B0%EC%84%A0%EC%88%9C%EC%9C%84_3%EB%8C%80%EC%8B%A4%EC%A0%9C%EC%82%AC%EB%A1%80_%EC%9D%B8%ED%84%B0%EB%B7%B0%EA%B8%B0%EC%82%AC_%EC%A7%88%EB%AC%B8.md#%EC%82%AC%EB%A1%80-3-cpu-spike--%EC%A6%89%EC%8B%9C-%EB%A1%A4%EB%B0%B1-1%EC%88%9C%EC%9C%84-%EC%A0%95%EA%B7%9C%ED%91%9C%ED%98%84%EC%8B%9D-%ED%95%9C-%EC%A4%84%EC%9D%B4-%EB%A9%88%EC%B6%98-%EC%9D%B8%ED%84%B0%EB%84%B7%EC%9D%98-%EC%8B%AC%EC%9E%A5--cloudflare-%EA%B8%80%EB%A1%9C%EB%B2%8C-27%EB%B6%84-%EC%9E%A5%EC%95%A02019) |

---

## 4. Triage Procedure & Verification (단계별 대응 Runbook 및 정상화 검증)

> **현업 장애 대응 제1원칙 — 복구 우선, 원인 분석은 사후 (`Mitigate First, Root Cause Later`)**  
> 운영 중인 서비스에서 환경변수를 하나씩 바꾸며 실험하는 대신, **① 휘발성 증거를 먼저 확보한 뒤 → ② 검증된 안전 설정으로 서비스부터 즉시 복구하고 → ③ 사후 분석(Postmortem) 환경에서 개별 원인을 분리 검증**합니다.

### Step 1. 초동 증거 4종 선확보 (성급한 `kill` · 재부팅 금지)
프로세스를 종료하면 메모리·스레드·커널 스택 정보가 즉시 소멸하므로, `kill -9` 실행 직전 30초 안에 아래 4종 증거를 먼저 저장합니다.

```bash
# 1) 스레드별 상태 및 커널 대기 함수(WCHAN) 저장
ps -eLo pid,tid,stat,wchan:32,comm | grep -E "PID|agent-app-leak" | grep -v grep > /tmp/triage_wchan.log

# 2) 워커 프로세스 각 스레드(TID)의 커널 콜스택 덤프 저장
WORKER_PID="$(ps -eLo pid,tid,stat,comm | awk '$4=="agent-app-leak" && $3 ~ /l/ {print $1; exit}')"
for tid in /proc/"$WORKER_PID"/task/*; do
  echo "=== TID: $(basename "$tid") ==="
  sudo cat "$tid/stack"
done > /tmp/triage_stack.log

# 3) 메모리·Swap·포트 상태 스냅샷 저장
free -h > /tmp/triage_mem_port.log
ss -tln >> /tmp/triage_mem_port.log

# 4) 커널 OOM Killer 기록 확인 (앱 로그 미기록 사각지대 대비)
dmesg -T | grep -i -E "oom|killed" > /tmp/triage_dmesg.log
```

### Step 2. Triage 판정 및 잔여 프로세스 격리·정리
- Step 1 증거와 `monitor.log`, `app.log`를 대조해 현재 환경(예시 1~3)에 해당하는 우선순위를 판정합니다.
- 무응답(`Deadlock`)으로 남아 있는 워커·부모 프로세스가 있으면 `kill -9`로 정리하고 `ps -ef | grep agent-app-leak`으로 잔여 프로세스가 없음을 확인합니다.

### Step 3. 안전 설정 일괄 복구 및 재기동 (Mitigate First)
- 본 미션의 검증된 정상 조합(`MEMORY_LIMIT=512`, `CPU_MAX_OCCUPY=40`, `MULTI_THREAD_ENABLE=false`)으로 일괄 복구하여 서비스 가용성부터 즉시 회복합니다.

```bash
source ./env.sh
export MEMORY_LIMIT=512
export CPU_MAX_OCCUPY=40
export MULTI_THREAD_ENABLE=false
PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak" 2>&1 | tee evidence/recovery_app.log
```
*(실무 다중화 환경에서는 로드밸런서에서 장애 노드 1대만 Drain 격리한 뒤 롤백 또는 Feature Flag 비활성화로 무중단 복구를 수행합니다.)*

### Step 4. 3대 정상화(All Clear) 검증 및 사후 분석(Postmortem)
아래 **3가지 조건을 모두 만족**할 때 장애 종료(Resolved)를 선언합니다.

1. **에러·경고 0건**: `[CRITICAL]`, `BLOCKED`, `TERMINATED_OR_EXITED` 재발 없이 `[Healthy System Monitoring]` 모드 진입
2. **생존 시간 검증 (Soak Time)**: 기존 장애 발생 주기(OOM 11초, CPU 34초)의 **3~5배 이상(최소 3분 이상)** 무중단 생존 및 `PORT15034:LISTEN` 유지
3. **리소스 정상 순환 확인**: `RSS`가 상한 내에서 안정·회수(`Memory Cache Flushed`)되고 `CPU`가 `40%` 도달 후 정상 쿨다운 반복
4. **사후 분석 (Root Cause Later)**: 서비스 정상화 이후, 스테이징/격리 환경에서 Step 1에 확보한 증거와 개별 환경변수 변인 통제 실험을 통해 근본 원인(Root Fix: 메모리 프로파일링, Lock Ordering, 비동기 워커 분리 등)을 코드 레벨에서 수정합니다.

---

## 참고 문서 (Related Study & Deep-Dive)
- [[Special Interview] 정답 없는 장애의 밤: 동시 장애 우선순위 3대 실제 사례 인터뷰](../AI_DOC/2026-12-11_2138_%EB%8F%99%EC%8B%9C%EC%9E%A5%EC%95%A0_%EC%9A%B0%EC%84%A0%EC%88%9C%EC%9C%84_3%EB%8C%80%EC%8B%A4%EC%A0%9C%EC%82%AC%EB%A1%80_%EC%9D%B8%ED%84%B0%EB%B7%B0%EA%B8%B0%EC%82%AC_%EC%A7%88%EB%AC%B8.md) — NASA 패스파인더, Meta `oomd`, Cloudflare 27분 장애 인터뷰 아티클
- [평가 항목 #18(동시 장애 우선순위) 설계 방향, 미션 템플릿 대조 및 질문 리스트](../AI_DOC/2026-12-11_1947_%ED%8F%89%EA%B0%8018%EB%B2%88_%EB%8F%99%EC%8B%9C%EC%9E%A5%EC%95%A0_%EC%9A%B0%EC%84%A0%EC%88%9C%EC%9C%84_%EC%84%A4%EA%B3%84%EB%B0%A9%ED%96%A5_%EB%B0%8F_%ED%85%9C%ED%94%8C%EB%A6%BF_%EC%A7%88%EB%AC%B8%EB%A6%AC%EC%8A%A4%ED%8A%B8_%EC%A7%88%EB%AC%B8.md)
- [`Triage` & `Runbook` 개념 및 현업 동시 장애 대응 원리 보충 학습](../AI_DOC/2026-12-11_2117_Triage_Runbook_%EA%B0%9C%EB%85%90_%EB%B0%8F_%ED%98%84%EC%97%85_%EC%9E%A5%EC%95%A0%EB%8C%80%EC%9D%91_%EC%9B%90%EB%A6%AC_%EB%B3%B4%EC%B6%A9%ED%95%99%EC%8A%B5_%EC%A7%88%EB%AC%B8.md)
- [OOM · CPU Spike · Deadlock 근본 해결 방법(Root Fix) 상세 설명](../AI_DOC/2026-12-07_2004_OOM_CPU_Deadlock_%EA%B7%BC%EB%B3%B8%ED%95%B4%EA%B2%B0%EB%B0%A9%EB%B2%95_%EC%83%81%EC%84%B8%EC%84%A4%EB%AA%85_%EC%A7%88%EB%AC%B8.md)
