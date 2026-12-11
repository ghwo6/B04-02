# Swap · 페이지 폴트(Page Fault) · OOM Killer 쉽게 이해하기

- **질문 일시**: 2026-12-07 21:57
- **질문 내용**: 메모리 누수가 시스템 전체 성능 저하로 번질 때 나오는 **Swap, 페이지 폴트, OOM Killer**가 각각 무슨 뜻인지 설명해 달라

---

## 한눈에 보는 연쇄 도미노 (책상 = RAM, 창고 = 디스크)

```text
특정 프로세스의 Heap 메모리 누수
   ↓
물리 RAM(책상) 고갈
   ↓
1) Swap 폭증 (책상이 좁아져 창고/디스크로 서류를 계속 옮김)
   ↓
2) Major Page Fault 급증 (필요한 서류가 책상에 없어 매번 창고까지 갔다 옴 → 전체 극심한 느려짐)
   ↓
3) OOM Killer 발동 (창고까지 꽉 차면 커널이 전체를 살리기 위해 범인 프로세스를 SIGKILL로 강제 종료)
```

---

## 1. Swap (스왑)
- **뜻**: 물리 메모리(**RAM**)가 부족해질 때, OS가 당장 쓰지 않는 메모리 조각(페이지)을 **디스크(SSD/HDD)의 스왑 영역**으로 잠시 옮겨두고(`Swap-out`), 다시 필요할 때 RAM으로 불러오는(`Swap-in`) 메커니즘입니다.
- **왜 시스템이 느려지는가?**:
  - 디스크는 RAM보다 **수백~수만 배 느립니다.**
  - 누수 프로세스 하나가 RAM을 다 차지해 버리면, 멀쩡한 다른 프로세스들까지 자기 데이터가 디스크로 쫓겨나고 다시 불러오기를 무한 반복하는 **스래싱(Thrashing)** 상태에 빠져 서버 전체가 거북이처럼 느려집니다.

---

## 2. 페이지 폴트 (Page Fault)
- **뜻**: 리눅스 OS는 메모리를 **페이지(Page, 보통 4KB)** 단위로 나눠 관리합니다. 프로세스가 특정 메모리 주소를 읽으려 했는데 **현재 물리 RAM에 매핑되어 있지 않을 때 발생하는 CPU 예외(인터럽트)**를 페이지 폴트라고 합니다.
- **2가지 종류**:
  - **Minor Page Fault (가벼움)**: 디스크 접근 없이 RAM에 이미 있거나 새로 빈 페이지를 매핑만 하면 끝나는 정상적이고 빠른 폴트.
  - **Major Page Fault (치명적)**: RAM에 데이터가 없어서 **느린 디스크(Swap)에서 직접 읽어와야 하는 폴트**. 메모리 부족 시 Major Page Fault가 폭주하면 CPU가 실제 연산 대신 디스크 I/O 대기(`wa`)만 하느라 시스템 전체 응답이 멈춘 것처럼 보입니다.

---

## 3. OOM Killer (Out Of Memory Killer)
- **뜻**: RAM과 Swap이 모두 바닥나서 **OS 커널 전체가 멈춰버릴(Kernel Panic) 직전**이 되면, 리눅스 커널이 시스템 전체를 살리기 위해 **메모리를 가장 많이 소비하는 프로세스(`oom_score`가 가장 높은 프로세스)를 골라 `SIGKILL(9)`로 즉시 강제 종료**시켜 메모리를 확보하는 최후의 방어선입니다.
- **B04-02 미션과의 연결**:
  - 이번 미션의 **`MemoryGuard`**는 OS 커널의 OOM Killer가 개입해 시스템 전체가 출렁이기 전에, 애플리케이션 스스로 `MEMORY_LIMIT`을 감시하다 자가 종료하는 보호 기제입니다.
  - Docker/Kubernetes에서 메모리 제한을 넘겨 컨테이너가 죽었을 때 뜨는 **`OOMKilled (Exit Code 137 = 128 + 9)`**이 바로 커널 OOM Killer가 `SIGKILL(9)`를 보낸 결과입니다.

---

## 참고 문서 (Related Study & Deep-Dive)
- [CPU 캐시 vs 물리 RAM, Swap(페이징), Cache Hit/Miss vs Page Hit/Fault 정리](./2026-12-11_2102_CPU%EC%BA%90%EC%8B%9C_%EB%AC%BC%EB%A6%ACRAM_Swap_PageHit_PageFault_%ED%8E%98%EC%9D%B4%EC%A7%95_%EA%B0%9C%EB%85%90%EC%A0%95%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — 메모리 계층 및 페이징 심화
- [CPU 내부 핵심 동작 정리: CPU 캐시, 문맥 교환, CAS](./2026-12-11_2104_CPU_%EC%BA%90%EC%8B%9C_%EC%BB%A8%ED%85%8D%EC%8A%A4%ED%8A%B8%EC%8A%A4%EC%9C%84%EC%B9%AD_CAS_%EB%8F%99%EC%9E%91%EC%9B%90%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — CPU 캐시 Eviction과 Swap 구분
- [Exit Code 137과 128 비트 시그널 종료 원리](./2026-12-07_2202_Exit_Code_137%EA%B3%BC_128_%EB%B9%84%ED%8A%B8_%EC%8B%9C%EA%B7%B8%EB%84%90_%EC%A2%85%EB%A3%8C%EC%9B%90%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — OOM Killer `SIGKILL(9)` 종료 코드
- [OOM Crash 장애 분석 리포트](../reports/01_oom_crash_issue.md) — 실제 `MemoryGuard` 관측 리포트
