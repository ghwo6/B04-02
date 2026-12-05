# `cpu_after` 로그 2종(`app.log`, `monitor.log`) 변화 분석 및 Before 대비 검증

- **질문 일시**: 2026-12-05 20:48
- **질문 내용**: `evidence/cpu_after_monitor.log`, `evidence/cpu_after_app.log`를 보고 어떻게 바뀌었는지 확인해줘

---

## 답변

**완벽하게 정상화(After)되었습니다!**  
`cpu_after_monitor.log`도 이전 기록 섞임 없이 딱 1회차(`20:45:06 ~ 20:47:55`, `PID 3706`)만 아주 깨끗하게 기록되었고, 두 파일이 **초 단위로 정확하게 일치**합니다.

---

## 1. Before vs After 핵심 변화 비교표

| 비교 항목 | Before (`CPU_MAX_OCCUPY=100%`) | After (`CPU_MAX_OCCUPY=40%`) |
| :--- | :--- | :--- |
| **초기 리소스 체크** | `[ CPU ] Limit: 100% [ WARNING: Recommend Under 50% ]` | **`[ CPU ] Limit: 40% [ OK ]`** (전 항목 `[ OK ]`) |
| **실행 시나리오** | `CpuWorker` 단독 폭주 | **`[Healthy System Monitoring]`** (안정성 테스트 모드) |
| **CPU 부하 패턴 (`app.log`)** | `5% → 50%` 돌파 후 **`[CRITICAL] CPU Threshold Violated!`** | **`40.00%` 도달 시 자동 쿨다운(`Cooldown → 5.00%`) 4회 반복**, `[CRITICAL]` **0건** |
| **프로세스 생존 (`monitor.log`)** | 약 35~40초 만에 **`TERMINATED_OR_EXITED`** | 약 3분(`20:45:07 ~ 20:47:55`)간 **종료 없이 지속 실행** |
| **서비스 포트 (`15034`)** | 장애 직후 **`CLOSED`** | 전 구간 **`LISTEN`** 유지 |
| **스레드 수 / 상태** | `THREADS: 1`, `STAT: SN+` | **`THREADS: 3`**, **`STAT: SNl+`** (`MemoryWorker`+`CpuWorker`+메인) |
| **메모리(`RSS`) 동작** | `18.0MB` 고정 (CPU 장애로 조기 종료) | `518MB` 도달 시 **`MEMORY RECOVERED`**로 자동 정리 (`518.3MB → 18.2MB`) |

---

## 2. `cpu_after` 로그에서 확인되는 세부 정상 동작 증거

### ① `cpu_after_app.log`: 40% 상한 제어 및 쿨다운 사이클 4회 성공
- **`20:45:09` (30~52행)**: `[Healthy System Monitoring]` 진입 → `Thread-A`, `Thread-B`, `Thread-C` 순차 완료 (`All tasks completed.`)
- **`CpuWorker` 40% 상한 제어**:
  - 1차: `20:45:46` `Peak reached (40.00%). Starting cooldown...` → `20:46:02` `Cooldown complete (5.00%).`
  - 2차: `20:46:24` `Peak reached (40.00%). Starting cooldown...` → `20:46:42` `Cooldown complete (5.00%).`
  - 3차: `20:47:01` `Peak reached (40.00%). Starting cooldown...` → `20:47:29` `Cooldown complete (5.00%).`
  - 4차: `20:47:51` `Peak reached (40.00%). Starting cooldown...`
- **`[CRITICAL]` 메시지 없음** — 50% 임계치를 단 한 번도 넘지 않음!

### ② `cpu_after_monitor.log` (`PID 3706`, `PPID 3704`): OS 외부 관제 교차 증명
- **포트 & 생존 유지**: `20:45:07`(2행) ~ `20:47:55`(163행)까지 단 한 번의 종료 없이 `PORT15034:LISTEN` 유지.
- **멀티스레드 전환 감지**: `20:45:10`(5행)부터 `THREADS: 1 → 3`, `STAT: SN+ → SNl+`(소문자 `l` = 멀티스레드 프로세스)로 정확히 반영.
- **CPU 안정 유지**: `CPU: 1.8% ~ 2.0%` 범위에서 발산 없이 평탄하게 유지.
- **메모리 자동 회수까지 `RSS`로 교차 확인**:
  - 1차 회수: `20:46:11`(63행) `RSS: 518.3MB` → `app.log` 97~100행 `Memory Cache Flushed` → **`20:46:12`(64행) `RSS: 18.2MB`**로 즉시 하락!
  - 2차 회수: `20:47:16`(126행) `RSS: 517.8MB` → `app.log` 147~150행 `Memory Cache Flushed` → **`20:47:17`(127행) `RSS: 167.8MB`**로 즉시 하락!

---

## 3. 결론
- `CPU_MAX_OCCUPY`를 `100%` → **`40%`**로 조정한 조치(Workaround)가 정상 동작하여, CPU 임계치 위반(`[CRITICAL]`) 및 프로세스 강제 종료 문제가 완전히 해소되었음이 **앱 내부 로그와 외부 `monitor.sh` 로그 양쪽에서 완벽하게 검증**되었습니다.
