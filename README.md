# VM Snapshot Dirty Page Workloads Suite

一套统一封装的多类型工作负载，用于研究虚拟机快照过程中脏页生成特征与增量大小之间的关系。支持多种典型场景（压缩/解压、媒体解码、KV 缓存、OLTP 数据库、内核编译、Java 服务、块设备随机 IO），并提供“极简模式”统一入口：仅以持续时间与场景作为变量。

## ✨ 特性概览
- 多工作负载：7zip / mplayer / memcached / mysql(OLTP) / kernel-build / springboot / fio
- 每个工作负载具备：install、prepare、run(参数化) 与 run_simple(极简) + clean
- 极简模式统一脚本：`./run_simple.sh <workload> --duration N --scenario X`
- 新增“按迭代次数”模式：`./run_simple.sh <workload> --iterations N --scenario X`（除 kernel / mysql 暂不支持）
- 脏页生成场景双对比（多数负载提供 write-heavy vs read/mixed）
- 日志体积保护：各自 simple 模式日志目录超 200MB 自动停止
- 统一根级 orchestrator：安装、准备、清理无需进入子目录

## 📂 根目录结构
```
├── 7zip-snapshot-experiment/
├── mplayer-snapshot-experiment/
├── memcached-snapshot-experiment/
├── mysql-oltp-snapshot-experiment/
├── kernel-build-snapshot-experiment/
├── springboot-snapshot-experiment/
├── fio-snapshot-experiment/
├── install_all.sh          # 批量/单个安装依赖
├── prepare.sh              # 分发到具体 workload 的 prepare 脚本
├── run_simple.sh           # 极简模式统一入口
├── clean.sh                # 统一清理入口
├── .gitignore
└── README.md (本文件)
```

## 🚀 快速开始
```bash
# 1. 克隆
git clone <your-repo-url>.git
cd lazyconSnap-snapshot-experiment

# 2. 安装所有工作负载依赖（或单独: ./install_all.sh mysql）
./install_all.sh all

# 3. 准备需要的输入（常用参数示例）
# 7zip: 可用 --size <MB> 生成基础随机文件
./prepare.sh 7zip --size 1024                 # 1GB 测试文件
# mplayer: 指定远程媒体或生成 dummy 文件 (--duration 为单个 dummy 文件大小因子)
./prepare.sh mplayer --url https://example.com/demo.mp4
./prepare.sh mplayer --duration 120 --count 3 # 生成 3 个 dummy 数据文件
# memcached: 先手工启动 memcached (安装脚本会装), 再预填充
./prepare.sh memcached --keys 80000 --size 256
# mysql: 调整表数量与行规模
./prepare.sh mysql --tables 8 --table-size 200000 --engine InnoDB
# kernel: 版本与是否浅克隆 (--no-shallow 进行完整克隆)
./prepare.sh kernel --version v6.1
# springboot: 无额外参数（生成示例应用）
./prepare.sh springboot
# fio: 指定测试文件大小
./prepare.sh fio --size 2048                  # 2GB 测试文件

# 4. 运行极简模式（按时长或按迭代）
# 按时长: ./run_simple.sh <workload> --duration <秒> --scenario <模式>
# 按迭代: ./run_simple.sh <workload> --iterations <次数> --scenario <模式>
# 7zip: decompress | compress
./run_simple.sh 7zip --duration 120 --scenario decompress
./run_simple.sh 7zip --duration 120 --scenario compress
./run_simple.sh 7zip --iterations 50 --scenario decompress
# mplayer: decode | read
./run_simple.sh mplayer --duration 90  --scenario decode
./run_simple.sh mplayer --duration 90  --scenario read
./run_simple.sh mplayer --iterations 60 --scenario decode
# memcached: write-heavy | read-heavy
./run_simple.sh memcached --duration 180 --scenario write-heavy
./run_simple.sh memcached --duration 180 --scenario read-heavy
./run_simple.sh memcached --iterations 200 --scenario write-heavy
# mysql: write-heavy | read-only
./run_simple.sh mysql --duration 180 --scenario write-heavy
./run_simple.sh mysql --duration 180 --scenario read-only
# kernel: incremental | clean-rebuild
./run_simple.sh kernel --duration 300 --scenario incremental
./run_simple.sh kernel --duration 300 --scenario clean-rebuild
# springboot: alloc | compute | mix
./run_simple.sh springboot --duration 180 --scenario alloc
./run_simple.sh springboot --duration 180 --scenario compute
./run_simple.sh springboot --duration 180 --scenario mix
./run_simple.sh springboot --iterations 150 --scenario alloc
# fio: mixed | write-heavy
./run_simple.sh fio --duration 180 --scenario mixed
./run_simple.sh fio --duration 180 --scenario write-heavy
./run_simple.sh fio --iterations 100 --scenario write-heavy

# 5. 清理单个实验输出
./clean.sh mysql                          # MySQL 日志/临时
./clean.sh 7zip                           # 默认删除 7zip 压缩包+解压目录
./clean.sh 7zip --keep-archive            # 仅删解压目录（保留 bigfile.7z）
./clean.sh 7zip --keep-decompressed       # 仅删压缩包（保留解压内容）
cd 7zip-snapshot-experiment && ./clean_7zip_decompressed.sh  # 等价于 keep-archive
```

## 🧪 工作负载与场景速览
| Workload | 场景 (simple) | 迭代模式支持 | 说明 |
|----------|---------------|--------------|------|
| 7zip | decompress / compress | 是 | 解压：页缓存读 + 解压写；压缩：CPU + 输出写入 |
| mplayer | decode / read | 是 | 解码 vs 纯读取对比脏页写入强度 |
| memcached | write-heavy / read-heavy | 是 | set:get 比例差异导致写脏页差异 |
| mysql | write-heavy / read-only | 否 | OLTP 事务/查询对比 |
| kernel | incremental / clean-rebuild | 否 | 增量改动 vs 全量重建 |
| springboot | alloc / compute / mix | 是 | 内存分配写、高计算低写、混合中等 |
| fio | mixed / write-heavy | 是 | 读写交替 vs 连续随机写放大 |

> 迭代模式：聚焦固定操作次数的总耗时与均值，便于观察潜在降速（如缓存退化、IO 性能衰减）。

## 🔧 prepare.sh 参数汇总速查
| Workload | 主要可选参数 | 说明 |
|----------|--------------|------|
| 7zip | `--size <MB>` | 生成随机基底文件 (bigfile.img) 后续用于压缩/解压 |
| mplayer | `--url <video>` `--duration <sec>` `--count <n>` | 下载指定媒体或生成 dummy 数据文件列表 |
| memcached | `--host` `--port` `--keys <N>` `--size <B>` `--batch <N>` | 预填充指定数量/大小 key；需 memcached 运行中 |
| mysql | `--db` `--tables` `--table-size` `--engine` `--user` `--pass` | 创建库并用 sysbench 脚本准备表数据 |
| kernel | `--version <tag>` `--dir <path>` `--no-shallow` | 克隆 Linux 源码并 defconfig |
| springboot | (无) | 生成示例 Spring Boot 应用源码结构 |
| fio | `--size <MB>` `--workdir <dir>` | 生成固定大小测试文件 |

## 🏃 run_simple.sh 使用提示
1. `--duration` 控制近似运行时间；除 kernel clean-rebuild 外不会显著超时。
2. `--scenario` 若缺省则各脚本使用默认场景（见各子 README）。
3. 日志目录超 200MB 自动结束；需要更长时间且保留日志可自行调小日志输出频率或改阈值。

## 🛠 进阶：进入单个工作负载
每个子目录内 README 提供：
- 参数化 run 脚本（可自定义更复杂模式）
- 极简模式脚本 run_simple_experiment.sh（保持统一参数视图）

## 🧹 清理策略
- 根级 `clean.sh <workload>` 调用对应清理脚本
- 部分脚本支持 `--deep`（例如 kernel）以移除准备阶段下载的大体积源码

## ⚙️ 命名规范
- 所有 simple 模式脚本日志：`<workload>/logs/simple_*.log` 或约定 `simple_loop.log / simple_run.log`
- 建议进行快照时在运行前后记录时间戳：有利于对齐增量文件大小

## 📈 快照实验建议流程
1. 启动虚拟机并执行 baseline 快照 A
2. 运行某 workload simple 模式一段时间 (duration)
3. 结束后立即创建快照 B → 记录增量大小
4. 切换到对照场景（例如 decompress vs compress）重复步骤得到 B'
5. 比较 (B-A) 与 (B'-A) 差异，推断写入/脏页模式影响
6. 多次重复取均值以降低抖动（IO 回写、cache flush 周期）

## 🔒 安全与资源控制
- 日志 >200MB 自动停止（防止磁盘占用失控）
- Spring Boot 内部对象上限，memcached key 循环复用，kernel 增量 touch 百分比固定，fio 只使用预分配文件

## 📄 许可证
MIT License

---
欢迎提交 PR / Issue 以补充新的对比场景或统一结果汇总工具。
