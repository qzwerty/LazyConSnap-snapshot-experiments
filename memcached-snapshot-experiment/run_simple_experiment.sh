#!/bin/bash
set -euo pipefail
DURATION=120
SCENARIO=write-heavy # write-heavy | read-heavy
MEM=256
PORT=11211
LOGDIR=./logs
MAX_KEYS=50000
VALUE_SIZE=512
SET_BATCH=500
GET_BATCH=1000
mkdir -p "$LOGDIR"
while [[ $# -gt 0 ]]; do
  case $1 in
    --duration) DURATION=$2; shift 2 ;;
    --mem) MEM=$2; shift 2 ;;
    --port) PORT=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
MEM_LOG="$LOGDIR/memcached_simple.log"
memcached -p $PORT -m $MEM -u $(whoami) -vv > "$MEM_LOG" 2>&1 &
MPID=$!
sleep 2
if ! kill -0 $MPID 2>/dev/null; then echo "[ERROR] memcached failed"; exit 1; fi
END=$(( $(date +%s) + DURATION ))
LOGFILE="$LOGDIR/simple_loop.log"
echo "[INFO] Simple memcached loop start duration=${DURATION}s mem=${MEM}MB scenario=$SCENARIO" | tee "$LOGFILE"
SCENARIO_ENV=$SCENARIO
python3 - <<EOF
import socket,time,random,string,os,sys
host='127.0.0.1';port=$PORT
end_ts=${END}
max_keys=$MAX_KEYS
val_size=$VALUE_SIZE
scenario=os.environ.get('SCENARIO')
if scenario=='read-heavy':
  set_batch=int($SET_BATCH/5)
  get_batch=$GET_BATCH*2
else:
  set_batch=$SET_BATCH
  get_batch=$GET_BATCH
chars=string.ascii_letters+string.digits
value=(''.join(random.choice(chars) for _ in range(val_size))).encode()
keys=[]
log_path='$LOGFILE'
os.environ['SCENARIO']=os.environ.get('SCENARIO','')
with socket.create_connection((host,port)) as s:
  iter=0
  while time.time()<end_ts:
    iter+=1
    # SET phase
    for _ in range(set_batch):
      if len(keys)>=max_keys:
        k=random.choice(keys)
      else:
        k=f'k{len(keys)+1}'
        keys.append(k)
      cmd=f'set {k} 0 0 {len(value)}\r\n'.encode()+value+b'\r\n'
      s.sendall(cmd); s.recv(128)
    # GET phase
    for _ in range(get_batch):
      if not keys: break
      k=random.choice(keys)
      s.sendall(f'get {k}\r\n'.encode()); s.recv(4096)
    if iter % 10 == 0:
      with open(log_path,'a') as lf:
        lf.write(time.strftime('%H:%M:%S')+f' iter={iter} keys={len(keys)} scenario={scenario}\n')
    try:
      import subprocess
      size_mb=int(subprocess.check_output(['du','-sm','$LOGDIR']).split()[0])
      if size_mb>200:
        with open(log_path,'a') as lf: lf.write('[WARN] log>200MB stopping early\n')
        break
    except Exception:
      pass
EOF
kill $MPID 2>/dev/null || true
wait $MPID 2>/dev/null || true
echo "[INFO] Simple loop finished. Logs in $LOGDIR"
