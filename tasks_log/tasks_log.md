### orbstack에서 linux를 선택하여 이름을 agent-server-leak으로 설정한후 22.04로 세팅하여 vm을 생성한다.

### (임시) gui환경으로 생성한 vm환경을 클릭하여 (agent-server) terminal환경으로 접속한다.

### vm생성이 완료된것을 확인하고 다음 작업을 진행한다. (스핀되는 도형이 ㅁ 정지 표시로 바뀌면 완료된것)

### orbstack -m agent-server-leak하여 terminal에서 생성된 linux vm으로 들어간다.

### cd 명령어를 이용해 /User/~~하여 B04-02로 이동한다.

### 디렉터리 구조 생성

```bash
export AGENT_HOME=/home/ghwo61351

mkdir -p $AGENT_HOME/upload_files
mkdir -p $AGENT_HOME/api_keys


ls $AGENT_HOME/

## 앞서 만든 두개의 폴더를 확인한다.
# api_keys  upload_files

```


### 로그를 쓸수 있도록 root권한으로 /var/log/agent-app 생성
### 권한 부여
```bash

sudo mkdir -p /var/log/agent-app-leak
ls -al /var/log/ | grep agent-app-leak

sudo chown -R ghwo61351:ghwo61351 /var/log/agent-app-leak

# drwxr-xr-x  1 root   root                 0 Dec  1 16:48 agent-app-leak

```


```bash

touch /var/log/agent-app-leak/test.txt

ls /var/log/agent-app-leak | grep test.txt



rm /var/log/agent-app-leak/test.txt

export AGENT_LOG_DIR=/var/log/agent-app-leak/

```



### api키를 만듭니다.

```bash
echo "agent_api_key_test" | tee $AGENT_HOME/api_keys/secret.key > /dev/null

# 파일이 잘 만들어 졌는지 확인함

ls -l $AGENT_HOME/api_keys/secret.key
echo $AGENT_HOME/api_keys/secret.key
cat $AGENT_HOME/api_keys/secret.key

# -rw-r--r-- 1 ghwo61351 ghwo61351 19 Nov 30 22:52 /home/ghwo61351/api_keys/secret.key
# /home/ghwo61351//api_keys/secret.key
# agent_api_key_test

```



### 앱 구동을 위한 변수 5개 등록

```bash
export AGENT_PORT=15034
export AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
export AGENT_KEY_PATH=$AGENT_HOME/api_keys/

# PDF는 AGENT_KEY_PATH를 키 파일 경로(.../t_secret.key)로 안내하지만,
# 제공된 앱은 이 디렉터리 안에서 secret.key를 찾기 때문에 디렉터리 경로로 설정했다
```

<!-- ### 환경변수가 잘 입력 됬는지 확인한다.

```bash
env | grep AGENT_
``` -->

### 환경변수 마저 설정함

```
MEMORY_LIMIT
50 ~ 512 (MB)
export CPU_MAX_OCCUPY
10 ~ 100 (%)
export MULTI_THREAD_ENABLE
(1 , 0 or yes or no)
```

```bash
export MEMORY_LIMIT=512
export CPU_MAX_OCCUPY=100
export MULTI_THREAD_ENABLE=1

```

```bash
env | grep -E 'AGENT_|MEMORY_LIMIT|CPU_MAX_|MULTI_'

# AGENT_UPLOAD_DIR=/home/ghwo61351/upload_files
# AGENT_PORT=15034
# CPU_MAX_OCCUPY=100
# MULTI_THREAD_ENABLE=1
# AGENT_KEY_PATH=/home/ghwo61351/api_keys/
# AGENT_HOME=/home/ghwo61351
# MEMORY_LIMIT=512
# AGENT_LOG_DIR=/var/log/agent-app-leak/
```


### 제공된 파일을 실행하기 위해서 아키텍처가 arm인지 인텔인지 확인함

```bash
uname -m

# x86_64
```

### 실행 파일을 복사한다.

```bash

mkdir -p $AGENT_HOME/bin

cp /Users/ghwo61351/tasks_ghwo6/B04-02/misc/agent-app-leak/agent-leak-app-x86 $AGENT_HOME/bin/agent-app-leak

ls $AGENT_HOME/bin/

# agent-app-leak
```



### 파일을 실행함

```bash

# $AGENT_HOME/bin/agent-app-leak

nohub $AGENT_HOME/bin/agent-app-leak > ~/output.log 2>&1 &

```


### OOM 상황 시연

```bash
export MEMORY_LIMIT=100
export CPU_MAX_OCCUPY=100
export MULTI_THREAD_ENABLE=false

PYTHONUNBUFFERED=1 "$AGENT_HOME/bin/agent-app-leak" 2>&1 | tee oom_before.log

```

