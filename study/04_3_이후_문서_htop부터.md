# 관제를 위해 monitor.sh를 사용했지만 우리가 손수 ps 또는 pstree 와 htop을 사용하는방법을 알아보았다.

### htop와 pstree 설치하는 방법

```bash
sudo apt update
sudo apt install -y psmisc htop
```

# htop

![htop](../img_for_md/htop_1_before_start.png)
htop는 윈도우의 작업 관리자 처럼 실시간으로 자원을 할당량을 표시해주었다.

### 프로그램이 실행중일떄는 다음과 같이 확인이 가능하다.
#### MEMORY=256인상태에서 heap이 증가하는 내용을 확인해보았다.

- 실행된지 얼마 안되서 메모리가 낮은 상황을 스크린샷으로 남겨보았다.
![htop_memory추적_1](../img_for_md/htop_2_memory_low.png)

- 종료되기 전에 메모리가 높은 상황을 스크린샷으로 남겨보았다.
![htop_memory추적_2](../img_for_md/htop_3_memory_high.png)

#### filter를 이용해서 내가 원하는 프로그램만 띄울수도 있다.

- f4를 클릭하면 입력창이 나오는데 거기에 우리의 프로그램인 agent-app-leak을 입력하고 enter를 입력하니 다음과 같이 나왔다.

![htop_memory추적_filter사용함](../img_for_md/htop_4_with_filter.png)

- 쓰레드의 관계를 볼수 있는 기능도 있어서 사용해보았다. (사용하려면 (대문자)H를 누르면 됩니다.)
![htop_memory_추적_thread확인](../img_for_md/htop_5_with_H_with_thread_tree.png)
- 다음은 비교를 위해서 해당 기능을 끄고 한번 기록하였다.
![htop_memory_추적_thread해제](../img_for_md/htop_6_with_no_H.png)

- AI와 질문하다가 프로세스 관계를 확인할수도 있다고 들어 확인해보았다. (f5 Tree)
![htop_memory_추적_프로세스_트리](../img_for_md/htop_7_with_tree_view(f5).png)


# 이왕 써본김에 pgrep로 pstree한내용과 pstree로 실시간으로 모니터링 한 내용을 겹쳐서 확인해 보았다.
- pstree는 다른 프로세스까지 출력하기 때문에 pgrep를 먼저 사용해서 pstree로 인자형태로 넘겨주었습니다.
- 해당 명령어는 `pgrep -o -u $USER -f agent-app-leak | xargs -r pstree -p -t -c`를 사용했습니다.

![pstree](../img_for_md/with_htop_and_pgrep_pstree_2_pgrep_|_pstree.png)

- 다음은 htop입니다.

![htop](../img_for_md/with_htop_and_pgrep_pstree_1_htop.png)

#### 중간 트러블 슈팅
```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pgrep -o -f agent-app-leak | xargs -r pstree -p -t -c
agent-app-leak(116972)───agent-app-leak(116973)
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pgrep -f agent-app-leak | xargs -r pstree -p -t -c
Usage: pstree [-acglpsStTuZ] [ -h | -H PID ] [ -n | -N type ]
              [ -A | -G | -U ] [ PID | USER ]
   or: pstree -V

Display a tree of processes.

  -a, --arguments     show command line arguments
  -A, --ascii         use ASCII line drawing characters
  -c, --compact-not   don't compact identical subtrees
  -C, --color=TYPE    color process by attribute
                      (age)
  -g, --show-pgids    show process group ids; implies -c
  -G, --vt100         use VT100 line drawing characters
  -h, --highlight-all highlight current process and its ancestors
  -H PID, --highlight-pid=PID
                      highlight this process and its ancestors
  -l, --long          don't truncate long lines
  -n, --numeric-sort  sort output by PID
  -N TYPE, --ns-sort=TYPE
                      sort output by this namespace type
                              (cgroup, ipc, mnt, net, pid, time, user, uts)
  -p, --show-pids     show PIDs; implies -c
  -s, --show-parents  show parents of the selected process
  -S, --ns-changes    show namespace transitions
  -t, --thread-names  show full thread names
  -T, --hide-threads  hide threads, show only processes
  -u, --uid-changes   show uid transitions
  -U, --unicode       use UTF-8 (Unicode) line drawing characters
  -V, --version       display version information
  -Z, --security-context
                      show security attributes

  PID    start at this PID; default is 1 (init)
  USER   show only trees rooted at processes of this user

ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ 
```
- pstree는 하나의 인자만 받는걸로 확인된다.
- pgrep에서 -o 옵션을 사용하여서 pstree로 넘겨주길래 필요없겠다 싶어서 지워보니까 pstree에서 pipe명령어로 받고나서 오류가 나서 설명서를 띄우고 있다.


- 다음은 오류를 낸 주범으로 pgrep를 사용하여 agent-app-leak을 검색하니 pid를 2개를 띄운다.
agent-app-leak이 실행되면 자식 프로세스를 실행하기 떄문이다.

```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pgrep -f agent-app-leak

# 119057
# 119065
```

- 다음은 오류를 내지 않게 수정된 명령어로 하나의 pid만 띄운다(가장 실행된 pid를 띄운다.)(-o 옵션은 oldest라는 내용이다.)

```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pgrep -o -f agent-app-leak

# 119057
```

- 만약에 의도대로 xargs로 2개의 인자값을 넘겨주고 싶다면 

```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pgrep -f agent-app-leak | xargs -r -n 1 pstree -p -t -c
# agent-app-leak(122906)───agent-app-leak(122907)
# agent-app-leak(122907)
```

와 같이 입력하면 된다.

- 하지만 윗줄로만 봐도 알수 있는 내용이고(오래된 pid로 검색)

- 다음과 같이 가장 새로운 pid로 검색해보면 나오는 내용과 같다.

```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pgrep -n -f agent-app-leak | xargs -r pstree -p -t -c
# agent-app-leak(122907)
```

cf) xargs는 x개의 input을 넘기는 명령어가 아니라 `eXtension ARGumentS`라고 한다.

- 여러개의 input처럼 작용하려면 pgrep -f agent-app-leak | xargs -r -n 1 pstree -p -t -c 처럼 입력하면 한개씩 넣어준다고 한다.

예를 들어 pgrep -f agent-app-leak를 실행했더니
113926
113927
가 나왔을때

xargs -r -n 1 pstree -p -t -c
에서
```bash
pstree -p -t -c 113926
pstree -p -t -c 113927
```
를 실행한다.

```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pgrep -o -f agent-app-leak | xargs -r pstree -p -t -c
# agent-app-leak(113926)───agent-app-leak(113927)
# agent-app-leak(113927)
```
와 같은 결과가 나오고
pgrep -o -f agent-app-leak | xargs -r -n 1 pstree -p -t -c
로 실행 하여 하나의 인자만 넣어주게 된다면

```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pgrep -o -f agent-app-leak | xargs -r -n 1 pstree -p -t -c
# agent-app-leak(113926)───agent-app-leak(113927)
```

로 