# memcached Snapshot Experiment
基于 **memcached 内存 KV 访问负载** 的实验，通过调节 GET/SET 比例、QPS、value 大小、运行时长，控制内存写入（脏页生成）强度，用于对比虚拟机快照增量文件大小。
---
## 📋 环境要求
- Ubuntu 16.x
- Bash shell
- 软件包：`memcached` `libevent-dev` `build-essential` `git` `time` `autoconf` `automake` `libtool`
- 负载生成器：`twemperf` (Twitter 开源 memcache 压测工具)
---
## 📦 安装
```bash
git clone https://github.com/<your-username>/memcached-snapshot-experiment.git
cd memcached-snapshot-experiment
chmod +x *.sh
./install.sh
```
执行后会自动克隆并编译 `twemperf`。
---
## 🧪 预填充 (可选)
为了更贴近真实缓存工作集，可先插入一定量数据：
```bash
./prepare_memcached_input.sh --keys 80000 --size 512
```
---
## 🚀 运行实验
核心参数：
- `--qps` 每秒总请求数 (GET+SET)
- `--get-ratio` GET 占比 (0~1)
- `--value` value 字节大小
- `--duration` 运行秒数
- `--mem` memcached 分配内存 (MB)
- `--threads` memcached 工作线程数

示例：
```bash
# 读为主 (90% GET) 读多写少，脏页较低
./run_memcached_experiment.sh --qps 40000 --get-ratio 0.95 --duration 120 --value 256
# 写更频繁 (50% GET) 脏页显著增加
./run_memcached_experiment.sh --qps 40000 --get-ratio 0.5 --duration 120 --value 1024
# 更大 value 与更高 QPS，放大全写入
./run_memcached_experiment.sh --qps 80000 --get-ratio 0.4 --duration 180 --value 2048 --mem 512
```
日志位于 `logs/`，包含：
- `memcached_*.log`：服务端详细操作与内存回收信息
- `twemperf_get_*.log` / `twemperf_set_*.log`：负载工具结果 & `/usr/bin/time -v` 资源使用

脚本结束会输出一个简单吞吐汇总。
---
## 📊 实验思路
- 较高 GET 比例 → 主要是读取与哈希查找，写入少 → 脏页小，增量快照较小。
- 提高 SET 比例 / 增大 value / 增加 QPS → 更多内存写入和 slab 分配 → 脏页显著增加。
通过对比不同配置快照增量大小，刻画 **内存写入模式 与 快照增量大小** 的关系。
---
## 🔁 极简模式
```bash
# 写入主导
./run_simple_experiment.sh --duration 180 --scenario write-heavy
# 读取主导（较少写入）
./run_simple_experiment.sh --duration 180 --scenario read-heavy
```
写入主导：较多 set 覆盖，脏页更高；读取主导：set 批次减少、get 增加。
参数：`--duration`、`--scenario write-heavy|read-heavy`。

前置条件说明：
| 项目 | 必需状态/文件 | 如何获得 | 备注 |
|------|---------------|----------|------|
| memcached 进程 | 运行中 | 现在由 `prepare_memcached_input.sh` 在端口未占用时自动启动 | run_simple 仅复用，不自启 |
| 预填充 keys (可选) | 缓存中已有一定 key | `./prepare_memcached_input.sh --keys 50000 --size 512` | 增加更真实命中/更新比 |

快速示例：
```bash
# 预填充并（必要时）启动 memcached
./prepare_memcached_input.sh --keys 60000 --size 256
# 运行简单写入主导场景
./run_simple_experiment.sh --duration 180 --scenario write-heavy
```

### ⏱️ 按迭代次数模式（新）
一次迭代 = 一批 SET + 一批 GET：
```bash
./run_simple_iterations.sh --iterations 200 --scenario write-heavy
./run_simple_iterations.sh --iterations 500 --scenario read-heavy
```
日志：`logs/simple_iterations.log`，末尾给出平均迭代耗时。
参数：`--iterations`、`--scenario`。
---
## �📂 项目结构
```
memcached-snapshot-experiment/
├── install.sh
├── prepare_memcached_input.sh
├── run_memcached_experiment.sh
├── clean_memcached_outputs.sh
├── twemperf/ (自动生成)
├── logs/
└── README.md
```
---
## 📝 许可证
MIT License
