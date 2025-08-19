# MySQL OLTP Snapshot Experiment
基于 **sysbench MySQL OLTP (读写/只读)** 的基准，通过调节线程数、表规模、只读/读写模式，控制事务与数据写入强度，观测虚拟机快照增量文件大小变化。
---
## 📋 环境要求
- Ubuntu 16.x
- MySQL Server 5.7+/8.x（apt 默认版本）
- `sysbench` 基准工具
- `time` 统计资源
---
## 📦 安装
```bash
git clone https://github.com/<your-username>/mysql-oltp-snapshot-experiment.git
cd mysql-oltp-snapshot-experiment
chmod +x *.sh
./install.sh
```
---
## 🧪 数据准备
```bash
./prepare_mysql_oltp.sh --tables 16 --table-size 100000
```
参数说明：
- `--tables` 表数量 (并行分区扩大工作集)
- `--table-size` 每表行数 (增大数据量)
- `--engine` 存储引擎 (默认 InnoDB，可切换 MyISAM 观察写放大差异)

数据准备只需要执行一次（修改参数需重新 prepare）。
---
## 🚀 运行实验
读写混合：
```bash
./run_mysql_oltp_experiment.sh --threads 32 --time 120
```
只读：
```bash
./run_mysql_oltp_experiment.sh --threads 32 --time 120 --readonly
```
高写入压力（更大表 + 更多线程）：
```bash
./run_mysql_oltp_experiment.sh --threads 64 --time 180 --tables 32 --table-size 200000
```
核心参数：
- `--threads` 并发线程数 → 影响事务速率
- `--time` 运行时长 (秒)
- `--readonly` 切换到只读脚本减少写入
- `--tables` / `--table-size` 控制数据集大小（缓存命中 vs 页分裂）
- `--engine` InnoDB / MyISAM 对比写放大与脏页行为

日志：`logs/sysbench_*.log` 含 `/usr/bin/time -v` 与 sysbench 输出，脚本末尾提取吞吐 & 延迟摘要。
---
## 📊 实验思路
- 只读模式：主要缓存查找 + MVCC 读取，脏页少 → 增量快照小。
- 读写混合：UPDATE / INSERT / DELETE 产生 redo/undo、页分裂 → 脏页显著增加。
- 增大线程 + 数据集：放大竞争与缓存 miss，更多页修改 → 快照增量进一步扩大。

通过不同配置矩阵 (线程 × 只读/读写 × 表规模 × 引擎) 对比增量文件，建立 **事务写入强度 ↔ 快照增量** 关联曲线。
---
## � 极简模式
```bash
# 写入为主（更新 + 少量插入）
./run_simple_experiment.sh --duration 180 --scenario write-heavy
# 只读查询
./run_simple_experiment.sh --duration 180 --scenario read-only
```
`write-heavy`：UPDATE + 偶发 INSERT + SELECT 混合；`read-only`：仅 SELECT。
参数：`--duration`、`--scenario write-heavy|read-only`。
---
## �📂 项目结构
```
mysql-oltp-snapshot-experiment/
├── install.sh
├── prepare_mysql_oltp.sh
├── run_mysql_oltp_experiment.sh
├── clean_mysql_oltp_outputs.sh
├── logs/
└── README.md
```
---
## 📝 许可证
MIT License
