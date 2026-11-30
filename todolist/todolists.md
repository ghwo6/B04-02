# B04-02 실행 체크리스트: 컴퓨터가 갑자기 느려지거나 멈췄을 때 원인 찾아 고치기

> **대상 미션**: `agent-leak-app` 운영 장애(OOM Crash, CPU Spike, Deadlock) 관제·분석 및 GitHub Issue 기술 리포트 작성 (+ 보너스: 스케줄링 알고리즘 추론)

---

## 📌 한눈에 보는 핵심 요약

### 1. [사전 준비물]
| 항목 | 세부 요구 조건 | 비고 |
| --- | --- | --- |
| **실행 환경** | 제공 바이너리(Python 기반)를 실행할 수 있는 **Linux 환경** | 로컬 Linux 또는 Docker 컨테이너 등 격리 환경 권장 |
| **제공 파일** | `agent-app-leak.zip` 압축 해제 | `agent-app-leak-x86` (Intel) / `agent-app-leak-arm64` (Apple Silicon) 중 아키텍처에 맞는 바이너리 사용, `monitor.sh` 포함 |
| **실행 계정** | **`root`가 아닌 일반 사용자** | `root` 실행 시 부트 시퀀스 자동 실패 |
| **필수 환경변수** | `AGENT_HOME`, `AGENT_PORT=15034`, `AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files`, `AGENT_KEY_PATH=$AGENT_HOME/api_keys`, `AGENT_LOG_DIR` | 누락 시 부트 실패 |
| **장애 제어 환경변수** | `MEMORY_LIMIT` (정수, `50~512` MB), `CPU_MAX_OCCUPY` (정수, `10~100` %), `MULTI_THREAD_ENABLE` (`true`/`false`, `1`/`0`, `yes`/`no` 허용) | 케이스별 Before & After 실험에 사용 |
| **필수 디렉터리** | `$AGENT_HOME/upload_files`, `$AGENT_HOME/api_keys`, `$AGENT_LOG_DIR` (쓰기 권한 필수) | 실행 전 미리 생성 |
| **인증 키 파일** | `$AGENT_HOME/api_keys/secret.key` | 파일 내용: `agent_api_key_test` |
| **네트워크** | `0.0.0.0:15034` 포트 바인딩 가능 상태 | 공유 네트워크 사용 시 방화벽 설정 유의 |

---

### 2. [제약 사항 / 절대 금지 사항]
- **🚫 절대 금지 — 리버스 엔지니어링**: 제공된 바이너리에 대한 **디컴파일 및 리버스 엔지니어링 시도 금지** (소스 추출·역분석 불가, 오직 관제 데이터와 실행 로그로만 추론)
- **🚫 절대 금지 — `root` 계정 실행**: `root`로 실행하면 부트 시퀀스에서 자동 실패 처리됨
- **✅ 허용 도구**: `monitor.sh`, `ps`, `top`, `htop`, `pstree`, `kill` 등 **리눅스 표준 명령어 및 라이브러리**만 사용
- **⚠️ 환경/보안 주의**: 가능하면 Docker 컨테이너 등 격리된 환경에서 실행하고, 공유 네트워크 환경에서는 `15034` 포트 방화벽 설정에 유의

---

### 3. [제출물 파일 경로 규격]
- **최종 제출 형태**: **PDF 파일** 또는 **GitHub Repository 링크**
- **필수 산출물**: 시스템 장애 분석 및 이슈 리포트 **3건** (GitHub Issue 마크다운 형식)
- **선택(보너스) 산출물**: 스케줄링 알고리즘 추론 분석 리포트 **1건**
- **권장 저장소/파일 구조** (PDF에 고정 파일명 규격은 없으므로 아래처럼 정리하거나 GitHub Issues에 직접 작성 후 링크 제출):
  ```text
  B04-02/
  ├── README.md                          # 전체 요약 및 리포트/이슈 링크 목록
  ├── reports/
  │   ├── 01_oom_crash_issue.md          # [필수] OOM Crash 분석 리포트
  │   ├── 02_cpu_spike_issue.md          # [필수] CPU 과점유 분석 리포트
  │   ├── 03_deadlock_issue.md           # [필수] Deadlock 분석 리포트
  │   └── 04_bonus_scheduling_analysis.md# [보너스] 스케줄링 알고리즘 추론 리포트
  └── screenshots/                       # 리포트에 첨부할 증거 스크린샷 모음
      ├── oom_*.png
      ├── cpu_*.png
      ├── deadlock_*.png
      └── bonus_*.png
  ```
- **필수 리포트 마크다운 공통 규격** (3건 모두 아래 4개 섹션 필수 포함):
  ```markdown
  [Bug] {장애 유형} - {한 줄 요약}

  ## 1. Description (현상 설명)
  ## 2. Evidence & Logs (증거 자료)
  ## 3. Root Cause Analysis (원인 분석)
  ## 4. Workaround & Verification (조치 및 검증)
  ```

---

### 4. [스크린샷 촬영 목록 (필수 / 권장 구분)]

#### 🔴 필수 촬영 목록 (케이스별 최소 증거 요건)
- **Case 1. OOM Crash**
  - [ ] `monitor.sh` 관제 결과에서 메모리 사용량(MEM)이 시간에 따라 상승하는 수치/로그
  - [ ] 프로세스 종료 직전·직후 실행 로그 (`Memory limit exceeded...`, `SELF-TERMINATED...`)
  - [ ] `MEMORY_LIMIT` 변경 전후 비교 결과 (최소 2회 실행: 생존 시간 또는 종료 시점 차이)
- **Case 2. CPU Spike**
  - [ ] CPU 사용률 급상승 구간 (`top`, `ps`, 또는 `monitor.sh` 관제 화면)
  - [ ] Watchdog 종료 로그 (`WATCHDOG... SIGTERM` / `INITIATING EMERGENCY ABORT (SIGTERM)`)
  - [ ] `CPU_MAX_OCCUPY` 변경 전후 비교 결과 (종료 여부 또는 생존 시간 변화)
- **Case 3. Deadlock**
  - [ ] 프로세스 PID가 살아있음을 보여주는 출력 (`ps -ef | grep ...`)
  - [ ] 스레드별 CPU/MEM 변화가 정체된 증거 (`top -H` 또는 `ps -L`)
  - [ ] 멈춘 시점의 프로그램 마지막 실행 로그 (`WAITING... BLOCKED`)
  - [ ] `MULTI_THREAD_ENABLE` 변경 전후 비교 (`true` → Deadlock 재현 vs `false` → 정상 동작)

#### 🟡 권장 촬영 목록 (리포트 설득력·완성도 보강)
- [ ] 부트 시퀀스 정상 통과 화면 (환경변수/`secret.key` 검증 및 `0.0.0.0:15034` 바인딩 확인)
- [ ] `pstree` 또는 `htop`으로 프로세스 및 멀티스레드 구조 확인 화면
- [ ] [보너스] 정상 실행 중 워커 스레드 타임스탬프·진행률 교체 패턴 로그 구간
- [ ] GitHub Issue로 실제 등록하여 마크다운·이미지가 깔끔하게 렌더링된 최종 화면

---

## 🛠️ 단계별 실행 체크리스트

### Phase 0. 실행 환경 구성 및 부트 시퀀스 통과

- [ ] **0-1. Linux 환경 및 CPU 아키텍처 확인 후 바이너리 준비**
  - `agent-app-leak.zip`을 해제하고, 현재 환경 아키텍처(`x86_64` vs `aarch64`/`arm64`)에 맞는 바이너리(`agent-app-leak-x86` 또는 `agent-app-leak-arm64`)와 `monitor.sh`에 실행 권한을 부여한다.
  - **완료 검증 방법**:
    - 명령어: `uname -m && ls -la`
    - 기대 결과: 아키텍처(`x86_64` 또는 `aarch64`)가 확인되고, 해당 바이너리와 `monitor.sh`에 `-rwxr-xr-x` 실행 권한(`chmod +x`)이 부여되어 있음.
  - **자주 막히는 실수**:
    - macOS 호스트에서 Linux 바이너리를 그대로 실행해 `Exec format error` 발생 (Docker Linux 컨테이너나 Linux VM 사용 필요).
    - Apple Silicon(ARM64) 환경에서 `x86` 바이너리를 실행하거나, 실행 권한(`chmod +x`)을 주지 않아 `Permission denied` 발생.

- [ ] **0-2. 일반 사용자 계정 확인 및 필수 디렉터리 / `secret.key` 생성**
  - `root`가 아닌 일반 사용자 계정인지 확인하고, `$AGENT_HOME` 기준 필수 디렉터리와 인증 키 파일을 생성한다.
  - **완료 검증 방법**:
    - 명령어:
      ```bash
      whoami
      ls -ld "$AGENT_HOME/upload_files" "$AGENT_HOME/api_keys" "$AGENT_LOG_DIR"
      cat "$AGENT_HOME/api_keys/secret.key"
      ```
    - 기대 결과: `whoami`가 `root`가 아닌 일반 사용자명 출력, 3개 디렉터리 모두 존재 및 현재 사용자 쓰기 권한 보유, `secret.key` 내용이 정확히 `agent_api_key_test`로 출력.
  - **자주 막히는 실수**:
    - Docker 컨테이너 기본 접속 계정이 `root`인데 그대로 실행해 부트 시퀀스 실패 (`useradd` + `su - <user>` 필요).
    - `secret.key` 파일에 불필요한 공백이나 오타가 들어가 인증 실패.
    - `$AGENT_LOG_DIR`를 `root` 소유로 만들어 일반 사용자 쓰기 권한이 없는 경우.

- [ ] **0-3. 필수 환경변수 설정 및 `15034` 포트 가용성 확인**
  - 모든 필수 환경변수를 `export`(또는 `.bashrc`/`.bash_profile` 등록 후 `source`)하고, `15034` 포트가 이미 점유 중인지 확인한 뒤 앱을 시험 실행한다.
  - **완료 검증 방법**:
    - 명령어:
      ```bash
      env | grep -E "AGENT_|MEMORY_LIMIT|CPU_MAX_OCCUPY|MULTI_THREAD_ENABLE"
      ss -tlnp | grep 15034 || netstat -tlnp | grep 15034
      ```
    - 기대 결과: 8개 필수 환경변수가 모두 허용 범위 내 값으로 설정되어 있고, 실행 전 `15034` 포트가 비어 있으며, 실행 후 부트 시퀀스를 통과해 정상 기동됨.
  - **자주 막히는 실수**:
    - `MEMORY_LIMIT`(50~512)이나 `CPU_MAX_OCCUPY`(10~100)에 단위(`MB`, `%`)를 함께 적어 정수 파싱 실패.
    - 환경변수를 `export` 없이 셸 변수로만 선언해 자식 프로세스(`agent-leak-app`)에 전달되지 않음.
    - 이전 실행 프로세스가 남아 있어 `0.0.0.0:15034` 바인딩 충돌(`Address already in use`) 발생.

> `cf)` **스스로 고민해 보기 (Phase 0)**
> - 왜 실무 애플리케이션들은 `root` 계정 실행을 금지하고 최소 권한(Least Privilege) 일반 사용자로 실행하도록 강제할까?
> - 환경변수(`export`)가 부모 셸에서 자식 프로세스로 전달되는 방식과, 부트 시퀀스(Fail-Fast 검증)가 운영 환경 장애 예방에 왜 중요할까?

---

### Phase 1. [필수 과제 1] 메모리 누수(OOM Crash) 관측, 분석 및 리포팅

- [ ] **1-1. `monitor.sh` 관제 및 메모리 상승 패턴(Before) 관측**
  - `MEMORY_LIMIT`을 비교적 낮은 값(예: `100` 또는 `256`)으로 설정하고 `agent-leak-app`과 `monitor.sh`를 함께 실행해, 물리 메모리(RSS/MEM%)가 시간 경과에 따라 증가하는 패턴과 종료 시점 로그를 수집한다.
  - **완료 검증 방법**:
    - 명령어: `./monitor.sh` 실행(또는 관제 로그 `tail -f monitor.log`) 및 앱 로그 확인 (`grep -iE "MemoryGuard|Memory limit|SELF-TERMINATED" <로그파일>`)
    - 기대 결과: `monitor.sh` 출력에서 CPU는 비교적 안정적인 반면 MEM 수치가 선형적으로 상승하고, 임계치 도달 시 `Memory limit exceeded...`, `SELF-TERMINATED...` 로그와 함께 프로세스가 종료됨.
  - **자주 막히는 실수**:
    - 다른 장애 조건(`CPU_MAX_OCCUPY`가 너무 낮거나 `MULTI_THREAD_ENABLE=true`로 먼저 Deadlock/Watchdog 발생)이 OOM보다 먼저 터져 메모리 누수 패턴을 끝까지 못 보는 경우 → 변인 통제 필요.
    - 프로세스가 종료된 뒤 터미널 스크롤이 날아가 로그를 못 남김 → 반드시 파일 리다이렉션(`tee`)이나 `$AGENT_LOG_DIR` 로그를 보존할 것.

- [ ] **1-2. `MEMORY_LIMIT` 상향 조정(After) 및 최소 2회 실행 비교 검증**
  - `MEMORY_LIMIT`을 기존 값보다 높게(예: `128` → `512` 또는 `256` → `512`, 범위 `50~512`) 조정해 재실행하고, 기존 대비 생존 시간 및 종료 임계치 변화를 측정·캡처한다.
  - **완료 검증 방법**:
    - 명령어: `export MEMORY_LIMIT=512` 적용 후 재실행, Before 실행 시간 vs After 실행 시간 및 `monitor.sh` 최대 메모리 수치 비교.
    - 기대 결과: Before 대비 After에서 프로세스 생존 시간이 뚜렷하게 늘어나며, 변경된 임계치에 도달할 때까지 유지됨이 로그 타임스탬프로 증명됨.
  - **자주 막히는 실수**:
    - `.bash_profile`/`.bashrc` 수정 후 `source`를 잊어 이전 환경변수 값이 그대로 적용된 채 재실행.
    - 1회만 실행하고 Before & After 비교 근거(최소 2회 실행)를 누락.

- [ ] **1-3. OOM Crash GitHub Issue 리포트 작성**
  - 필수 템플릿(`Description`, `Evidence & Logs`, `Root Cause Analysis`, `Workaround & Verification`)에 맞춰 작성한다.
  - **완료 검증 방법**:
    - 체크: 아래 3가지 필수 증거가 모두 본문에 포함되었는지 확인
      1. `monitor.sh` 메모리 상승 수치/캡처
      2. 종료 직전·직후 로그(`Memory limit exceeded...`, `SELF-TERMINATED...`)
      3. `MEMORY_LIMIT` 변경 전후 비교(최소 2회 실행) + 근본 해결 방향(예: 힙 객체 해제/리팩토링)
    - 기대 결과: 제3자가 리포트만 읽고도 발생 조건 → 증거 → OS/메모리 원리 → 임시 조치 효과를 재현·이해할 수 있음.
  - **자주 막히는 실수**:
    - "메모리가 늘어나서 꺼졌다" 수준으로만 적고, 힙(Heap) 메모리 누수와 MemoryGuard(또는 OS OOM Killer의 `SIGKILL`) 동작 원리를 누락.
    - 임시 조치(`MEMORY_LIMIT` 상향)를 근본 해결책처럼 서술함 (임시 지연일 뿐 누수 자체는 남는다는 점을 명시해야 함).

> `cf)` **스스로 고민해 보기 (Phase 1)**
> - 프로세스의 가상 메모리 구조(Code, Data, Heap, Stack) 중 메모리 누수는 주로 어느 영역에서 발생하며, 왜 특정 프로세스의 누수가 시스템 전체 성능 저하(Swap, 페이지 폴트, OOM Killer)로 번질 수 있을까?
> - 애플리케이션 자체의 `MemoryGuard`가 `SIGKILL`로 자가 종료하는 방식과, 리눅스 커널의 `OOM Killer`가 개입하는 방식에는 어떤 공통점과 차이가 있을까?

---

### Phase 2. [필수 과제 2] CPU 과점유(CPU Spike / Latency) 관측, 분석 및 리포팅

- [ ] **2-1. CPU 사용률 급상승 구간 관측 및 Watchdog 종료 로그 확보 (Before)**
  - `CPU_MAX_OCCUPY`를 낮은 임계치(예: `20`~`50`, 범위 `10~100`)로 설정하고 `agent-leak-app` 실행 중 `monitor.sh`, `top`, `ps`로 특정 프로세스의 CPU 점유율 급상승과 Watchdog 종료 로그를 수집한다.
  - **완료 검증 방법**:
    - 명령어:
      ```bash
      top -b -n 5 -p $(pgrep -f agent-leak-app)
      ps -eo pid,ppid,cmd,%cpu,%mem --sort=-%cpu | head -n 10
      grep -iE "WATCHDOG|SIGTERM|ABORT" <로그파일>
      ```
    - 기대 결과: 시스템 전체가 아닌 `agent-leak-app` 프로세스의 `%CPU`가 급상승하는 구간이 포착되고, 로그에 `WATCHDOG` 및 `SIGTERM`(`INITIATING EMERGENCY ABORT (SIGTERM)` 등) 메시지가 출력되며 종료됨.
  - **자주 막히는 실수**:
    - `top`을 대화형으로만 보고 지나쳐 증거 스크린샷/텍스트를 못 남김 (`top -b` 배치 모드 또는 즉시 캡처 활용).
    - `CPU_MAX_OCCUPY`를 너무 높게(`100`) 둔 상태에서 테스트해 Watchdog가 발동하기 전에 OOM이 먼저 발생.

- [ ] **2-2. `CPU_MAX_OCCUPY` 조정(After) 및 Before & After 비교 검증**
  - `CPU_MAX_OCCUPY` 값을 변경(예: `30` → `90` 또는 반대로 상향/하향)하여 재실행하고, Watchdog 발동 여부 또는 프로세스 생존 시간 변화를 비교한다.
  - **완료 검증 방법**:
    - 명령어: `export CPU_MAX_OCCUPY=<조정값>` 후 재실행하여 Before 대비 종료 시점/생존 시간/Watchdog 트리거 여부 비교.
    - 기대 결과: 임계치 조정에 따라 Watchdog 종료 시점이 늦춰지거나 종료가 회피됨이 수치·로그로 확인됨.
  - **자주 막히는 실수**:
    - 멀티코어 환경에서 `top`의 `%CPU`가 100%를 넘게 표시(Irix mode)되는 것을 오해하거나, `monitor.sh` 측정 기준과 혼동해 수치 해석을 틀리는 경우.

- [ ] **2-3. CPU 과점유 GitHub Issue 리포트 작성**
  - 장애가 단순 프로그램 크래시(오류)가 아니라 **과점유 방지 정책(Watchdog)에 의한 시스템 보호 조치(`SIGTERM`)**였음을 논리적으로 입증하여 리포트를 작성한다.
  - **완료 검증 방법**:
    - 체크: 아래 3가지 필수 증거 포함 확인
      1. CPU 사용률 급상승 구간(`top` / `ps` / `monitor.sh`) 캡처
      2. Watchdog 종료 로그(`WATCHDOG... SIGTERM`)
      3. `CPU_MAX_OCCUPY` 변경 전후 비교 결과
    - 기대 결과: CPU 과점유 원인, Watchdog의 `SIGTERM` 보호 메커니즘, 환경변수 조정 전후 비교가 명확히 정리됨.
  - **자주 막히는 실수**:
    - `SIGKILL`(즉시 강제 종료, OOM 케이스)과 `SIGTERM`(정상 종료 요청 시그널, Watchdog 케이스)의 차이를 구분하지 않고 뭉뚱그려 서술.

> `cf)` **스스로 고민해 보기 (Phase 2)**
> - 특정 프로세스 하나가 CPU를 과점유(예: 무한 루프, 과도한 연산)하면 왜 같은 서버의 다른 프로세스들까지 응답 지연(Latency)을 겪게 될까? (Run Queue, 컨텍스트 스위칭, CPU 스케줄링 관점)
> - Watchdog이 프로세스를 종료할 때 `SIGKILL(9)` 대신 `SIGTERM(15)`을 보내는 설계 의도는 무엇일까?

---

### Phase 3. [필수 과제 3] 교착상태(Deadlock) 진단, 분석 및 리포팅

- [ ] **3-0. (선행 개념 점검) Deadlock 핵심 이론 확인**
  - 실습 전 **식사하는 철학자들 문제(Dining Philosophers Problem)**와 **교착상태 4대 필요조건**(상호 배제, 점유 대기, 비선점, 순환 대기)을 간단히 복습한다.
  - **완료 검증 방법**: 4대 조건 각각의 의미를 한 문장으로 떠올릴 수 있고, 로그에서 어떤 패턴이 나오면 순환 대기인지 예상할 수 있음.
  - **자주 막히는 실수**: 개념 없이 로그만 보고 "프로그램이 그냥 느려진 것"으로 오인해 기다리다 시간을 허비함.

- [ ] **3-1. `MULTI_THREAD_ENABLE=true` 상태에서 무응답(Deadlock) 재현 및 증거 수집 (Before)**
  - `MULTI_THREAD_ENABLE=true`로 설정해 실행하고, 프로세스가 종료되지 않은 채 멈춘 상태에서 PID 생존, 스레드별 CPU/MEM 정체, 마지막 로그를 수집한다.
  - **완료 검증 방법**:
    - 명령어:
      ```bash
      ps -ef | grep agent-leak-app
      top -H -b -n 3 -p $(pgrep -f agent-leak-app)
      # 또는
      ps -L -o pid,lwp,stat,%cpu,%mem,comm -p $(pgrep -f agent-leak-app)
      tail -n 30 <로그파일>
      ```
    - 기대 결과:
      1. `ps -ef`에서 프로세스 PID가 살아 있음(종료되지 않음).
      2. `top -H` 또는 `ps -L`에서 여러 스레드(LWP)가 존재하나 CPU/MEM 변화가 정체(`0.0%`, `Sl` 대기 상태 등)되어 있음.
      3. 프로그램 마지막 로그가 `WAITING... BLOCKED` 등 락/자원 대기 지점에서 더 이상 진행되지 않음.
  - **자주 막히는 실수**:
    - `top`만 보고 스레드 단위(`top -H` 또는 `ps -L`) 확인을 빠뜨려 필수 증거 요건 누락.
    - `ps -ef | grep agent` 결과에 `grep --color=auto agent` 줄만 남은 것을 프로세스가 살아있는 것으로 착각.
    - Deadlock에 걸린 프로세스를 종료(`kill -9 <PID>`)하지 않고 다음 테스트를 실행해 `15034` 포트 충돌 발생.

- [ ] **3-2. `MULTI_THREAD_ENABLE=false` 변경(After) 및 회피 검증 + 프로세스 정리**
  - 기존 멈춘 프로세스를 `kill`로 정리한 뒤, `MULTI_THREAD_ENABLE=false`로 변경해 재실행하고 Deadlock 없이 정상 동작(로그 지속 출력)함을 비교 확인한다.
  - **완료 검증 방법**:
    - 명령어:
      ```bash
      kill -9 <멈춘_PID>
      export MULTI_THREAD_ENABLE=false
      ```
      재실행 후 `tail -f <로그파일>`로 로그가 멈추지 않고 진행되는지 확인.
    - 기대 결과: Before(`true`)에서는 `WAITING... BLOCKED`에서 영구 멈춤, After(`false`)에서는 Deadlock이 발생하지 않고 작업이 정상 진행됨.
  - **자주 막히는 실수**:
    - 멈춘 프로세스가 `SIGTERM`(`kill <PID>`)에 응답하지 않는데 종료된 줄 알고 바로 재실행 (`ps -ef`로 완전히 죽었는지 확인 필요, 안 죽으면 `kill -9`).

- [ ] **3-3. Deadlock GitHub Issue 리포트 작성**
  - 마지막 로그를 근거로 서로 다른 스레드가 상대방이 점유한 락/자원을 무한히 기다리는 **순환 대기(Circular Wait)** 및 **상호 배제(Mutual Exclusion)** 상태를 논리적으로 증명해 리포트를 작성한다.
  - **완료 검증 방법**:
    - 체크: 아래 4가지 필수 증거 포함 확인
      1. PID 존재 증거 (`ps -ef | grep ...`)
      2. CPU/MEM 변화 정체 증거 (`top -H` 또는 `ps -L`)
      3. 마지막 로그 지점 (`WAITING... BLOCKED`)
      4. 스레드/락 대기 추론 근거 + `MULTI_THREAD_ENABLE` 전후 비교
    - 기대 결과: "프로세스가 죽은 장애(OOM/Watchdog)"와 "살아있지만 멈춘 장애(Deadlock)"의 진단 차이가 명확히 드러남.
  - **자주 막히는 실수**:
    - 마지막 로그의 스레드 ID/락 이름 간 관계를 연결해 설명하지 않고 "데드락이 걸렸다"고 결론만 적음 (예: `Thread-A`가 `Lock-1`을 점유한 채 `Lock-2` 대기, `Thread-B`가 `Lock-2`를 점유한 채 `Lock-1` 대기하는 구조로 도식화하면 좋음).

> `cf)` **스스로 고민해 보기 (Phase 3)**
> - OOM이나 Watchdog처럼 프로세스가 아예 죽어버리는 장애보다, Deadlock처럼 "살아있는데 응답이 없는(Hang)" 장애가 실서버 운영에서 더 위험하고 탐지하기 어려운 이유는 무엇일까?
> - 교착상태 4대 조건 중 실무 코드에서 가장 현실적으로 깨뜨리기 쉬운 조건(예: 락 획득 순서 통일 → 순환 대기 제거, 타임아웃 설정 → 비선점/무한 대기 완화)은 무엇일까?

---

### Phase 4. [보너스 과제 (선택)] 로그 패턴 분석을 통한 스케줄링 알고리즘 추론

- [ ] **4-1. 정상 실행 상태 워커 스레드 로그 수집 및 패턴화**
  - 장애가 발생하지 않는 정상 구간에서 `agent-leak-app`의 워커(Worker) 스레드 작업 로그를 수집하고, 타임스탬프와 작업 진행률(Progress) 기준으로 실행 순서 및 교체 주기를 표나 타임라인으로 정리한다.
  - **완료 검증 방법**:
    - 명령어: `grep -E "Thread|Task|Progress|Resumed" <로그파일> | head -n 40` (실제 앱 로그 포맷에 맞춰 키워드 조정)
    - 기대 결과: 여러 스레드/작업의 시작·진행·중단·재개 시점과 시간 간격(예: 일정 ms/초 단위 교체 여부)을 한눈에 볼 수 있는 로그 스냅샷 확보.
  - **자주 막히는 실수**:
    - 장애 직전 로그만 수집해 정상 스케줄링 교체 패턴을 충분히 확보하지 못함.

- [ ] **4-2. 스케줄링 알고리즘 역추론 및 아키텍처 적합성 분석 리포트 작성**
  - 수집한 패턴을 근거로 **Round-Robin, FCFS, Priority** 중 어떤 기법인지 소거법·근거 중심으로 논리적 추론하고, 해당 알고리즘의 기술적 장단점과 적합한 서비스 아키텍처(예: 실시간 응답이 중요한 웹 서버 vs 처리량이 중요한 배치 서버)를 분석해 리포트를 작성한다.
  - **완료 검증 방법**:
    - 체크: 아래 3개 항목이 리포트(`# [Analysis] 로그 패턴 분석을 통한 스케줄링 알고리즘 추론`)에 모두 포함되었는지 확인
      1. 타임스탬프/진행률이 포함된 실제 로그 스냅샷
      2. FCFS / Priority / Round-Robin 비교를 통한 논리적 역추론 근거
      3. 추론 알고리즘의 장단점 + 적합한 서비스 유형 분석
    - 기대 결과: 단순 추측이 아니라 로그의 "중단·재개·교체 주기" 증거에 기반한 설득력 있는 분석 문서 완성.
  - **자주 막히는 실수**:
    - PDF의 예시 로그를 그대로 복사해 넣는 실수 (반드시 본인이 실행해 수집한 실제 로그를 분석해야 함).
    - 알고리즘 이름만 맞히고 "장단점 및 적합한 서비스 아키텍처 분석" 항목을 누락.

> `cf)` **스스로 고민해 보기 (Phase 4)**
> - Round-Robin에서 타임 퀀텀(Time Quantum)이 너무 짧으면 어떤 오버헤드(Context Switching)가 발생하고, 너무 길면 어떤 알고리즘(FCFS)과 비슷해질까?
> - 왜 "평균 응답 시간(Response Time)"이 중요한 웹 서버와 "전체 처리량(Throughput)"이 중요한 배치 서버가 서로 다른 스케줄링 전략을 선호할까?

---

### Phase 5. 최종 검수 및 제출

- [ ] **5-1. 전체 산출물 필수 항목 교차 검증**
  - 필수 리포트 3건(OOM, CPU, Deadlock) + 보너스 리포트 1건(선택)이 템플릿 구조, 육하원칙, 케이스별 최소 증거 요건을 모두 충족하는지 최종 점검한다.
  - **완료 검증 방법**:
    - 체크:
      - [ ] 3건 모두 `[Bug]` 제목 + 4개 섹션(`Description`, `Evidence & Logs`, `Root Cause Analysis`, `Workaround & Verification`) 완비
      - [ ] 각 케이스별 Before & After 비교 수치/스크린샷 누락 없음
      - [ ] 모든 이미지 링크가 깨지지 않고 정상 렌더링됨
      - [ ] 바이너리 디컴파일/리버스 엔지니어링 내용이 전혀 포함되지 않음
  - **자주 막히는 실수**:
    - 마크다운에 로컬 절대 경로(`/Users/.../img.png`)로 이미지를 첨부해 GitHub나 PDF에서 이미지가 깨지는 실수 → 상대 경로 사용 또는 GitHub Issue 이미지 업로드 활용.

- [ ] **5-2. 최종 제출 (PDF 또는 GitHub Repository 링크)**
  - GitHub Repository(및 GitHub Issues)에 푸시/등록하거나 깔끔하게 PDF로 내보내 제출한다.
  - **완료 검증 방법**: 시크릿 창(또는 로그아웃 상태)에서 GitHub Repository/Issue 링크가 정상 열람되는지, 또는 PDF 파일 내 코드 블록·스크린샷이 잘리지 않았는지 확인.
  - **자주 막히는 실수**:
    - GitHub 저장소를 Private으로 두고 링크만 제출해 평가자가 열람 불가.

---

## 🧠 셀프 체크: 과제 목표를 내 말로 설명할 수 있는가?

아래 5가지 질문에 **참고 자료를 보지 않고 내 말로 30초~1분 안에 설명**할 수 있다면 미션 목표를 완전히 달성한 것입니다.

- [ ] **1. 메모리 구조와 누수의 영향**: 프로세스의 메모리 구조(특히 Heap)를 설명하고, 한 프로세스의 메모리 누수가 왜 시스템 전체 장애(성능 저하, OOM)로 이어지는지 설명할 수 있는가?
- [ ] **2. CPU 과점유와 시스템 지연**: 특정 프로세스의 CPU 과점유가 다른 프로세스 및 전체 시스템의 응답 지연(Latency)을 유발하는 원리와, Watchdog(`SIGTERM`)의 역할을 설명할 수 있는가?
- [ ] **3. 교착상태(Deadlock) 개념과 진단**: 교착상태의 4대 조건(상호 배제, 점유 대기, 비선점, 순환 대기)을 설명하고, 프로세스가 "죽지 않고 멈춘 상태"를 `ps`, `top -H`, `ps -L`, 로그로 어떻게 판별하는지 설명할 수 있는가?
- [ ] **4. 증거 기반 장애 리포팅과 협업**: "프로그램이 꺼졌다" 대신 관제 데이터와 로그를 근거로 육하원칙에 맞게 현상·원인·임시 조치(Workaround)·검증(Before & After)을 GitHub Issue로 작성해 동료 개발자와 소통할 수 있는가?
- [ ] **5. [보너스] 스케줄링 알고리즘 추론**: 실행 로그의 타임스탬프와 작업 교체 패턴만으로 스케줄링 방식(Round-Robin / FCFS / Priority)을 추론하고, 서비스 성격에 따른 장단점을 설명할 수 있는가?
