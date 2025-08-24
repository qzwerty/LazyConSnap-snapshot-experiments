# FIO Random-Read Snapshot Experiment

基于 **FIO** 的随机读密集型实验，用于产生内存和磁盘 IO 活跃负载，观测虚拟机快照增量文件大小。

---

## 📋 环境要求
- Ubuntu 16.x（已验证）  
- Bash shell  
- 软件包：fio, dd

---

## 📦 安装依赖

```bash
git clone https://github.com/<your-username>/fio-snapshot-experiment.git
cd fio-snapshot-experiment
chmod +x *.sh
# FIO Snapshot Experiment
基于 FIO 的块设备 / 文件随机 IO 负载，用于产生可控的页缓存与写入活动以观测快照增量大小。
---
## 📋 环境要求
- Ubuntu 16.x
- 安装 `fio`、`time`
---
## 📦 安装
```bash
├── workdir/
cd fio-snapshot-experiment
chmod +x *.sh
./install.sh
```
---
## 🚀 常规使用
1. 准备测试文件：
```bash
./prepare_fio_input.sh --size 2048  # 2GB 文件
```
2. 运行实验（可调 iodepth / blocksize / runtime 等）：
```bash
./run_fio_experiment.sh --iodepth 32 --blocksize 4k --runtime 120
```
3. 清理：
```bash
./clean_fio_outputs.sh
```
---
## 📊 实验思路
- 随机写/读会驱动页缓存脏页与回写；随机写强于纯读。
- 通过 blocksize / iodepth / numjobs 可以控制脏页生成节奏。
---
## 🟢 极简模式（新增场景）
使用一个持续时间 + 场景选择，快速对比写放大量级差异：
```bash
# 混合：写 1s + 读 1s 循环
./run_simple_experiment.sh --duration 180 --scenario mixed
# 写偏重：连续写，iodepth 放大
./run_simple_experiment.sh --duration 180 --scenario write-heavy
```
mixed：交替 randwrite / randread，脏页产生中等并伴随缓存命中。
write-heavy：只执行 randwrite，iodepth=64 放大并发 & 写放大。
公共参数：`--duration`、`--scenario mixed|write-heavy`。
安全：日志目录 >200MB 自动提前停止；测试文件大小由准备阶段决定，不会扩容。

前置条件说明：
| 场景 | 必需文件 | 如何获得 | 备注 |
|------|----------|----------|------|
| mixed / write-heavy | `workdir/fio_test_file` | `./prepare_fio_input.sh --size 2048` | 文件大小决定基线工作集 |

快速示例：
```bash
./prepare_fio_input.sh --size 1024
./run_simple_experiment.sh --duration 180 --scenario write-heavy
```

### ⏱️ 按迭代次数模式（新）
固定迭代：
```bash
# 40 个 mixed 迭代
./run_simple_iterations.sh --iterations 40 --scenario mixed
# 100 个纯写迭代
./run_simple_iterations.sh --iterations 100 --scenario write-heavy
```
mixed 迭代=写1s+读1s；write-heavy 迭代=写1s。
日志：`logs/simple_iterations.log` 含平均耗时。
参数：`--iterations`、`--scenario`。
---
## 📂 项目结构
```
├── logs/
├── install.sh
├── prepare_fio_input.sh
├── run_fio_experiment.sh
├── run_simple_experiment.sh
├── clean_fio_outputs.sh
├── workdir/
├── logs/
└── README.md
```
---
## 📝 许可证
MIT License
