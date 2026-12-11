# Deadlock 상태에서 `htop`·`pstree`에 4개가 찍히는 이유 (프로세스 2개 + 스레드 2개 해석)

- **질문 일시**: 2026-12-07 16:22
- **질문 내용**: Deadlock 진행 중 `htop`과 `pstree`에 4개가 찍히는데, Deadlock을 위해 프로세스를 각각 A, B로 만든 것인지 확인하고 추가 설명해 달라

---

## 답변

**핵심 추론은 정확합니다.** 4개 중 아래 2개가 Deadlock을 일으키는 두 워커(`Worker-Thread-1`, `Worker-Thread-2`)에 해당합니다.
다만 정확히는 **"프로세스 4개"가 아니라 "프로세스 2개 + 스레드 2개"** 구조입니다.

---

## 1. `pstree -p` & `htop`에 찍힌 4개의 정확한 정체

```text
bash(1866) ─┬─ agent-app-leak(7688) ─── agent-app-leak(7690) ─┬─ {agent-app-leak}(7691)
            │                                                  └─ {agent-app-leak}(7692)
            └─ tee(7689)
```

| `pstree -p` | `htop` (`deadlock_before.png`) | 정체 | 역할 (`deadlock_before_app.log` 대조) |
| --- | --- | --- | --- |
| `agent-app-leak(7688)` | `4891` (`NI 0`, `RES 2408K`) | **부모 로더 프로세스** | 바이너리 실행 로더 역할 후 대기(`S`) |
| `agent-app-leak(7690)` | `4893` (`NI 10`, `RES 18832K`) | **자식 앱 프로세스 (메인 스레드)** | `[AgentWorker] Waiting for worker threads to complete transactions...` (L36) — 워커 완료 대기(`S`) |
| **`{agent-app-leak}(7691)`** | **`5038`** (초록색, `RES 18832K`) | **워커 스레드 1 (`Worker-Thread-1`)** | `[Shared_Memory_A]` 락 점유 중(`Holding`) → `[Socket_Pool_B]` 대기(`BLOCKED`) |
| **`{agent-app-leak}(7692)`** | **`5039`** (초록색, `RES 18832K`) | **워커 스레드 2 (`Worker-Thread-2`)** | `[Socket_Pool_B]` 락 점유 중(`Holding`) → `[Shared_Memory_A]` 대기(`BLOCKED`) |

---

## 2. 왜 "프로세스"가 아니라 "스레드"라고 확신할 수 있는가? (3가지 증거)

1. **`pstree`의 `{중괄호}` 표기**:
   - `pstree`는 독립 프로세스는 이름만 쓰고, **프로세스 내부의 스레드(LWP)는 `{agent-app-leak}`처럼 중괄호로 감싸서 표시**합니다.
2. **`htop`의 초록색 표시 & 동일한 메모리 수치**:
   - `5038`, `5039`는 `htop`에서 **초록색(유저 공간 스레드)**으로 표시됩니다.
   - 또한 메인 스레드 `4893`과 `VIRT(172M)`, `RES(18832K)`, `SHR(10360K)`가 **완전히 동일**합니다 (같은 프로세스의 힙 메모리를 공유하기 때문).
3. **`monitor.sh`의 `THREADS:3` & `STAT:SNl+`**:
   - 부트 직후(`16:06:54 ~ 16:07:00`)에는 `THREADS:1` (`STAT:SN+`)이었다가,
   - `16:07:02`에 두 워커 스레드가 생성되면서 **`THREADS:3`** (메인 1 + 워커 2), **`STAT:SNl+`** (`l` = 멀티스레드 프로세스)로 바뀐 뒤 `CPU: 0.0%`, `RSS: 18.3~18.4MB`로 완전히 정체됩니다.

---

## 3. 로그로 확인되는 교착상태(순환 대기) 구조

`evidence/DEADLOCK/deadlock_before_app.log` (L32~42):

```text
[Worker-Thread-1] ──(점유: Holding)──▶ [Shared_Memory_A]
        ▲                                      │
   (대기: BLOCKED)                        (대기: BLOCKED)
        │                                      ▼
[Socket_Pool_B]   ◀──(점유: Holding)── [Worker-Thread-2]
```

- **상호 배제(Mutual Exclusion)**: `Strict resource locking`으로 각 자원은 한 번에 한 스레드만 점유 가능
- **점유 대기(Hold and Wait)**: 각 스레드가 락 1개를 쥔(`Holding`) 상태에서 다른 락을 요청
- **비선점(No Preemption)**: 상대방이 자발적으로 풀기 전까지 강제로 빼앗을 수 없음
- **순환 대기(Circular Wait)**: `Thread-1 → Socket_Pool_B(Thread-2 보유) → Shared_Memory_A(Thread-1 보유)` 원형 대기 고리 완성 → 영구 정지(`BLOCKED`)

---

## 4. Deadlock 리포트용 남은 증거 체크

- **확보 완료**:
  - [img_for_md/deadlock_before.png](file:///Users/ghwo61351/tasks_ghwo6/B04-02/img_for_md/deadlock_before.png) (앱 로그 `WAITING/BLOCKED` + `htop` 4개 모두 `S` / `CPU 0.0%` + `monitor.sh` `THREADS:3` / `RSS 18.4MB` 고정)
  - `pstree -p` 스크린샷 (부모-자식-스레드 트리)
- **추가 확보 권장 / 필수**:
  1. `ps -ef | grep agent-app-leak` 및 `ps -L -p <워커PID>` (또는 `top -H`) 텍스트 증거
  2. 멈춘 프로세스 종료(`kill -9 <워커PID> <부모PID>`) 후 **`MULTI_THREAD_ENABLE=false` (After)** 재실행하여 Deadlock 회피 검증 로그 확보

---

## 참고 문서 (Related Study & Deep-Dive)
- [평가 항목 #15 보완: 데드락 스레드 콜스택 추적 및 `futex_wait` 커널 분석](./2026-12-11_2038_%ED%8F%89%EA%B0%8015%EB%B2%88_%EB%8D%B0%EB%93%9C%EB%9D%BD_%EC%8A%A4%EB%A0%88%EB%93%9C_%EC%BD%9C%EC%8A%A4%ED%83%9D_%EC%B6%94%EC%A0%81_%EB%B0%8F_futex_wait_%EB%B6%84%EC%84%9D_%EC%A7%88%EB%AC%B8.md) — `PID 27802` 커널 콜스택 교차 대조
- [Deadlock 로그 기반 심화 추론 3가지](./2026-12-07_2154_Deadlock_%EB%A1%9C%EA%B7%B8%EA%B8%B0%EB%B0%98_%EC%8B%AC%ED%99%94%EC%B6%94%EB%A1%A0_3%EA%B0%80%EC%A7%80_%EC%A7%88%EB%AC%B8.md) — 로그 기반 심화 분석
- [Deadlock 장애 분석 리포트](../reports/03_deadlock_issue.md) — 최종 제출 리포트
