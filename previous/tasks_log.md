### orbstack에서 linux를 선택하여 이름을 agent-server로 설정한후 22.04로 세팅하여 vm을 생성한다.

### (임시) gui환경으로 생성한 vm환경을 클릭하여 (agent-server) terminal환경으로 접속한다.

### cd 명령어를 이용해 /User/~~하여 B04-02로 이동한다.

<!-- ```bash
sudo apt update
``` -->


### 디렉터리 구조 생성

```bash
export AGENT_HOME=/home/ghwo61351

mkdir -p $AGENT_HOME/upload_files
mkdir -p $AGENT_HOME/api_keys


ls $AGENT_HOME/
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

export $AGENT_LOG_DIR=/var/log/agent-app-leak/

```



### api키를 만듭니다.

```bash
echo "agent_api_key_test" | tee $AGENT_HOME/api_keys/secret.key > /dev/null

# 파일이 잘 만들어 졌는지 확인함
ls -l $AGENT_HOME/api_keys/secret.key
echo $AGENT_HOME/api_keys/secret.key

# -rw-r--r-- 1 ghwo61351 ghwo61351 19 Nov 30 22:52 /home/ghwo61351//api_keys/secret.key
# /home/ghwo61351//api_keys/secret.key
# ghwo61351@agent-server:~$ 

```



### 앱 구동을 위한 변수 5개 등록

```bash
export AGENT_PORT=15034
export AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
export AGENT_KEY_PATH=$AGENT_HOME/api_keys/

# PDF는 AGENT_KEY_PATH를 키 파일 경로(.../t_secret.key)로 안내하지만,
# 제공된 앱은 이 디렉터리 안에서 secret.key를 찾기 때문에 디렉터리 경로로 설정했다
```

### 환경변수가 잘 입력 됬는지 확인한다.

```bash
env | grep AGENT_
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

# sudo -E -u hojae-test bash -c 'nohup $AGENT_HOME/bin/agent-app > /var/log/agent-app/app.log 2>&1 &'
# PDF에는 t_secret.key로 되어 있지만, 제공된 앱이 secret.key를 요구해서 secret.key로 생성했다

# sudo -E -u agent-dev $AGENT_HOME/bin/agent-app
```

### monitor.sh 복사

```bash
sudo cp /Users/ghwo61351/tasks_ghwo6/B04-01/bin/monitor.sh $AGENT_HOME/bin/monitor.sh
```

### 복사 확인

```bash
sudo ls -l $AGENT_HOME/bin/

# total 6352
# -rwxr-xr-x 1 agent-dev agent-core 6498144 Oct 11 20:59 agent-app
# -rw-r--r-- 1 root      root           946 Oct 11 22:01 monitor.sh
# ghwo61351@agnet-server:/Users/ghwo61351/tasks_ghwo6/B04-01$ 
```

### 스크립트 소유권 및 실행 권한 부여

```bash
sudo chown agent-dev:agent-core $AGENT_HOME/bin/monitor.sh
sudo chmod 750 $AGENT_HOME/bin/monitor.sh
```

### 소유권 변화 확인

```bash
sudo ls -l $AGENT_HOME/bin/

# total 6356
# -rwxr-xr-x 1 root      root       6498144 Oct 17 20:03 agent-app
# -rwxr-x--- 1 agent-dev agent-core    4385 Oct 17 20:31 monitor.sh

# agent-app은 10/17에 다시 cp하면서 소유자가 root로 돌아감 (cp한 사용자 소유가 됨)
# 실행에는 문제 없지만 일관성을 위해 아래 명령으로 다시 소유권을 맞춘다
# sudo chown agent-dev:agent-core $AGENT_HOME/bin/agent-app
```

### 모니터링 스크립트 실행

```bash
sudo -u agent-admin $AGENT_HOME/bin/monitor.sh
```


### 0.0.0.0:15034 LISTEN 상태 확인

```bash
sudo ss -tulnp | grep 15034

# tcp   LISTEN 0      1                  0.0.0.0:15034      0.0.0.0:*    users:(("agent-app",pid=3843,fd=4))      
```


### 크론탭 등록

```bash
sudo crontab -e -u agent-admin

# 에디터 맨 아래에 
# * * * * * /home/agent-admin/agent-app/bin/monitor.sh 라고 입력함

# 에디터를 나오면

# crontab: installing new crontab

# 라고 출력함

```


### monitor.log 확인

```bash
sudo cat /var/log/agent-app/monitor.log
```