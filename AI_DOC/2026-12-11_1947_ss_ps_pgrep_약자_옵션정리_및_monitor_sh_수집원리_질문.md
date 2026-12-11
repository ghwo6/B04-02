# `ss`, `ps`, `pgrep` 약자·핵심 옵션 정리 및 `monitor.sh` 리소스 수집 원리

- **질문 일시**: 2026-12-11 19:47
- **질문 내용**: 평가 항목 #10에 나오는 `ss`, `ps`, `pgrep`의 약자와 정확한 역할·핵심 옵션, 그리고 `monitor.sh`에서 CPU·MEM 등 리소스 정보를 가져오기 위해 사용한 구체적인 방법을 알려달라.

---

## 답변

## 1. 한눈에 보는 핵심 요약표 (`#10` 보완 대응용)

| 명령어 | 약자 (Full Name) | 본래 역할 | `monitor.sh` 사용 구문 및 핵심 옵션 한 줄 요약 |
| :--- | :--- | :--- | :--- |
| **`ss`** | **S**ocket **S**tatistics | 커널 네트워크 소켓(포트·연결) 상태 통계 조회 | `ss -tln`: `-t`(TCP만), `-l`(LISTEN 대기 포트만), `-n`(포트·IP를 이름 변환 없이 숫자로 즉시 출력) |
| **`ps`** | **P**rocess **S**tatus | `/proc` 기반 프로세스·스레드 현재 상태 스냅샷 조회 | `ps -p "$WORKER_PID" -o ppid=,comm=,%cpu=,%mem=,rss=,stat=`: `-p`(특정 PID만), `-o ...=`(원하는 컬럼만 헤더 없이 출력), `-L`(스레드 단위 출력) |
| **`pgrep`** | **P**rocess **G**lobal **R**egular **E**xpression **P**rint | 조건·정규표현식에 일치하는 프로세스의 **PID만 검색** | `pgrep -f "$TARGET_PATTERN"` / `pgrep -P "$curr_pid"`: `-f`(전체 명령줄 문자열 검색), `-P`(특정 부모 PID의 직계 자식 PID 검색) |
| **`pstree`** *(참고)* | **P**rocess **Tree** | 프로세스 부모-자식 계층을 **트리 모양으로 시각화** | `pstree -p <PID>`: `-p`(각 프로세스 옆에 PID 함께 표시) — *트리 탐색 전용 도구는 `pgrep`이 아니라 `pstree`* |

---

## 2. `ss`, `ps`, `pgrep` 약자와 역할 상세 설명

### ① `ss` — **S**ocket **S**tatistics (소켓 통계)
- **무엇인가?**: 과거에 쓰던 `netstat`을 대체하기 위해 만들어진 리눅스 `iproute2` 패키지의 표준 네트워크 소켓 조회 도구입니다.
- **어떻게 동작하나?**: `/proc/net/tcp` 파일을 일일이 파싱하던 `netstat`과 달리 커널의 Netlink(`tcp_diag`) 인터페이스를 통해 소켓 상태를 직접 조회하므로 훨씬 빠릅니다.
- **질문 확인 ("어떤 포트를 들고 있는지 보는 것?")**: 맞습니다. 서버 프로그램이 특정 TCP 포트를 열어 클라이언트 연결을 기다리고 있는지(`LISTEN`), 아니면 프로세스가 죽어 포트가 닫혔는지(`CLOSED`) 확인할 때 사용합니다.
- **주요 옵션**:
  - `-t` (`--tcp`): TCP 소켓만 필터링
  - `-l` (`--listening`): 현재 연결을 대기 중인 `LISTEN` 상태 포트만 표시
  - `-n` (`--numeric`): `15034` 같은 포트 번호나 IP를 `/etc/services`·DNS로 이름 변환하지 않고 **숫자 그대로** 빠르게 출력
  - `-p` (`--processes`): *(실무 디버깅 시 유용)* 해당 포트를 점유한 프로세스 이름과 PID까지 함께 출력

### ② `ps` — **P**rocess **S**tatus (프로세스 상태)
- **무엇인가?**: 실행 중인 프로세스들의 현재 상태(PID, PPID, CPU 사용률, 메모리 점유량, 실행 상태, 실행 명령어 등)를 **실행 순간의 스냅샷**으로 보여주는 가장 기본적인 리눅스 도구입니다.
- **질문 확인 ("프로세스 정보 보는 것?")**: 맞습니다. `top`/`htop`처럼 주기적으로 화면을 갱신하는 대신, **특정 시점의 수치를 한 번에 텍스트로 출력**하기 때문에 셸 스크립트(`monitor.sh`)에서 `awk`로 값을 잘라 로그 파일에 남기기에 최적화되어 있습니다.
- **주요 옵션**:
  - `-p <PID>`: 전체 프로세스가 아니라 지정한 `<PID>` 1개만 조회 (관제 부하 최소화)
  - `-o <컬럼1>=,<컬럼2>=,...`: 출력할 컬럼을 직접 지정. 컬럼명 뒤에 `=`를 붙이면(`ppid=`) **상단 제목줄(Header)을 생략**해 스크립트 파싱이 쉬워짐
  - `-L`: 프로세스 내부의 **스레드(LWP, Light Weight Process)** 목록까지 한 줄씩 풀어서 출력
  - `--no-headers`: `-L` 등과 함께 써서 헤더 줄을 제거 (`wc -l`로 스레드 개수 셀 때 사용)

### ③ `pgrep` — **P**rocess **G**lobal **R**egular **E**xpression **P**rint (`p` + `grep`)
- **약자 유래**: 텍스트 검색 명령어 `grep`(Global Regular Expression Print) 앞에 프로세스(`p`)를 붙인 이름으로, `ps -ef | grep ... | awk '{print $2}'`처럼 번거롭게 PID만 뽑던 작업을 한 번에 해주는 유틸리티입니다.
- **핵심 개념 정리 (`pgrep` vs `pstree` — 헷갈리기 쉬운 부분!)**:
  - **프로세스 트리를 눈으로 보고 탐색하는 전용 도구**는 **`pstree` (Process Tree)** 입니다.
  - **`pgrep` 자체는 트리 시각화 도구가 아니라 "조건에 맞는 PID 검색기"**입니다.
  - 다만, `monitor.sh`에서는 **`pgrep -P <부모PID>`** 옵션을 `while` 반복문 안에 넣어 **"현재 PID의 자식 PID를 찾고 → 그 자식을 다시 부모로 삼아 손자 PID를 찾는"** 방식으로 **부모-자식 트리를 한 칸씩 내려가며 최하위 워커 PID를 자동 추적**하도록 짰기 때문에, `pgrep`으로 프로세스 트리를 탐색한 것처럼 동작한 것입니다.
- **주요 옵션**:
  - `-f` (`--full`): 프로세스 이름(15자 제한)만이 아니라 **실행 경로·인자를 포함한 전체 명령줄**에서 패턴을 검색
  - `-P <PPID>` (`--parent`): 지정한 부모 PID(`PPID`) 바로 아래에 붙어 있는 **직계 자식 프로세스의 PID만** 출력

---

## 3. `monitor.sh`에서 CPU·MEM 등 리소스 정보를 가져오는 구체적 원리

[monitor.sh](../monitor.sh)는 매 주기(`INTERVAL`)마다 크게 **4단계 파이프라인**을 거쳐 데이터를 수집합니다.

### 1단계: 부모 로더에서 실제 자식 워커(`WORKER_PID`) 추적 (`88행`, `55~69행`, `99행`)
`agent-app-leak`은 실행 시 부모 로더 프로세스가 먼저 뜨고, 그 아래에 실제 작업을 수행하는 자식 워커 프로세스를 띄우는 2단 구조로 동작합니다. 부모 프로세스만 감시하면 `RSS`와 `CPU%`가 거의 변하지 않으므로, `monitor.sh`는 다음 순서로 실제 워커 PID를 찾습니다.

```bash
# 1) 패턴에 일치하는 가장 먼저 뜬 루트(부모) PID 찾기 (자기 자신 $$ 제외)
ROOT_PID="$(pgrep -f "$TARGET_PATTERN" 2>/dev/null | grep -v "^$$\$" | head -n 1 || true)"

# 2) pgrep -P 루프로 직계 자식이 더 이상 없을 때까지(최하위 워커) 내려가기
resolve_worker_pid() {
    local curr_pid="$1"
    local child_pid=""
    while true; do
        child_pid="$(pgrep -P "$curr_pid" 2>/dev/null | tail -n 1 || true)"
        if [[ -z "$child_pid" ]]; then
            break
        fi
        curr_pid="$child_pid"
    done
    echo "$curr_pid"
}
```
- `grep -v "^$$\$"`: `pgrep -f`는 실행 명령줄 전체를 뒤지므로 간혹 `monitor.sh` 자기 자신의 PID(`$$`)가 잡히는 오탐을 막기 위해 제외합니다.

### 2단계: `ps` 단일 호출로 CPU·MEM·RSS·STAT 일괄 추출 (`102~110행`)
워커 PID를 찾았으면, `ps`를 **단 한 번만 호출**해 필요한 6개 지표를 변수 `STATS`에 한 줄로 담아온 뒤 `awk`로 각 필드를 분리합니다.

```bash
STATS="$(ps -p "$WORKER_PID" -o ppid=,comm=,%cpu=,%mem=,rss=,stat= 2>/dev/null || true)"
if [[ -n "$STATS" ]]; then
    PPID_VAL="$(echo "$STATS" | awk '{print $1}')"
    PNAME="$(echo "$STATS" | awk '{print $2}')"
    CPU="$(echo "$STATS" | awk '{print $3}')"
    MEM="$(echo "$STATS" | awk '{print $4}')"
    RSS_MB="$(echo "$STATS" | awk '{printf "%.1f", $5/1024}')"
    STAT="$(echo "$STATS" | awk '{print $6}')"
```

- **왜 `ps`를 여러 번 부르지 않고 한 번에 `STATS`로 받나요?**
  1. **오버헤드 감소**: 매 주기 `ps`를 6번 실행하는 대신 1번만 `fork`/`exec`해 관측자 효과를 줄입니다.
  2. **TOCTOU 방어**: `pgrep`과 `ps` 사이 찰나에 OOM으로 프로세스가 죽어도 `|| true`와 `if [[ -n "$STATS" ]]`로 스크립트가 비정상 종료되지 않습니다.
  3. **동일 시점 정합성**: 같은 스냅샷 시점의 CPU, MEM, RSS 값을 함께 기록합니다.

- **각 지표는 OS 어디서 와서 어떻게 계산되나요?** (모두 리눅스 커널의 `/proc/<PID>/` 가상 파일시스템을 `ps`가 읽어 계산합니다)
  - **`CPU` (`%cpu=`)**: 커널(`/proc/<PID>/stat`)이 기록한 해당 프로세스의 CPU 사용 시간(user + system 틱)을 프로세스 생존 경과 시간으로 나눈 **누적 평균 점유율(%)** 입니다. *(그래서 순간 피크를 보는 `top`의 구간별 CPU%와 약간 다르게 보일 수 있습니다.)*
  - **`MEM` (`%mem=`)**: 프로세스의 실제 물리 메모리 점유량(`RSS`)을 호스트 전체 RAM 용량으로 나눈 비율(%)입니다. *(예: 전체 RAM 16GB 중 100MB 사용 시 약 `0.6%`)*
  - **`RSS_MB` (`rss=` → `awk '{printf "%.1f", $5/1024}'`)**: `ps`의 `rss`(Resident Set Size, `/proc/<PID>/status`의 `VmRSS`)는 **KB(KiB) 단위**의 실제 물리 메모리(RAM) 사용량입니다. `MEMORY_LIMIT`(MB 단위)과 직관적으로 1:1 비교하기 위해 `awk`로 `1024`를 나누고 소수점 첫째 자리까지 `MB`로 변환했습니다.
  - **`STAT` (`stat=`)**: 프로세스 상태를 나타내는 플래그 조합입니다. (`S`: 대기, `R`: 실행 중, `N`: `nice > 0` 우선순위 하향, `l`: 멀티스레드, `+`: 포그라운드 프로세스 그룹)

### 3단계: 스레드 개수 카운트 (`111행`)
```bash
THREADS="$(ps -L -p "$WORKER_PID" --no-headers 2>/dev/null | wc -l | tr -d ' ')"
```
- `ps -L -p "$WORKER_PID" --no-headers`로 해당 워커 프로세스에 속한 모든 스레드(LWP)를 헤더 없이 한 줄에 하나씩 출력한 뒤, `wc -l`로 줄 수를 세고 `tr -d ' '`로 공백을 제거해 스레드 수(`1` → `3`)를 구합니다.

### 4단계: 포트·디스크·방화벽 환경 상태 수집 (`25~52행`, `83~85행`)
프로세스 자체는 살아있더라도 외부 통신이나 디스크 장애가 동반되었는지 함께 기록합니다.

- **포트 상태 (`PORT15034`)**: `ss -tln` 출력에서 `:15034` 뒤에 공백이 오는 줄이 있으면 `LISTEN`, 없으면 `CLOSED` 출력
- **디스크 여유 공간 (`DISK`)**: `df -h / | awk 'NR==2 {print $4}'`로 루트 파일시스템(`/`)의 잔여 가용 용량(Avail, 2번째 줄 4번째 열) 추출
- **방화벽 상태 (`FIREWALL`)**: `ufw status`의 첫 줄 두 번째 필드 또는 `systemctl is-active`로 `active`/`inactive` 확인

---

## 4. 흐름 한눈에 정리

```text
[pgrep -f] 루트 PID 탐색 (자기 자신 $$ 제외)
    │
    ▼
[pgrep -P 루프] 최하위 실제 워커(WORKER_PID) 추적
    │
    ├──▶ [ps -p ... -o ...] PPID, COMM, %CPU, %MEM, RSS(÷1024 → MB), STAT 추출
    ├──▶ [ps -L --no-headers | wc -l] 스레드 수(THREADS) 계산
    ├──▶ [ss -tln] 15034 포트 LISTEN / CLOSED 판별
    └──▶ [df -h /], [ufw/systemctl] 디스크 여유량 및 방화벽 상태 수집
```

---

## 참고 문서 (Related Study & Deep-Dive)
- [`monitor.sh` 설계 핵심 개념 및 아키텍처 정리](./2026-12-04_1951_monitor_sh_%EC%84%A4%EA%B3%84_%ED%95%B5%EC%8B%AC%EA%B0%9C%EB%85%90_%EB%B0%8F_%EC%95%84%ED%82%A4%ED%85%8D%EC%B2%98_%EC%A0%95%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — TOCTOU 방어, 상태 전이, 에러 처리 철학
- [`monitor.sh` `ps` 데이터 수집 및 코드 해석](./2026-12-05_1347_monitor_sh_ps_%EB%8D%B0%EC%9D%B4%ED%84%B0%EC%88%98%EC%A7%91_%EB%B0%8F_%EC%BD%94%EB%93%9C%ED%95%B4%EC%84%9D_%EC%A7%88%EB%AC%B8.md) — 필드 파싱 상세
- [`/proc` 가상 파일시스템에서 CPU·메모리 직접 확인](./2026-12-07_1556_proc_%EA%B0%80%EC%83%81%ED%8C%8C%EC%9D%BC%EC%8B%9C%EC%8A%A4%ED%85%9C%EC%97%90%EC%84%9C_CPU_%EB%A9%94%EB%AA%A8%EB%A6%AC_%EC%A7%81%EC%A0%91%ED%99%95%EC%9D%B8_%EC%A7%88%EB%AC%B8.md) — `ps`가 읽는 커널 파일 원리
- [`pstree` · `htop` 프로세스·멀티스레드 구조 확인](./2026-12-05_1245_pstree_htop_%ED%94%84%EB%A1%9C%EC%84%B8%EC%8A%A4_%EB%A9%80%ED%8B%B0%EC%8A%A4%EB%A0%88%EB%93%9C_%EA%B5%AC%EC%A1%B0%ED%99%95%EC%9D%B8_%EC%A7%88%EB%AC%B8.md) — `pgrep`과 다른 트리 시각화 도구
