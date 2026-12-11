# CPU 캐시 vs 물리 RAM, Swap(페이징), Cache Hit/Miss vs Page Hit/Fault 정리

- **질문 일시**: 2026-12-11 21:02
- **질문 내용**: 프로세스의 Heap은 CPU 캐시가 아니라 물리 RAM을 보는지, Swap은 물리 보조기억장치(디스크)에 기록하는지, CPU 캐시 교체도 Swap이라 부르는지, `Page Hit`와 `Swap-out / Swap-in (스왑, 페이징)`의 정확한 의미는 무엇인지 정리해 달라.

---

## 답변

## 1. 메모리 계층 구조 한눈에 보기 (Heap은 어디에 살까?)

```text
[CPU 코어]
   ↕  (수 ns · 수 KB ~ 수십 MB · CPU 하드웨어 자동 관리)
[CPU 캐시 (L1 → L2 → L3)]   ← "손에 든 포스트잇" (RAM 데이터의 초고속 임시 복사본)
   ↕  (수십 ns · 수 GB ~ 수십 GB · OS 커널이 4KB 페이지 단위로 관리)
[물리 RAM (RSS)]            ← "책상 전체" (프로세스 Heap/Stack의 실제 원본 집!)
   ↕  (수만~수백만 ns · 수백 GB · OS Swap 관리)
[디스크 / Swap]             ← "멀리 있는 창고" (RAM이 부족할 때 밀려나는 보조기억장치)
```

- **프로세스의 Heap은 CPU 캐시와 물리 RAM 둘 다 거치지만 역할이 다릅니다.**
  1. **할당·보관 (용량 / OOM의 영역)**: 앱이 Heap에 메모리를 할당하면 OS가 **물리 RAM**에 4KB 페이지 자리를 배정합니다(`RSS` 증가).
  2. **읽기·쓰기 (속도 / 성능의 영역)**: CPU가 그 Heap 주소에 접근할 때는 **항상 CPU 캐시(L1→L2→L3)를 먼저 확인**하고, 없으면 물리 RAM에서 64바이트(캐시 라인) 단위로 복사해 와서 빠르게 연산합니다.
- **왜 OOM 분석에서는 CPU 캐시가 아니라 물리 RAM과 Swap을 볼까요?**
  - CPU 캐시는 "임시 복사본"이므로 꽉 차면 오래된 복사본을 RAM으로 내려보내고(Write-back/Eviction) 덮어쓰면 끝납니다(**속도만 조금 느려질 뿐 OOM이 나지 않음**).
  - 반면 **물리 RAM + Swap**은 Heap의 **원본 데이터**를 보관해야 하는 공간이라, 이 공간이 고갈되면 Swap 스래싱 → Major Page Fault 폭증 → **OOM Killer(`SIGKILL`)**로 프로세스가 강제 종료됩니다.

---

## 2. Swap은 물리 보조기억장치(디스크)에 쓰는 것인가?

**네, 정확히 맞습니다.** Swap은 SSD나 HDD 같은 **물리 보조기억장치(디스크)의 일부 공간을 RAM 대용으로 빌려 데이터를 기록해 두는 기능**입니다.

- **생성 방식 (리눅스 기준)**:
  - **Swap 파일 (`/swapfile`)**: 일반 파일시스템 위에 큰 파일 하나를 만들어 Swap으로 사용 *(최근 Ubuntu 기본 방식)*
  - **Swap 파티션**: 디스크 자체를 분할해 Swap 전용 구역으로 할당
- **확인 명령어**: `free -h` 또는 `swapon --show`
- **치명적으로 느려지는 이유**: 아무리 빠른 NVMe SSD라도 물리 RAM보다 **수백~수천 배 느리기 때문에**, RAM과 디스크 사이에 페이지 이동이 계속 반복되는 **스래싱(Thrashing)**이 발생하면 시스템 전체가 멈춘 것처럼 느려집니다.

---

## 3. 계층별 용어 비교: `Cache Hit/Miss` vs `Page Hit/Fault`

**"Hit = 적중(찾는 게 거기에 있음)", "Miss / Fault = 빗나감(거기에 없어 아래 계층에서 가져와야 함)"**으로 구분하면 헷갈리지 않습니다.

| 구분 | 이동 구간 | 관리자 | 데이터가 있을 때 | 데이터가 없을 때 | 꽉 찼을 때 교체 용어 |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **CPU 캐시 계층** | **CPU 캐시(L1~L3) ↔ 물리 RAM** | CPU 하드웨어 | **Cache Hit** *(캐시 적중)* | **Cache Miss** *(RAM에서 복사)* | **Cache Eviction / Replacement** *(교체·축출 — Swap이라 부르지 않음)* |
| **OS 가상메모리 계층** | **물리 RAM ↔ 디스크(Swap)** | OS 커널 | **Page Hit** *(물리 RAM에 이미 있음)* | **Page Fault** *(디스크에서 가져오면 Major Page Fault)* | **Swap-out / Swap-in** *(스왑, 페이징)* |

- **자주 헷갈리는 포인트 정리**:
  - *"RAM에 없어서 보조기억장치(디스크)에 있는 내용을 찾는 상황"*은 `Page Hit`가 아니라 **`Page Fault` (특히 `Major Page Fault`)**입니다!
  - **`Page Hit`**는 찾는 4KB 페이지가 **물리 RAM에 이미 올라와 있어** 디스크에 갈 필요 없이 바로 읽는 정상·고속 상태입니다.

---

## 4. `Swap-out / Swap-in (스왑, 페이징)` 상세 설명

OS는 메모리를 통째로 다루지 않고 **4KB 크기의 조각("페이지, Page")** 단위로 쪼개어 관리합니다.

- **`Swap-out` (= Page-out)**: 물리 RAM이 부족해질 때, 당장 안 쓰는 4KB 페이지들을 **물리 RAM → 디스크(Swap)로 내보내 저장(Write)**하고 RAM 공간을 확보하는 동작
- **`Swap-in` (= Page-in)**: 프로세스가 그 데이터를 다시 요구해 **`Major Page Fault`**가 발생했을 때, **디스크(Swap) → 물리 RAM으로 다시 읽어들이는(Read)** 동작

> **참고 (Swapping vs Paging)**: 원래 OS 교과서에서는 프로세스 전체를 디스크로 통째로 내보내는 것을 *Swapping*, 4KB 페이지 단위로 옮기는 것을 *Paging*이라 구분하지만, 현대 리눅스에서는 대부분 4KB 페이지 단위로 Swap 영역을 오가기 때문에 실무에서는 `Swap-out / Swap-in`과 `Paging`을 거의 같은 의미로 함께 부릅니다.

---

## 5. CPU에서 비슷한 용어가 나오는 경우 (구분용)
- **Context Switching (문맥 교환)**: CPU가 A 스레드에서 B 스레드로 실행 대상을 바꿀 때 레지스터 상태를 교체하는 것 *(Swap이 아님)*
- **CAS (`Compare-And-Swap`)**: 멀티스레드 락(`futex`) 구현 시 CPU가 값을 비교해 맞바꾸는 원자적 명령어 *(디스크 Swap이 아니라 단순히 "두 값을 맞바꾼다"는 뜻)*

---

## 참고 문서 (Related Study & Deep-Dive)
- [CPU 내부 핵심 동작 정리: CPU 캐시(L1/L2/L3), 문맥 교환(Context Switching), CAS](./2026-12-11_2104_CPU_%EC%BA%90%EC%8B%9C_%EC%BB%A8%ED%85%8D%EC%8A%A4%ED%8A%B8%EC%8A%A4%EC%9C%84%EC%B9%AD_CAS_%EB%8F%99%EC%9E%91%EC%9B%90%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — CPU 캐시 라인, 문맥 교환 캐시 오염, CAS ↔ `futex` 연결 상세
- [Swap · 페이지 폴트 · OOM Killer 개념 정리](./2026-12-07_2157_Swap_%ED%8E%98%EC%9D%B4%EC%A7%80%ED%8F%B4%ED%8A%B8_OOM_Killer_%EA%B0%9C%EB%85%90%EC%A0%95%EB%A6%AC_%EC%A7%88%EB%AC%B8.md) — Swap 스래싱 및 OOM Killer 발동 흐름
