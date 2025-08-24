# Spring Boot / Tomcat Snapshot Experiment

基于 **Spring Boot / Tomcat** 的实验，用于产生 **长驻内存 / GC 密集型负载**，观测虚拟机快照增量文件大小变化。

---

## 📋 环境要求
- Ubuntu 16.x（已验证）  
- Bash shell  
- 软件包：Java 11, Maven, Tomcat 9, curl

---

## 📦 安装依赖

```bash
git clone https://github.com/<your-username>/springboot-snapshot-experiment.git
cd springboot-snapshot-experiment
chmod +x *.sh
./install.sh
```

---

## 🚀 使用流程

### 1. 准备应用（只需一次）
```bash
./prepare_app.sh
```

### 2. 运行实验（可调参数）
核心参数：
- `--heap` JVM 堆大小 (MB)
- `--duration` 运行时长 (秒)
- `--mode` 负载模式：`alloc | compute | mix`
- `--alloc-mb` 每次 /alloc 分配的 MB 数
- `--alloc-qps` /alloc 调用频率 (近似)
- `--compute-n` /compute 计算强度 (循环上限)
- `--ab-conc` `--ab-total` 额外 ApacheBench 压测并发与总请求
- `--port` 指定端口（缺省随机 8000+）
- `--java-opts` 追加 JVM 参数 (如 `--java-opts "-XX:+PrintGCDetails"`)

示例：
```bash
# 侧重内存写入 (大量分配)
./run_experiment.sh --mode alloc --heap 512 --duration 90 --alloc-mb 8 --alloc-qps 5
# 侧重 CPU/G1 GC 压力 (高 compute)
./run_experiment.sh --mode compute --heap 256 --duration 60 --compute-n 120000 --ab-conc 50 --ab-total 2000
# 混合模式 + GC 观察
./run_experiment.sh --mode mix --heap 768 --duration 120 --alloc-mb 4 --alloc-qps 8 --compute-n 80000 --java-opts "-XX:+PrintGCDetails -XX:+PrintGCDateStamps"
```

日志位于 `logs/`：
- `app_stdout.log` 应用输出 / GC
- `run.log` 运行参数与阶段
- `ab_summary.log` ApacheBench 请求统计
- `cache_size_final.txt` 最终缓存对象数量

### 3. 清理实验环境
```bash
./clean_experiment.sh
```

只会删除部署应用及生成文件，保留 Tomcat 安装目录。

---

## 📊 实验思路

通过调节参数制造三类写入/脏页模式：
1. 内存分配型 (alloc)：大量新对象 + 填充数组，触发 Eden → Survivor/Old 拷贝，写放大明显。
2. 计算型 (compute)：CPU 计算为主，较少持久对象，脏页偏低。
3. 混合型 (mix)：兼顾对象分配与计算，引入 GC 周期性写入模式。

变量影响：
- 堆越小 + 分配速率越高 → 更频繁 GC，增量快照可能出现周期性峰值。
- compute 强度增大 → CPU 使用高，但如果分配少，增量受限。
- alloc-mb × alloc-qps 近似决定每秒新对象写入字节数。
- touch GC 详细参数 (通过 --java-opts) 可对比不同垃圾收集器/调优策略对脏页的影响。

对比多组 (heap × mode × alloc-qps × compute-n) → 建立应用内存/CPU 行为与快照增量大小相关性曲线。

---
## 🟢 极简模式（新增场景 alloc | compute | mix）
专注“运行时长 + 写入特征”，快速对比不同脏页模式：
```bash
# 以内存写入为主（高分配+修改）
./run_simple_experiment.sh --duration 180 --scenario alloc
# 以 CPU 计算 / GC 较少新写入为主
./run_simple_experiment.sh --duration 180 --scenario compute
# 混合（默认）
./run_simple_experiment.sh --duration 180 --scenario mix
```
场景说明：
- alloc：每轮分配 4MB 并 mutate 2MB，持续写入新对象与修改已有对象。
- compute：主要执行 compute；较少新对象分配 → 脏页较低，更关注指令缓存和少量元数据更新。
- mix：少量分配 + mutate + 适度 compute，脏页中等且周期性。

公共特性：
- MAX_ENTRIES=50 限制保持内存上界；不会失控膨胀。
- 日志目录 >200MB 自动提前停止。
- 可选 `--heap` 调整堆大小测试 GC 对脏页影响。

关键参数：`--duration`、`--scenario alloc|compute|mix`（默认 mix）。

前置条件说明：
| 场景 | 必需文件/状态 | 如何获得 | 备注 |
|------|----------------|----------|------|
| alloc / compute / mix | 已生成 demo 应用 Jar | `./prepare_app.sh` (会自动 mvn package) | 首次 simple 会再构建一次缓存依赖 |
| 可选端口固定 | 指定端口未被占用 | 传 `--port <P>` | 默认随机 8100+ |

快速示例：
```bash
./prepare_app.sh
./run_simple_experiment.sh --duration 300 --scenario mix --heap 512
```

### ⏱️ 按迭代次数模式（新）
固定迭代数 (alloc/compute/mix) 衡量总时间：
```bash
./run_simple_iterations.sh --iterations 200 --scenario mix --heap 512
./run_simple_iterations.sh --iterations 150 --scenario alloc --heap 512
```
可选：`--sleep 0` 去除迭代间歇。
参数：`--iterations`、`--scenario`、`--heap`、`--sleep`。
日志：`logs/simple_iterations.log` 含 `elapsed_seconds` 与平均迭代耗时。

---

## 📂 项目结构

```
springboot-snapshot-experiment/
├── install.sh
├── prepare_app.sh
├── run_experiment.sh
├── clean_experiment.sh
├── workdir/
├── logs/
└── README.md
```

---

## 📝 许可证
MIT License
