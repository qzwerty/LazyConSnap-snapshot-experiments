#!/bin/bash
set -euo pipefail

MEMCACHED_HOST=127.0.0.1
MEMCACHED_PORT=11211
PORT_EXPLICIT=0   # 记录是否用户显式传入 --port
MEM_MB=256        # 若需要自动启动 memcached 的内存(MB)
RUN_USER=""       # 自动选择 (nobody/daemon/当前用户)
LOGDIR=./logs
KEY_COUNT=50000
VALUE_SIZE=512
BATCH=1000
RANDOM_VALUE=0   # 1=每个 key 生成不同 value

usage() {
  cat <<USAGE
Usage: $0 [--host HOST] [--port PORT] [--keys N] [--size BYTES] [--batch N] [--random-value]
Example:
  $0 --keys 60000 --size 256
USAGE
}

while [[ $# -gt 0 ]]; do
  case $1 in
    --host) MEMCACHED_HOST=$2; shift 2 ;;
    --port) MEMCACHED_PORT=$2; PORT_EXPLICIT=1; shift 2 ;;
    --mem) MEM_MB=$2; shift 2 ;;
    --keys) KEY_COUNT=$2; shift 2 ;;
    --size) VALUE_SIZE=$2; shift 2 ;;
    --batch) BATCH=$2; shift 2 ;;
    --random-value) RANDOM_VALUE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option $1"; usage; exit 1 ;;
  esac
done

# 若未显式指定端口且存在 logs/port_used 文件，则复用
mkdir -p "$LOGDIR"

if [ $PORT_EXPLICIT -eq 0 ] && [ -f "$LOGDIR/port_used" ]; then
    DETECT_PORT=$(head -n1 "$LOGDIR/port_used" 2>/dev/null || true)
    if [[ $DETECT_PORT =~ ^[0-9]+$ ]]; then
        echo "[INFO] 检测到 logs/port_used -> $DETECT_PORT，未手动指定端口，自动复用"
        MEMCACHED_PORT=$DETECT_PORT
    fi
fi

echo "[INFO] Target memcached ${MEMCACHED_HOST}:${MEMCACHED_PORT}; keys=${KEY_COUNT} size=${VALUE_SIZE} batch=${BATCH} random_value=${RANDOM_VALUE} mem=${MEM_MB}MB"

# 若端口未监听，自动启动 memcached (守护) 供后续 run_simple 复用
if ss -ltn 2>/dev/null | grep -q ":$MEMCACHED_PORT "; then
    echo "[INFO] 发现已有 memcached 监听端口 $MEMCACHED_PORT，直接预填充"
else
    if ! command -v memcached >/dev/null 2>&1; then
        echo "[ERROR] memcached 未安装，请先安装: sudo apt-get install -y memcached"; exit 1
    fi
    if [ -z "$RUN_USER" ]; then
        if id nobody &>/dev/null; then RUN_USER=nobody; elif id daemon &>/dev/null; then RUN_USER=daemon; else RUN_USER="$(whoami)"; fi
    fi
    echo "[INFO] 启动 memcached -p $MEMCACHED_PORT -m $MEM_MB -u $RUN_USER (若失败使用 --port 指定其它端口)"
    PIDFILE="$LOGDIR/memcached_prefill.pid"
    memcached -p "$MEMCACHED_PORT" -m "$MEM_MB" -u "$RUN_USER" -d -P "$PIDFILE" || { echo "[ERROR] memcached 启动失败"; exit 1; }
    sleep 1
    if ! ss -ltn 2>/dev/null | grep -q ":$MEMCACHED_PORT "; then
        echo "[ERROR] memcached 未在端口 $MEMCACHED_PORT 监听，终止"; exit 1
    fi
    echo "[INFO] memcached 已启动 (pid=$(cat "$PIDFILE" 2>/dev/null || echo '?'))"
fi

echo "$MEMCACHED_PORT" > "$LOGDIR/port_used"

export MEMCACHED_HOST MEMCACHED_PORT KEY_COUNT VALUE_SIZE BATCH RANDOM_VALUE

python3 - <<'EOF'
import socket,sys,os,random,string,time

host = os.environ.get('MEMCACHED_HOST','127.0.0.1')
port = int(os.environ.get('MEMCACHED_PORT','11211'))
key_count = int(os.environ.get('KEY_COUNT','50000'))
value_size = int(os.environ.get('VALUE_SIZE','512'))
batch = max(1,int(os.environ.get('BATCH','1000')))
random_value = int(os.environ.get('RANDOM_VALUE','0')) == 1

chars = string.ascii_letters + string.digits
fixed_value = ''.join(random.choice(chars) for _ in range(value_size)).encode()

def new_value():
    if not random_value:
        return fixed_value
    return ''.join(random.choice(chars) for _ in range(value_size)).encode()

def connect():
    try:
        return socket.create_connection((host,port),timeout=5)
    except Exception as e:
        print("[ERROR] Cannot connect memcached {}:{} {}".format(host,port,e))
        return None

s = connect()
if not s:
    sys.exit(1)

start = time.time()
sent = 0

print("[INFO] Pre-filling {} keys ({} bytes each) random_value={}".format(
    key_count, value_size, random_value))

for i in range(1, key_count+1):
    k = "k{}".format(i)
    v = new_value()
    header = "set {} 0 0 {}\r\n".format(k, value_size).encode()
    try:
        s.sendall(header)
        s.sendall(v)
        s.sendall(b"\r\n")
        resp = s.recv(64)
        if b"STORED" not in resp:
            print("[WARN] key {} unexpected resp: {}".format(k, resp.strip()))
        sent += 1
    except Exception as e:
        print("[WARN] send fail at {}: {} -> reconnecting once".format(k,e))
        try:
            s.close()
        except:
            pass
        s = connect()
        if not s:
            break
        try:
            s.sendall(header); s.sendall(v); s.sendall(b"\r\n")
            resp = s.recv(64)
            if b"STORED" in resp:
                sent += 1
        except Exception as e2:
            print("[ERROR] second failure at {}: {}".format(k,e2))
            break
    if i % batch == 0:
        elapsed = time.time() - start
        rate = i/elapsed if elapsed > 0 else 0
        print("[INFO] {}/{} ({:.1f}%) elapsed {:.1f}s avg {:.0f}/s".format(
            i, key_count, i*100.0/key_count, elapsed, rate))

end = time.time()
elapsed = end - start
rate = sent/elapsed if elapsed > 0 else 0
print("[INFO] Done. Successful sets: {}/{} total_time={:.1f}s avg_rate={:.0f}/s".format(
    sent, key_count, elapsed, rate))
EOF