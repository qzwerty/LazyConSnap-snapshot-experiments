#!/bin/bash
set -euo pipefail
# 按迭代次数的 memcached 极简循环：一次迭代 = 一批 SET + 一批 GET。

ITERATIONS=0
SCENARIO=write-heavy # write-heavy | read-heavy
LOGDIR=./logs
MAX_KEYS=50000
VALUE_SIZE=512
SET_BATCH=500
GET_BATCH=1000
VERBOSE_LEVEL=1

while [[ $# -gt 0 ]]; do
  case $1 in
    --iterations) ITERATIONS=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    --verbose) VERBOSE_LEVEL=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

if [ "$ITERATIONS" -le 0 ]; then echo "[ERROR] 需要 --iterations <正整数>"; exit 1; fi
mkdir -p "$LOGDIR"
PORT_FILE="$LOGDIR/port_used"
if [ -f "$PORT_FILE" ]; then PORT=$(head -n1 "$PORT_FILE" 2>/dev/null || echo 11211); else PORT=11211; fi

if ! ss -ltn 2>/dev/null | grep -q ":$PORT "; then
  echo "[ERROR] 端口 $PORT 未检测到 memcached 进程 (先运行 prepare_memcached_input.sh)"; exit 1
fi

case $VERBOSE_LEVEL in
  0) VERBOSE_OPT=-q ;;
  1) VERBOSE_OPT=-v ;;
  2) VERBOSE_OPT=-vv ;;
  *) VERBOSE_OPT=-v ;;
 esac
echo "$PORT" > "$PORT_FILE"

LOOP_LOG="$LOGDIR/simple_iterations.log"
echo "[INFO] memcached iteration simple run port=$PORT scenario=$SCENARIO iterations=$ITERATIONS" | tee "$LOOP_LOG"

export PORT MAX_KEYS VALUE_SIZE SET_BATCH GET_BATCH LOGDIR SCENARIO ITERATIONS

python3 - <<'EOF'
import socket,time,random,string,os,subprocess,sys
host='127.0.0.1'
try: port=int(os.environ['PORT'])
except: print('[ERROR] missing PORT'); sys.exit(1)
iterations=int(os.environ['ITERATIONS'])
max_keys=int(os.environ['MAX_KEYS'])
val_size=int(os.environ['VALUE_SIZE'])
set_batch_base=int(os.environ['SET_BATCH'])
get_batch_base=int(os.environ['GET_BATCH'])
scenario=os.environ.get('SCENARIO','write-heavy')
log_dir=os.environ['LOGDIR']
loop_log=os.path.join(log_dir,'simple_iterations.log')

if scenario=='read-heavy':
    set_batch=max(1,set_batch_base//5)
    get_batch=get_batch_base*2
else:
    set_batch=set_batch_base
    get_batch=get_batch_base

chars=(string.ascii_letters+string.digits).encode()
import random as _r
value=bytes(bytearray(_r.choice(chars) for _ in range(val_size)))
keys=[]
iter_cnt=0
start=time.time()

def log_line(msg):
    with open(loop_log,'a') as lf:
        lf.write(time.strftime('%H:%M:%S')+" "+msg+"\n")

def connect():
    try: return socket.create_connection((host,port), timeout=5)
    except Exception as e:
        log_line('[ERROR] connect failed: {}'.format(e)); return None

s=connect()
if not s: sys.exit(1)
log_line('[INFO] scenario={} set_batch={} get_batch={} max_keys={} val_size={}'.format(scenario,set_batch,get_batch,max_keys,val_size))

while iter_cnt < iterations:
    iter_cnt += 1
    # SET
    for _ in range(set_batch):
        if len(keys) >= max_keys:
            k=_r.choice(keys)
        else:
            k='k{}'.format(len(keys)+1); keys.append(k)
        hdr='set {} 0 0 {}\r\n'.format(k,val_size).encode()
        try:
            s.sendall(hdr); s.sendall(value); s.sendall(b'\r\n'); s.recv(128)
        except Exception:
            try: s.close()
            except: pass
            s=connect()
            if not s: break
    # GET
    for _ in range(get_batch):
        if not keys: break
        k=_r.choice(keys)
        try:
            s.sendall(('get {}\r\n'.format(k)).encode()); s.recv(4096)
        except Exception:
            break
    if iter_cnt % 10 == 0 or iter_cnt==iterations:
        log_line('iter={} keys={}'.format(iter_cnt, len(keys)))
    try:
        size_mb=int(subprocess.check_output(['du','-sm',log_dir]).split()[0])
        if size_mb>200:
            log_line('[WARN] log_dir >200MB early stop at iter={}'.format(iter_cnt)); break
    except Exception: pass

elapsed=time.time()-start
log_line('[INFO] finished iter={} elapsed_sec={:.4f}'.format(iter_cnt,elapsed))
result_line='[RESULT] scenario={} iterations_target={} iterations_done={} elapsed_seconds={:.4f} avg_sec_per_iter={:.6f}'.format(
    scenario, iterations, iter_cnt, elapsed, (elapsed/iter_cnt) if iter_cnt else 0.0)
log_line(result_line)
print(result_line)
try: s.close()
except: pass
EOF

echo "[INFO] Done. Logs in $LOGDIR"
