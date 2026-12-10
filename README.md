# B04-02: 컴퓨터가 갑자기 느려지거나 멈췄을 때 원인 찾아 고치기

리눅스 운영 환경에서 실행되는 `agent-app-leak` 프로세스의 3대 시스템 장애(**OOM Crash**, **CPU Spike**, **Deadlock**)를 리눅스 표준 관제 도구와 실행 로그만으로 진단·분석하고, 임시 조치(Workaround) 및 Before & After 검증 결과를 GitHub Issue 형태의 기술 리포트로 정리한 프로젝트입니다.

---

## 1. 최종 장애 분석 리포트 (제출 산출물)

### 필수 과제 — 시스템 장애 분석 및 이슈 리포트 (3건)
| 번호 | 장애 유형 | 핵심 원인 및 조치 요약 | 리포트 바로가기 |
| :---: | --- | --- | --- |
| **1** | **OOM Crash** | 힙(Heap) 메모리 누수(`+25MB/3s`)로 `MemoryGuard` 강제 종료 → `MEMORY_LIMIT` `100MB → 256MB` 상향 시 생존 시간 **11초 → 33초(3배)** 증가 검증 | [01_oom_crash_issue.md](./reports/01_oom_crash_issue.md) |
| **2** | **CPU Spike** | `CpuWorker` 단독 CPU 부하 상승으로 임계치 위반(`51.87%`) 및 보호 종료 → `CPU_MAX_OCCUPY` `100% → 40%` 조정 시 **자동 쿨다운 4회 반복·약 3분간 무중단 생존** 검증 | [02_cpu_spike_issue.md](./reports/02_cpu_spike_issue.md) |
| **3** | **Deadlock** | `Worker-Thread-1`(`Shared_Memory_A`) ↔ `Worker-Thread-2`(`Socket_Pool_B`) 역순 락 획득으로 무응답(`PID` 생존 + `CPU 0.0%` + `RSS 18.4MB` 고정) → `MULTI_THREAD_ENABLE=False`로 **데드락 0건** 회피 검증 | [03_deadlock_issue.md](./reports/03_deadlock_issue.md) |

### 보너스 과제 (선택) — 스케줄링 알고리즘 추론
| 항목 | 추론 결론 및 요약 | 리포트 바로가기 |
| --- | --- | --- |
| **스케줄링 역추론** | 정상 구간(`[Healthy System Monitoring]`) `[Scheduler]` 로그 2회 교차 검증 결과, `Thread-A (207ms) → Thread-B (206ms) → Thread-C (205ms)`가 선점 없이 100% 순차 완료됨 → **비선점 `FCFS (FIFO)`** 추론 및 아키텍처 적합성 분석 | [04_bonus_scheduling_analysis.md](./AI_DOC/04_bonus_scheduling_analysis.md) |

---

## 2. 실행 환경 및 준수 원칙

- **OS 환경**: OrbStack Ubuntu 24.04 (`x86_64`), 일반 사용자 계정 (`root` 미사용)
- **표준 도구 원칙**: `monitor.sh`, `ps`, `pgrep`, `top`, `htop`, `pstree`, `df`, `ss`, `kill` 등 리눅스 표준 명령어와 실행 로그만 활용
- **리버스 엔지니어링 금지**: 제공된 바이너리에 대한 디컴파일·역어셈블·문자열 추출 없이 블랙박스 관측 데이터만으로 원인 추론

---

## 3. 자동화 스크립트 사용법

```bash
# 1) 최초 1회 환경 구성 (디렉터리, /var/log/agent-app-leak 권한, secret.key, 아키텍처별 바이너리 복사)
./setup.sh

# 2) 현재 셸에 필수 환경변수 8개 로드 (반드시 source로 실행)
source ./env.sh

# 3) 별도 터미널에서 실시간 관제 시작 (PPID 기반으로 실제 자식 워커 PID 자동 추적)
./monitor.sh evidence/monitor.log 1

# 4) 애플리케이션 실행 (버퍼링 방지를 위해 PYTHONUNBUFFERED=1 권장)
PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak"
```

> **`monitor.sh` 설계 특징**: 초기 관제에서 부모 로더 프로세스만 잡히던 문제를 해결하기 위해 `pgrep -P`로 `PPID` 트리를 따라 실제 자식 워커의 `PID`, `CPU%`, `MEM%`, `RSS(MB)`, `THREADS`, `STAT`, `PORT15034`, `DISK`, `FIREWALL`을 실시간 기록합니다.

---

## 4. 저장소 구조

```text
B04-02/
├── README.md                  # 프로젝트 개요 및 리포트 목차
├── setup.sh                   # 최초 1회 환경 구성 및 아키텍처별 바이너리 복사 스크립트
├── env.sh                     # 필수 환경변수 8개 로드 스크립트 (source 실행)
├── monitor.sh                 # PPID 기반 실제 워커 자동 추적 관제 스크립트
├── reports/                   # [필수] GitHub Issue 장애 분석 리포트 3건
│   ├── 01_oom_crash_issue.md
│   ├── 02_cpu_spike_issue.md
│   └── 03_deadlock_issue.md
├── evidence/                  # 직접 수집한 케이스별 실행·관제 로그 및 스크린샷
│   ├── OOM/
│   ├── CPU/
│   └── DEADLOCK/
├── img_for_md/                # htop, watch, pstree, deadlock 관측 스크린샷
├── study/                     # 직접 정리한 Linux/OS 핵심 개념 학습 노트
├── todolist/                  # 미션 실행 체크리스트 (todolists.md)
├── tasks_log/                 # 실습 진행 로그
└── AI_DOC/                    # Q&A 학습 문서 및 보너스 리포트
```

---

## 5. 주요 학습 정리 및 심화 문서

- **직접 정리한 학습 노트 (`study/`)**:
  - [01_일반계정쓰기권한_to_su.md](./study/01_%EC%9D%BC%EB%B0%98%EA%B3%84%EC%A0%95%EC%93%B0%EA%B8%B0%EA%B6%8C%ED%95%9C_to_su.md)
  - [02_agent-app-leak만 보면 되지 왜 monitor.sh를 설정하는가.md](./study/02_agent-app-leak%EB%A7%8C%20%EB%B3%B4%EB%A9%B4%20%EB%90%98%EC%A7%80%20%EC%99%9C%20monitor.sh%EB%A5%BC%20%EC%84%A4%EC%A0%95%ED%95%98%EB%8A%94%EA%B0%80.md)
  - [03_ps_및_pstree_htop.md](./study/03_ps_%EB%B0%8F_pstree_htop.md)
  - [04_3_이후_문서_htop부터.md](./study/04_3_%EC%9D%B4%ED%9B%84_%EB%AC%B8%EC%84%9C_htop%EB%B6%80%ED%84%B0.md)
- **심화 정리 문서 (`AI_DOC/`)**:
  - [OOM · CPU Spike · Deadlock 근본 해결 방법(Root Fix) 상세 가이드](./AI_DOC/2026-12-07_2004_OOM_CPU_Deadlock_%EA%B7%BC%EB%B3%B8%ED%95%B4%EA%B2%B0%EB%B0%A9%EB%B2%95_%EC%83%81%EC%84%B8%EC%84%A4%EB%AA%85_%EC%A7%88%EB%AC%B8.md)
  - [보너스 과제: 스케줄링 알고리즘 추론 완전정복 가이드](./AI_DOC/2026-12-07_2015_%EB%B3%B4%EB%84%88%EC%8A%A4%EA%B3%BC%EC%A0%9C_%EC%8A%A4%EC%BC%80%EC%A4%84%EB%A7%81_%EC%95%8C%EA%B3%A0%EB%A6%AC%EC%A6%98_%EC%B6%94%EB%A1%A0_%EC%99%84%EC%A0%84%EC%A0%95%EB%B3%B5_%EA%B0%80%EC%9D%B4%EB%93%9C_%EC%A7%88%EB%AC%B8.md)
