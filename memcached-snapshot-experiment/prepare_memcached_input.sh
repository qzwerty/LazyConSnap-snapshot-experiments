#!/bin/bash
set -euo pipefail
MEMCACHED_HOST=127.0.0.1
MEMCACHED_PORT=11211
KEY_COUNT=50000
VALUE_SIZE=512
BATCH=1000
while [[ $# -gt 0 ]]; do
  case $1 in
    --host) MEMCACHED_HOST=$2; shift 2 ;;
    --port) MEMCACHED_PORT=$2; shift 2 ;;
    --keys) KEY_COUNT=$2; shift 2 ;;
    --size) VALUE_SIZE=$2; shift 2 ;;
    --batch) BATCH=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
python3 - <<EOF
import socket,sys,os,random,string
host="${MEMCACHED_HOST}";port=${MEMCACHED_PORT}
key_count=${KEY_COUNT};value_size=${VALUE_SIZE};batch=${BATCH}
chars=string.ascii_letters+string.digits
value=''.join(random.choice(chars) for _ in range(value_size))
print(f"[INFO] Pre-filling {key_count} keys (size={value_size}) to {host}:{port}")
try:
  s=socket.create_connection((host,port))
except Exception as e:
  print(f"[ERROR] Cannot connect memcached: {e}");sys.exit(1)
for i in range(1,key_count+1):
  k=f"k{i}".encode()
  cmd=b"set "+k+b" 0 0 "+str(len(value)).encode()+b"\r\n"+value.encode()+b"\r\n"
  s.sendall(cmd)
  resp=s.recv(128)
  if i % batch==0:
    print(f"[INFO] Inserted {i}/{key_count}")
print("[INFO] Done.")
EOF
