export AGENT_HOME=/home/ghwo61351

mkdir -p $AGENT_HOME/upload_files
mkdir -p $AGENT_HOME/api_keys

sudo mkdir -p /var/log/agent-app-leak

sudo chown -R ghwo61351:ghwo61351 /var/log/agent-app-leak


export AGENT_LOG_DIR=/var/log/agent-app-leak/

echo "agent_api_key_test" | tee $AGENT_HOME/api_keys/secret.key > /dev/null

export AGENT_PORT=15034
export AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
export AGENT_KEY_PATH=$AGENT_HOME/api_keys/
export MEMORY_LIMIT=512
export CPU_MAX_OCCUPY=100
export MULTI_THREAD_ENABLE=1


mkdir -p $AGENT_HOME/bin

cp /Users/ghwo61351/tasks_ghwo6/B04-02/misc/agent-app-leak/agent-leak-app-x86 $AGENT_HOME/bin/agent-app-leak

nohub $AGENT_HOME/bin/agent-app-leak > ~/output.log 2>&1 &