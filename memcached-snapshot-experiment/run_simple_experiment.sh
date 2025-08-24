#!/bin/bash
set -euo pipefail

DURATION=120            # 运行秒数
SCENARIO=write-heavy    # write-heavy | read-heavy
LOGDIR=./logs
MAX_KEYS=50000          # key 上限
VALUE_SIZE=512          # 写入 value 大小
SET_BATCH=500           # 每轮写入数
GET_BATCH=1000          # 每轮读取数
VERBOSE_LEVEL=1         # 0(-q) 1(-v) 2(-vv)

while [[ $# -gt 0 ]]; do
  case $1 in
  --duration) DURATION=$2; shift 2 ;;
  --scenario) SCENARIO=$2; shift 2 ;;
  --verbose) VERBOSE_LEVEL=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

mkdir -p "$LOGDIR"
MEM_LOG="$LOGDIR/memcached_simple.log"

# 自动获取端口（优先 logs/port_used）
PORT_FILE="$LOGDIR/port_used"
if [ -f "$PORT_FILE" ]; then
  PORT=$(head -n1 "$PORT_FILE" 2>/dev/null || echo 11211)
else
  PORT=11211
fi

# 选择日志级别
if [ "$VERBOSE_LEVEL" -ge 2 ]; then
  VERBOSE_OPT="-vv"
elif [ "$VERBOSE_LEVEL" -eq 1 ]; then
  VERBOSE_OPT="-v"
else
  VERBOSE_OPT="-q"
fi

# 要求端口已有实例
if ss -ltn 2>/dev/null | grep -q ":$PORT "; then
  echo "[INFO] 使用已有 memcached 实例 port=$PORT"
else
  echo "[ERROR] 端口 $PORT 无 memcached 监听，先执行准备脚本。"
  echo "[HINT] ./prepare_memcached_input.sh --port $PORT --keys 50000 --size 512"; exit 1
fi

echo "[INFO] memcached port=$PORT scenario=$SCENARIO duration=${DURATION}s"
echo "$PORT" > "$LOGDIR/port_used"
echo "[INFO] 不启动新实例"

END_TS=$(( $(date +%s) + DURATION ))
LOOP_LOG="$LOGDIR/simple_loop.log"
echo "[INFO] Simple memcached loop start $(date '+%F %T')" | tee "$LOOP_LOG"

# 传递给 Python
export PORT MAX_KEYS VALUE_SIZE SET_BATCH GET_BATCH END_TS LOGDIR SCENARIO

python3 - <<'EOF'
import socket,time,random,string,os,subprocess,sys

host = '127.0.0.1'
try:
    port = int(os.environ['PORT'])
except:
    print("[ERROR] missing PORT env"); sys.exit(1)
end_ts = int(os.environ['END_TS'])
max_keys = int(os.environ['MAX_KEYS'])
val_size = int(os.environ['VALUE_SIZE'])
set_batch_base = int(os.environ['SET_BATCH'])
get_batch_base = int(os.environ['GET_BATCH'])
scenario = os.environ.get('SCENARIO','write-heavy')
log_dir = os.environ['LOGDIR']
loop_log = os.path.join(log_dir,'simple_loop.log')


if scenario == 'read-heavy':
    set_batch = max(1, set_batch_base // 5)
    get_batch = get_batch_base * 2
else:
    set_batch = set_batch_base
    get_batch = get_batch_base

chars = (string.ascii_letters + string.digits).encode()
value = bytes(bytearray(random.choice(chars) for _ in range(val_size)))

keys = []
iter_cnt = 0

def log_line(msg):
    with open(loop_log,'a') as lf:
        lf.write(time.strftime('%H:%M:%S') + " " + msg + "\n")

def connect():
    try:
        return socket.create_connection((host,port), timeout=5)
    except Exception as e:
        log_line("[ERROR] connect failed: {}".format(e))
        return None

s = connect()
if not s:
  sys.exit(1)


log_line("[INFO] scenario={} set_batch={} get_batch={} max_keys={} val_size={}".format(
  scenario,set_batch,get_batch,max_keys,val_size))

while time.time() < end_ts:
    iter_cnt += 1
    # SET
    for _ in range(set_batch):
        if len(keys) >= max_keys:
            k = random.choice(keys)
        else:
            k = "k{}".format(len(keys)+1)
            keys.append(k)
        hdr = "set {} 0 0 {}\r\n".format(k, val_size).encode()
        try:
            s.sendall(hdr); s.sendall(value); s.sendall(b"\r\n"); s.recv(128)
        except Exception:
            try: s.close()
            except: pass
            s = connect()
            if not s: break
    # GET
    for _ in range(get_batch):
        if not keys: break
        k = random.choice(keys)
        try:
            s.sendall(("get {}\r\n".format(k)).encode())
            s.recv(4096)
        except Exception:
            break
    if iter_cnt % 10 == 0:
        log_line("iter={} keys={} scenario={}".format(iter_cnt,len(keys),scenario))
    # log size guard
    try:
        size_mb = int(subprocess.check_output(['du','-sm',log_dir]).split()[0])
        if size_mb > 200:
            log_line("[WARN] log_dir >200MB early stop"); break
    except Exception:
        pass

log_line("[INFO] finished iter={} keys_final={}".format(iter_cnt,len(keys)))
try: s.close()
except: pass
EOF

# 无需关闭实例（复用模式）

echo "[INFO] Done. Logs in $LOGDIR"