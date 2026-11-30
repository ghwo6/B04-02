# 리눅스는 디렉토리를 나눠두고 목적에 맞는 디렉토리를 쓰는것을 권장한다.

## 로그를 쓰는 폴더는 /var에 있다.

- / 는 root계정의 권한안에 있다.
```bash
# 폴더와 파일을 쓰는것조차 못한다.
ghwo61351@agent-server:~$ mkdir -p /var/log/agent-app
mkdir: cannot create directory ‘/var/log/agent-app’: Permission denied

# 폴더를 만드는 것은 sudo로 가능하지만 해당 미션을 풀기 위해서는 root계정외의 사용자계정으로 쓰기권한을 소유해야한다.

```bash

sudo mkdir -p /var/log/agent-app
ls -al /var/log/ | grep agent-app

# drwxr-xr-x  1 root   root                 0 Nov 30 23:03 agent-app

```

```
- 일반 계정이 root계정의 권한을 얻어야 한다.
```bash
sudo chown -R ghwo613651:ghwo61351 /var/www/agent-app
```

```bash

ghwo61351@agent-server:~$ whoami
ghwo61351
ghwo61351@agent-server:~$ id
# uid=1267601174(ghwo61351) gid=1267601174(ghwo61351) groups=1267601174(ghwo61351),4(adm),27(sudo),44(video),50(staff),67278(orbstack)
ghwo61351@agent-server:~$ sudo chown -R ghwo61351:ghwo61351 /var/log/agent-app
ghwo61351@agent-server:~$ touch /var/log/agent-app/test.txt
ghwo61351@agent-server:~$ rm /var/log/agent-app/test.txt
ghwo61351@agent-server:~$ 

# 문제 없이 파일을 썻다는것을 확인할 수 있다.

```

```bash

```