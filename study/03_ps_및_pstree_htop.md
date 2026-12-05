# 관제를 위해 monitor.sh를 사용했지만 우리가 손수 ps 또는 pstree 와 htop을 사용하는방법을 알아보았다.

## 먼저 ps를 사용해서 검색 해보았다.



```bash
USER         PID %CPU %MEM    VSZ   RSS TTY      STAT START   TIME COMMAND
```
```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.5  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.4  0.8 156700 146400 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.4  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.4  1.0 182304 172004 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.4  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.0 182304 172004 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.0 182304 172004 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.4  1.2 207908 197608 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.4  1.2 207908 197608 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.2 207908 197608 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.2 207908 197608 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.2 207908 197608 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.2  1.2 207908 197608 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.4  1.3 233512 223212 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.3 233512 223212 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.3 233512 223212 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.3 233512 223212 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.3 233512 223212 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.3  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.2  1.3 233512 223212 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.5 259116 248816 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.5 259116 248816 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.5 259116 248816 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.5 259116 248816 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.2  1.5 259116 248816 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.2  1.5 284720 253040 pts/1   RN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.6 284720 274420 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.6 284720 274420 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.3  1.6 284720 274420 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.2  1.6 284720 274420 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo613+   40850  0.2  0.0   2908  2192 pts/1    S+   14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo613+   40851  1.2  1.6 284720 274420 pts/1   SN+  14:04   0:00 /home/ghwo61351/bin/agent-app-leak
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ ps aux -u $USER | grep agent-app-leak | grep -v grep
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$
```
### 해당 내용을 보기위해서는 watch를 쓰면 편할것같다.

- 해당 내용은 수동으로 enter를 쳐서 `ps aux | grep agent-app-leak | grep -v grep`을 시도하는것이 불편하여 알아본 내용이다.

#### `watch` 명령어를 사용하면 주기적으로 실시간 갱신을 사용할수 있다.

- `watch`는 지정한 명령어를 일정 시간 간격으로 반복 실행해 전체 화면을 깔끔하게 갱신해 준다.


-------------------
예시)
```bash
# 1초마다(-n 1) 변경된 부분을 강조(-d)하며 프로세스·스레드 트리 실시간 확인
watch -n 1 -d "pstree -p -t -c <PID>"
```
-------------------

```bash
# 1초마다(-n 1) 변경된 부분을 강조(-d)하며 프로세스·스레드 트리 실시간 확인
watch -n 1 -d "ps aux -u $USER | grep agent-app-leak | grep -v grep"
```
#### watch를 사용하여 출력한 내용

- 메모리가 증가하는 내용을 모니터링 하였다.
- MAX_MEMORY=256

![watch1](../img_for_md/watch_1_memory_low.png)

![watch2](../img_for_md/watch_2_memory_high.png)


## pstree또는 htop를 사용해보았다.

### htop와 pstree 설치하는 방법

```bash
sudo apt update
sudo apt install -y psmisc htop
```

### pstree

#### agent-app-leak 실행 전
```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pstree
systemd─┬─agetty
        ├─cron
        ├─dbus-daemon
        ├─orbstack-agent:─┬─3*[bash]
        │                 ├─bash───bash───sleep
        │                 ├─bash───pstree
        │                 └─8*[{orbstack-agent:}]
        ├─rsyslogd───3*[{rsyslogd}]
        ├─systemd───(sd-pam)
        ├─systemd-journal
        ├─systemd-logind
        ├─systemd-network
        └─systemd-udevd
```

#### agent-app-leak 실행 후

```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pstree
systemd─┬─agetty
        ├─cron
        ├─dbus-daemon
        ├─orbstack-agent:─┬─2*[bash]
        │                 ├─bash───agent-app-leak───agent-app-leak
        │                 ├─bash───bash───sleep
        │                 ├─bash───pstree
        │                 └─8*[{orbstack-agent:}]
        ├─rsyslogd───3*[{rsyslogd}]
        ├─systemd───(sd-pam)
        ├─systemd-journal
        ├─systemd-logind
        ├─systemd-network
        └─systemd-udevd
```

#### agent-app-leak 종료
```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pstree
systemd─┬─agetty
        ├─cron
        ├─dbus-daemon
        ├─orbstack-agent:─┬─3*[bash]
        │                 ├─bash───bash───sleep
        │                 ├─bash───pstree
        │                 └─8*[{orbstack-agent:}]
        ├─rsyslogd───3*[{rsyslogd}]
        ├─systemd───(sd-pam)
        ├─systemd-journal
        ├─systemd-logind
        ├─systemd-network
        └─systemd-udevd
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ 
```

#### p 옵션도 사용하여 보았다. (프로세스 번호도 같이 찍힌다.)
```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pstree -p
systemd(1)─┬─agetty(237)
           ├─cron(224)
           ├─dbus-daemon(225)
           ├─orbstack-agent:(47)─┬─bash(373)
           │                     ├─bash(381)
           │                     ├─bash(410)
           │                     ├─bash(652)───bash(2025)───sleep(63556)
           │                     ├─bash(40826)───pstree(63557)
           │                     ├─{orbstack-agent:}(49)
           │                     ├─{orbstack-agent:}(50)
           │                     ├─{orbstack-agent:}(51)
           │                     ├─{orbstack-agent:}(52)
           │                     ├─{orbstack-agent:}(59)
           │                     ├─{orbstack-agent:}(60)
           │                     ├─{orbstack-agent:}(62)
           │                     └─{orbstack-agent:}(63)
           ├─rsyslogd(252)─┬─{rsyslogd}(294)
           │               ├─{rsyslogd}(295)
           │               └─{rsyslogd}(297)
           ├─systemd(273)───(sd-pam)(284)
           ├─systemd-journal(124)
           ├─systemd-logind(229)
           ├─systemd-network(182)
           └─systemd-udevd(170)

```
- pstree_agent-app-leak_실행전
![pstree_agent-app-leak_실행전](../img_for_md/pstree_3_before_start_with_option_p.png)

- pstree_agent-app-leak_실행중
```bash
ghwo61351@agent-server:/Users/ghwo61351/tasks_ghwo6/B04-02$ pstree -p
systemd(1)─┬─agetty(237)
           ├─cron(224)
           ├─dbus-daemon(225)
           ├─orbstack-agent:(47)─┬─bash(373)
           │                     ├─bash(381)───agent-app-leak(63592)───agent-app-leak(63593)
           │                     ├─bash(410)
           │                     ├─bash(652)───bash(2025)───sleep(63641)
           │                     ├─bash(40826)───pstree(63642)
           │                     ├─{orbstack-agent:}(49)
           │                     ├─{orbstack-agent:}(50)
           │                     ├─{orbstack-agent:}(51)
           │                     ├─{orbstack-agent:}(52)
           │                     ├─{orbstack-agent:}(59)
           │                     ├─{orbstack-agent:}(60)
           │                     ├─{orbstack-agent:}(62)
           │                     └─{orbstack-agent:}(63)
           ├─rsyslogd(252)─┬─{rsyslogd}(294)
           │               ├─{rsyslogd}(295)
           │               └─{rsyslogd}(297)
           ├─systemd(273)───(sd-pam)(284)
           ├─systemd-journal(124)
           ├─systemd-logind(229)
           ├─systemd-network(182)
           └─systemd-udevd(170)
```
![pstree_agent-app-leak_실행중](../img_for_md/pstree_4_starting_with_option_p.png)

#### pgrep와 같이 사용하기

- pgrep로 원하는 프로세스를 찾아낼수있어 같이 사용하면 편하다.



# htop는 문서가 길어져 다음 문서에서 작성하였다.