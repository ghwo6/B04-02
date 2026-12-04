#!/usr/bin/env bash
# ==============================================================================
# setup.sh - B04-02 Linux(OrbStack Ubuntu 24.04) 최초 1회 환경 구성 스크립트
# 사용법: ./setup.sh
# ==============================================================================
set -euo pipefail

# 1. 일반 사용자 계정 확인 (root 실행 방지)
if [[ "$(id -u)" -eq 0 ]]; then
    echo "[ERROR] root 계정이 아닌 일반 사용자 계정으로 실행하세요." >&2
    exit 1
fi

# 2. 현재 스크립트가 위치한 저장소 경로 자동 계산
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 3. 공통 환경변수 로드 (이 스크립트 내부에서 경로 변수 활용)
# shellcheck source=/dev/null
source "$SCRIPT_DIR/env.sh" >/dev/null

echo "[1/5] 홈 디렉터리 하위 필수 폴더 생성..."
mkdir -p "$AGENT_UPLOAD_DIR" "$AGENT_KEY_PATH" "$AGENT_HOME/bin"
ls -d "$AGENT_UPLOAD_DIR" "$AGENT_KEY_PATH" "$AGENT_HOME/bin"

echo "[2/5] 로그 디렉터리(/var/log/agent-app-leak) 생성 및 권한 부여..."
if [[ ! -d "$AGENT_LOG_DIR" || ! -w "$AGENT_LOG_DIR" ]]; then
    sudo mkdir -p "$AGENT_LOG_DIR"
    sudo chown -R "$(id -un):$(id -gn)" "$AGENT_LOG_DIR"
fi
# 쓰기 권한 실제 검증
touch "${AGENT_LOG_DIR}/test.txt" && rm -f "${AGENT_LOG_DIR}/test.txt"
echo "  -> 로그 디렉터리 쓰기 권한 확인 완료: $AGENT_LOG_DIR"

echo "[3/5] API 키 파일(secret.key) 생성..."
printf "agent_api_key_test\n" > "${AGENT_KEY_PATH}/secret.key"
ls -l "${AGENT_KEY_PATH}/secret.key"
echo "  -> 내용 확인: $(cat "${AGENT_KEY_PATH}/secret.key")"

echo "[4/5] 아키텍처 확인 및 바이너리 복사..."
ARCH="$(uname -m)"
case "$ARCH" in
    x86_64)
        SRC_BIN="$SCRIPT_DIR/misc/agent-app-leak/agent-leak-app-x86"
        ;;
    aarch64|arm64)
        SRC_BIN="$SCRIPT_DIR/misc/agent-app-leak/agent-leak-app-arm64"
        ;;
    *)
        echo "[ERROR] 지원하지 않는 아키텍처입니다: $ARCH" >&2
        exit 1
        ;;
esac

if [[ ! -f "$SRC_BIN" ]]; then
    echo "[ERROR] 바이너리 파일이 없습니다: $SRC_BIN" >&2
    exit 1
fi

DST_BIN="$AGENT_HOME/bin/agent-app-leak"
cp "$SRC_BIN" "$DST_BIN"
chmod +x "$DST_BIN"
echo "  -> 아키텍처($ARCH) 감지, 복사 및 실행 권한 부여 완료: $DST_BIN"

echo "[5/5] 셋업 완료!"
echo "================================================================="
echo "이제 현재 터미널에 환경변수를 적용하려면 아래 명령어를 실행하세요:"
echo "  source ./env.sh"
echo ""
echo "그 다음 앱을 실행하려면:"
echo "  \"\$AGENT_HOME/bin/agent-app-leak\""
echo "================================================================="
