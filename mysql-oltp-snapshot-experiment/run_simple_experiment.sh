#!/bin/bash
set -euo pipefail
DURATION=120
SCENARIO=write-heavy # write-heavy | read-only
DB_NAME=sbtest
THREADS=8
LOGDIR=./logs
MYSQL_USER=root
MYSQL_PASS=""
MYSQL_HOST=127.0.0.1
MYSQL_PORT=3306
mkdir -p "$LOGDIR"
while [[ $# -gt 0 ]]; do
  case $1 in
    --duration) DURATION=$2; shift 2 ;;
    --db) DB_NAME=$2; shift 2 ;;
    --user) MYSQL_USER=$2; shift 2 ;;
    --pass) MYSQL_PASS=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
CMD_BASE=(mysql -h "$MYSQL_HOST" -P "$MYSQL_PORT" -u "$MYSQL_USER")
[ -n "$MYSQL_PASS" ] && CMD_BASE+=( -p"$MYSQL_PASS" )
"${CMD_BASE[@]}" -e "USE \`$DB_NAME\`;" >/dev/null 2>&1 || { echo "[ERROR] Database $DB_NAME not ready (run prepare first)"; exit 1; }
LOGFILE="$LOGDIR/simple_loop.log"
END=$(( $(date +%s) + DURATION ))
cat > /tmp/mysql_simple_worker.py <<'PY'
import threading,time,random,string,os,subprocess
import mysql.connector
DB=os.environ['DB_NAME']
USER=os.environ['DB_USER']
PASS=os.environ['DB_PASS']
HOST=os.environ['DB_HOST']
PORT=int(os.environ['DB_PORT'])
DURATION=int(os.environ['DURATION'])
END=time.time()+DURATION
threads=8
scenario=os.environ['SCENARIO']
log_path=os.environ['LOG_FILE']
chars=string.ascii_letters+string.digits
def worker(tid):
  conn=mysql.connector.connect(user=USER,password=PASS,host=HOST,port=PORT,database=DB,autocommit=True)
  cur=conn.cursor()
  while time.time()<END:
    k=random.randint(1,100000)
    if scenario=='write-heavy':
      cur.execute(f"UPDATE sbtest1 SET k=k+1 WHERE id={k}")
      cur.execute(f"SELECT id FROM sbtest1 WHERE id={k}")
      cur.fetchall()
      if random.random()<0.01:
        val=''.join(random.choice(chars) for _ in range(20))
        cur.execute("INSERT INTO sbtest1 (k,c,pad) VALUES (%s,%s,%s)",(k,val,val))
    else: # read-only scenario
      cur.execute(f"SELECT id,k FROM sbtest1 WHERE id={k}")
      cur.fetchall()
  cur.close(); conn.close()

def monitor():
  iter=0
  while time.time()<END:
    time.sleep(5); iter+=1
  with open(log_path,'a') as f: f.write(time.strftime('%H:%M:%S')+f' iter={iter} scenario={scenario}\n')
    # size guard
    size_mb=int(subprocess.check_output(['du','-sm',os.path.dirname(log_path)]).split()[0])
    if size_mb>200:
      with open(log_path,'a') as f: f.write('[WARN] log>200MB stopping early\n')
      global END; END=time.time()-1; break

threads_list=[threading.Thread(target=worker,args=(i,)) for i in range(threads)]
mon=threading.Thread(target=monitor)
for th in threads_list: th.start()
mon.start()
for th in threads_list: th.join()
mon.join()
PY
export DB_NAME MYSQL_USER MYSQL_PASS MYSQL_HOST MYSQL_PORT DURATION LOG_FILE="$LOGFILE" DB_USER="$MYSQL_USER" DB_PASS="$MYSQL_PASS" DB_HOST="$MYSQL_HOST" DB_PORT="$MYSQL_PORT" SCENARIO="$SCENARIO"
python3 /tmp/mysql_simple_worker.py &
PID=$!
wait $PID || true
echo "[INFO] Simple MySQL loop finished. Logs in $LOGDIR"
