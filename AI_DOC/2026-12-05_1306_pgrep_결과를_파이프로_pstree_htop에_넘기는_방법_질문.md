# `pgrep` 결과를 파이프(`|`)로 `pstree` / `htop`에 한 줄로 넘기는 방법

- **질문 일시**: 2026-12-05 13:06
- **질문 내용**: agent-app-leak을 pgrep 로 확인한 데이터를 바로 pstree 나 htop로 보내는 명령을 한줄로 입력할수 있니? 파이프명령어를 통해서 말이야

---

## 답변

네, 한 줄로 입력할 수 있습니다!  
다만 **단순 파이프(`|`)만으로는 동작하지 않으며**, 파이프 뒤에 **`xargs`**를 붙이거나 **명령어 치환(`$(...)`)**을 사용해야 합니다.

---

## 1. 왜 단순 파이프(`|`)만 쓰면 안 될까? (리눅스 셸 원리)

```bash
# ❌ 의도대로 동작하지 않는 예시
pgrep -f agent-app-leak | pstree -p
```

- **파이프(`A | B`)의 원리**: 앞 명령어(`A`)의 **표준 출력(stdout)**을 뒷 명령어(`B`)의 **표준 입력(stdin)**으로 연결합니다.
- **문제점**: `pstree`와 `htop`은 PID를 **표준 입력(stdin)**으로 읽지 않고, **명령줄 인자(argument)**로만 받습니다. (예: `pstree -p 12345`, `htop -p 12345,12346`)
- 따라서 `pgrep`의 출력을 `pstree`나 `htop`의 **인자 자리**로 옮겨 주는 중간 다리가 필요합니다. 그 역할을 하는 것이 **`xargs`** 또는 **`$(...)`**입니다.

---

## 2. 방법 ①: 파이프(`|`) + `xargs` 사용하기

`xargs`는 파이프로 들어온 **표준 입력(stdin)**을 **명령줄 인자(argument)**로 변환해서 뒷 명령어에 전달해 줍니다.

### 1) `pgrep` → `pstree` (한 줄)
```bash
∂
```
- **`-o`** (`pgrep`): 조건에 맞는 프로세스가 여러 개(부모+자식)일 때 **가장 오래된(보통 부모) PID 1개**만 출력합니다. (`pstree`는 한 번에 PID 1개만 인자로 받기 때문에 중요!)
- **`-r`** (`xargs`, 리눅스 GNU 기준): `pgrep` 결과가 없을 때(프로세스가 안 떠 있을 때) `pstree`를 빈 인자로 실행하지 않도록 방지합니다.
- 만약 검색된 **모든 PID**에 대해 각각 트리를 출력하고 싶다면 `-o`를 빼고 `xargs -r -n 1`을 씁니다:
  ```bash
  pgrep -u $USER -f agent-app-leak | xargs -r -n 1 pstree -p -t -c
  ```

### 2) `pgrep` → `htop` (한 줄, 주의사항 있음!)
```bash
pgrep -d, -u $USER -f agent-app-leak | xargs -r -o -I {} htop -t -p {}
```
- **`-d,`** (`pgrep`): 여러 PID를 줄바꿈 대신 쉼표(`,`)로 이어 붙여 `htop -p` 형식(`1234,1235`)에 맞춥니다.
- **`-o`** (`xargs`, `--open-tty`): **매우 중요!** `htop`은 키보드 입력을 받는 대화형(TUI) 프로그램입니다. 파이프(`|`)를 쓰면 표준 입력이 파이프에 묶여 키보드가 먹통이 되거나 화면이 깨지는데, `-o` 옵션이 표준 입력을 다시 터미널(`/dev/tty`)로 연결해 줍니다.
- **`-I {}`**: 앞의 결과를 `{}` 자리에 정확히 끼워 넣습니다.

---

## 3. 방법 ②: 명령어 치환 `$(...)` 사용하기 (실무 추천)

특히 **`htop` 같은 대화형(TUI) 프로그램**은 파이프(`|`)와 `xargs`로 터미널 입력(stdin)을 건드리는 것보다, **명령어 치환 `$(...)`**을 쓰는 것이 훨씬 간결하고 안전합니다.

### 1) `pgrep` → `pstree`
```bash
pstree -p -t -c $(pgrep -o -u $USER -f agent-app-leak)
```

### 2) `pgrep` → `htop`
```bash
htop -t -p $(pgrep -d, -u $USER -f agent-app-leak)
```
- 셸이 먼저 `$(...)` 안의 `pgrep`을 실행해 그 결과(PID)를 텍스트로 치환한 뒤, `pstree`나 `htop`을 실행합니다.
- 표준 입력(stdin)이 그대로 키보드 터미널에 연결되어 있으므로 `htop` 안에서 `H`(스레드 표시), `F5`(트리), `q`(종료) 등의 단축키가 완벽하게 동작합니다.

---

## 4. 비교 요약 및 실전 팁

| 방식 | `pstree` 한 줄 명령어 | `htop` 한 줄 명령어 | 특징 |
| :--- | :--- | :--- | :--- |
| **파이프 + `xargs`** | `pgrep -o -u $USER -f agent-app-leak \| xargs -r pstree -p -t -c` | `pgrep -d, -u $USER -f agent-app-leak \| xargs -r -o -I {} htop -t -p {}` | 파이프 흐름 그대로 작성 가능 (`htop`은 `-o` 필수) |
| **명령어 치환 `$(...)`** | `pstree -p -t -c $(pgrep -o -u $USER -f agent-app-leak)` | `htop -t -p $(pgrep -d, -u $USER -f agent-app-leak)` | **가장 짧고 안전** (특히 `htop`에 강력 추천) |

> **팁**: 실제 실행 중인 바이너리 이름이 `agent-app-leak`인지 `agent-leak-app`인지에 따라 `-f` 뒤의 검색 패턴만 실제 이름에 맞게 넣어 주시면 됩니다. (예: `-f agent-leak-app` 또는 둘 다 걸리게 `-f agent`)
