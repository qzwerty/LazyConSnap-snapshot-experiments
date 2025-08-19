# VM Snapshot Dirty Page Workloads Suite

一套统一封装的多类型工作负载，用于研究虚拟机快照过程中脏页生成特征与增量大小之间的关系。支持多种典型场景（压缩/解压、媒体解码、KV 缓存、OLTP 数据库、内核编译、Java 服务、块设备随机 IO），并提供“极简模式”统一入口：仅以持续时间与场景作为变量。

## ✨ 特性概览
- 多工作负载：7zip / mplayer / memcached / mysql(OLTP) / kernel-build / springboot / fio
- 每个工作负载具备：install、prepare、run(参数化) 与 run_simple(极简) + clean
- 极简模式统一脚本：`./run_simple.sh <workload> --duration N --scenario X`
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

# 3. 准备需要的输入（举例）
./prepare.sh 7zip               # 生成测试压缩包
./prepare.sh mplayer            # 下载示例视频
./prepare.sh memcached          # 预写入 key 列表
./prepare.sh mysql              # 初始化 sysbench 表
./prepare.sh kernel --version v6.1
./prepare.sh springboot         # 生成 & 构建 Spring Boot 工程
./prepare.sh fio --size 2048    # 2GB 测试文件

# 4. 运行极简模式示例
./run_simple.sh 7zip --duration 120 --scenario decompress
./run_simple.sh 7zip --duration 120 --scenario compress
./run_simple.sh mplayer --duration 90 --scenario decode
./run_simple.sh memcached --duration 180 --scenario write-heavy
./run_simple.sh mysql --duration 180 --scenario read-only
./run_simple.sh kernel --duration 300 --scenario clean-rebuild
./run_simple.sh springboot --duration 180 --scenario alloc
./run_simple.sh fio --duration 180 --scenario write-heavy

# 5. 清理单个实验输出
./clean.sh mysql
```

## 🧪 工作负载与场景速览
| Workload | 场景 (simple) | 说明 |
|----------|---------------|------|
| 7zip | decompress / compress | 解压：页缓存读 + 部分解压写；压缩：持续 CPU + 输出写入 |
| mplayer | decode / read | 解码：视频解码 + 帧缓冲写入；只读：顺序/片段读取文件 |
| memcached | write-heavy / read-heavy | 不同 set:get 比例导致写脏页差异 |
| mysql | write-heavy / read-only | OLTP 更新+插入 vs 纯 SELECT |
| kernel | incremental / clean-rebuild | 少量 touch 增量 vs 每轮 clean 后大写入 |
| springboot | alloc / compute / mix | 高分配写、高计算低写、混合中等写入 |
| fio | mixed / write-heavy | 读写交替 vs 连续随机写放大 |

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
