# OOM · CPU Spike · Deadlock 근본 해결 방법(Root Fix) 상세 가이드

- **질문 일시**: 2026-12-07 20:04
- **질문 내용**: OOM, CPU Spike, Deadlock 각각에 대해 임시 조치(Workaround)가 아닌 코드·설계·아키텍처 차원의 **근본 해결 방법(Root Fix)**을 자세히 설명해 달라

---

## 핵심 전제: 임시 조치(Workaround)와 근본 해결(Root Fix)의 차이

이번 `B04-02` 미션에서 조정한 환경변수들은 **운영 장애를 당장 멈추거나 시간을 버는 임시 조치(Workaround)**입니다.

| 장애 유형 | 미션에서 한 임시 조치 (Workaround) | 임시 조치만으로는 안 되는 이유 | 근본 해결 (Root Fix) 목표 |
| --- | --- | --- | --- |
| **OOM** | `MEMORY_LIMIT` 상향 (`100MB → 256MB`) | 생존 시간만 `11s → 33s`로 늘 뿐 **누수 자체는 계속 발생** | 힙(Heap) 누수 제거 및 메모리 상한 구조화 |
| **CPU Spike** | `CPU_MAX_OCCUPY` 하향 (`100% → 40%`) | 쿨다운으로 상한을 막아줄 뿐 **고부하 연산 구조 자체는 남음** | 병목 함수 최적화 및 비동기·수평 확장 |
| **Deadlock** | `MULTI_THREAD_ENABLE=False` | 데드락은 피하지만 **멀티스레드 동시성·처리량 이점을 포기** | 락 구조 재설계로 **동시성과 안전성을 동시에 확보** |

---

## 1. OOM (메모리 누수) 근본 해결 방법

### ① 문제 코드 패턴 vs 해결 코드 패턴 (Python 예시)
실제 장애(`MemoryWorker`)처럼 전역 리스트·캐시에 객체를 계속 쌓기만 하고 해제하지 않으면, 함수가 끝나도 참조가 남아 가비지 컬렉터(GC)가 회수하지 못합니다.

```python
# [Before] 누수 발생: 전역 리스트에 25MB 청크가 끝없이 누적됨
cache_store = []

def handle_request(chunk_25mb):
    cache_store.append(chunk_25mb)   # 참조가 영원히 남아 Heap(RSS) 무한 증가 -> OOM!
```

**근본 해결 4가지 기법**:
1. **Bounded Cache (크기 제한 LRU + 만료 시간 TTL)**:
   - 무제한 `list`/`dict` 대신 최대 보관 개수를 제한(`collections.deque(maxlen=...)` 또는 `functools.lru_cache(maxsize=...)`)하고, 오래된 데이터는 자동 방출(`evict`)되도록 설계합니다.
   ```python
   from collections import deque
   # 최대 4개(100MB)까지만 유지하고 초과분은 가장 오래된 항목부터 자동 삭제
   cache_store = deque(maxlen=4)
   ```
2. **주기적 캐시 정리 (Explicit Flush / Weak Reference)**:
   - 이번 앱의 `[Healthy System Monitoring]` 모드에서 `525MB` 도달 시 `Memory Cache Flushed`로 `RSS 518.3MB → 18.2MB`를 회복한 것처럼, 임계치 도달 전 주기적으로 불필요한 객체 참조를 끊어(`clear()`, `del`, `weakref`) GC가 메모리를 회수하게 합니다.
3. **스트리밍(Generator) 처리**:
   - 대용량 파일·로그·DB 결과를 한 번에 통째로 메모리에 올리지 않고, `yield` 제너레이터로 작은 청크 단위로 읽어 처리한 뒤 즉시 버립니다.
4. **메모리 프로파일링 & Cgroups 격리**:
   - **`tracemalloc`**(Python), **`valgrind`**(C/C++), **Heap Dump/MAT**(Java)로 어느 파일·몇 번째 줄에서 힙이 커지는지 스냅샷 비교로 확정합니다.
   - 운영 환경에서는 Docker `--memory` / Kubernetes `limits.memory`로 단일 서비스의 메모리 폭발이 호스트 전체로 번지지 않게 격리합니다.

---

## 2. CPU Spike (과점유) 근본 해결 방법

### ① 원인 함수 특정 (CPU 프로파일링)
- **`py-spy`**(Python), **`perf`**(Linux)로 실행 중인 프로세스를 샘플링해 **Flame Graph(불꽃 그래프)**를 뽑으면, 어느 함수가 `%usr` CPU 시간을 독점하는지 한눈에 드러납니다.

### ② 코드 & 아키텍처 근본 해결 4가지
1. **알고리즘 시간복잡도 개선 및 ReDoS 방지**:
   - 중첩 반복문($O(N^2)$)을 해시맵 조회($O(N)$)나 정렬/이분탐색($O(N \log N)$)으로 교체합니다.
   - Cloudflare 장애처럼 최악의 정규표현식 백트래킹(ReDoS)을 일으키는 패턴을 제거하고 타임아웃이나 단순 문자열 매칭으로 대체합니다.
2. **Busy-Loop 제거 및 비동기 I/O 전환**:
   - `while True:` 안에서 쉬지 않고 조건을 검사하는 폴링(Busy-Waiting) 대신, 이벤트 기반(`epoll`, `asyncio`, `select`)으로 OS가 신호를 줄 때만 깨어나도록 바꿉니다.
   ```python
   # [Before] Busy-Waiting: 아무 일 없을 때도 CPU 코어 100% 소모
   while not queue.has_job():
       pass

   # [After] 블로킹 대기 / 비동기 I/O: 작업이 들어올 때까지 CPU 0%로 잠듦(Sleep)
   job = queue.get(block=True)
   ```
3. **배치 분할 및 Cooperative Yielding (협력적 양보)**:
   - 한 번에 100만 건을 연속 연산해 Run Queue를 막지 말고, 일정 배치 단위로 쪼개어 처리하거나 워커 풀 크기를 CPU 코어 수에 맞게 제한합니다.
4. **무거운 연산의 비동기 큐 분리 & 수평 확장 (Scale-Out)**:
   - 웹 요청을 받는 API 서버에서 무거운 CPU 작업(영상 인코딩, 대량 통계, AI 추론)을 직접 돌리지 않고 **메시지 큐(AWS SQS, Kafka, Celery)**로 넘겨 별도 워커 서버가 처리하게 분리합니다.
   - 트래픽 자체의 증가라면 **AWS Auto Scaling(ASG)**이나 **Kubernetes HPA**로 CPU 임계치(예: 70%) 초과 시 서버/파드 수를 자동으로 늘립니다.

---

## 3. Deadlock (교착상태) 근본 해결 방법

`MULTI_THREAD_ENABLE=False`는 동시성을 아예 포기하는 임시 조치입니다. 멀티스레드의 성능은 유지하면서 데드락만 원천 차단하려면 **교착상태 4대 조건(상호 배제, 점유 대기, 비선점, 순환 대기) 중 최소 1개 이상을 코드 설계로 깨뜨려야** 합니다.

### ① 방법 1 (가장 정석): Global Lock Ordering — **순환 대기(Circular Wait) 제거**
`evidence/DEADLOCK`의 원인은 `Thread-1`이 `A → B`, `Thread-2`가 `B → A` 순서로 락을 잡았기 때문입니다. 모든 스레드가 **항상 동일한 전역 순서(`Memory A → Pool B`)**로 락을 잡게 강제하면 순환 고리가 수학적으로 불가능해집니다.

```python
import threading

lock_memory_a = threading.Lock()
lock_socket_b = threading.Lock()

# [Before] 역순 락 획득 -> 상호 BLOCKED (Deadlock!)
def worker_1_bad():
    with lock_memory_a:
        with lock_socket_b:
            ...

def worker_2_bad():
    with lock_socket_b:       # B를 먼저 쥐고
        with lock_memory_a:   # A를 기다림 -> 순환 대기!
            ...

# [After] 전역 락 순서 통일 (항상 Memory A -> Socket B 순서)
def worker_1_good():
    with lock_memory_a:
        with lock_socket_b:
            ...

def worker_2_good():
    with lock_memory_a:       # 동일하게 A부터 획득 후 B 획득 -> 데드락 원천 차단!
        with lock_socket_b:
            ...
```

### ② 방법 2: `tryLock` + Timeout — **점유 대기 / 무한 대기 차단**
락 순서를 완전히 통일하기 어려운 복잡한 시스템에서는 `timeout`을 걸고, 두 번째 락 획득에 실패하면 **이미 쥔 첫 번째 락을 즉시 반납한 뒤 잠깐 쉬었다 재시도**합니다.

```python
import time, random

def worker_with_timeout(first_lock, second_lock):
    while True:
        if first_lock.acquire(timeout=0.5):
            try:
                if second_lock.acquire(timeout=0.5):
                    try:
                        # 두 자원을 모두 안전하게 확보한 작업 수행
                        return
                    finally:
                        second_lock.release()
            finally:
                # 두 번째 락 실패 시 첫 번째 락을 즉시 반납!
                first_lock.release()
        # 두 스레드가 동시에 재시도하며 충돌하지 않도록 랜덤 백오프(Jitter)
        time.sleep(random.uniform(0.05, 0.2))
```

### ③ 방법 3: 임계 구역 최소화 & 비동기 Queue 분리 — **불필요한 중첩 락 자체를 제거**
`deadlock_before_app.log`를 보면 `Worker-Thread-2`가 `[Socket_Pool_B]`를 쥔 상태에서 **"로그를 쓰기 위해(`to write logs`)"** `[Shared_Memory_A]`를 추가로 요구하다가 멈췄습니다.
- **해결**: `Socket_Pool_B` 작업을 마치고 **락을 먼저 푼 뒤** 로그를 기록하거나, 스레드 안전한 **`queue.Queue`**(또는 Lock-free 채널)에 로그 메시지만 넣고 전담 로거 스레드가 순차 처리하게 하면 중첩 락 자체가 사라집니다.

### ④ 방법 4 (운영 자동 복구): 워커 Heartbeat 기반 Liveness Probe
Deadlock은 TCP 포트(`15034`)가 `LISTEN` 상태로 남아있기 때문에 단순 포트 확인만으로는 살아있는 것처럼 속기 쉽습니다.
- **해결**: 헬스체크 엔드포인트(`/healthz`)가 단순히 `200 OK`만 돌려주지 말고 **워커 스레드가 최근 몇 초 내에 정상 루프를 돌았다는 Heartbeat 타임스탬프**를 확인해 응답하도록 만들고, Kubernetes **Liveness Probe**가 응답 실패 시 컨테이너를 자동 재시작하게 구성합니다.

---

## 참고 문서 (Related Study & Deep-Dive)
- [OOM · CPU Spike · Deadlock 3대 장애 개념 정리](./2026-12-07_1608_OOM_CPU_Spike_Deadlock_3%EB%8C%80%EC%9E%A5%EC%95%A0_%EA%B0%9C%EB%85%90%EC%A0%95%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — 장애별 발생 원리 요약
- [CPU · 메모리 · 데드락 추후 자원관리 실무 작업](./2026-12-07_1648_CPU_%EB%A9%94%EB%AA%A8%EB%A6%AC_%EB%8D%B0%EB%93%9C%EB%9D%BD_%EC%B6%94%ED%9B%84_%EC%9E%90%EC%9B%90%EA%B4%80%EB%A6%AC_%EC%8B%A4%EB%AC%B4%EC%9E%91%EC%97%85_%EC%A7%88%EB%AC%B8.md) — 운영 단계 자원 관리
- [동시·복합 장애 우선순위 결정 기준 및 대응 절차 (Runbook)](../reports/05_concurrent_incident_triage.md) — 임시 복구(Mitigate First) 후 사후 Root Fix 연결
