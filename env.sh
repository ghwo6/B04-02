# ==============================================================================
# env.sh - B04-02 agent-leak-app 환경변수 로드 스크립트
# 사용법: source ./env.sh  (반드시 ./env.sh 가 아니라 source 로 실행!)
# 주의: source 로 현재 셸에 로드되므로 set -e / exit 를 사용하지 않습니다.
# ==============================================================================

export AGENT_HOME="${AGENT_HOME:-$HOME}"
export AGENT_PORT=15034
export AGENT_UPLOAD_DIR="$AGENT_HOME/upload_files"
export AGENT_KEY_PATH="$AGENT_HOME/api_keys/"
export AGENT_LOG_DIR="/var/log/agent-app-leak/"

# 실험용 파라미터 (이미 설정된 값이 있으면 유지, 없으면 기본값 적용)
export MEMORY_LIMIT="${MEMORY_LIMIT:-512}"          # 50 ~ 512 (MB)
export CPU_MAX_OCCUPY="${CPU_MAX_OCCUPY:-100}"      # 10 ~ 100 (%)
export MULTI_THREAD_ENABLE="${MULTI_THREAD_ENABLE:-1}" # true/false, 1/0, yes/no

echo "[INFO] 환경변수 로드 완료:"
env | grep -E '^(AGENT_|MEMORY_LIMIT|CPU_MAX_OCCUPY|MULTI_THREAD_ENABLE)=' | sort
