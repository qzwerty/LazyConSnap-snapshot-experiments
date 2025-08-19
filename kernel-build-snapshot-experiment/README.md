# Linux Kernel Build Snapshot Experiment
以 **Linux 内核编译** 作为高强度 CPU + 内存写入 + 大量文件 I/O 的编译型工作负载，通过全量/增量构建、并行度、文件 touch 百分比等参数，控制脏页写入强度，观察虚拟机快照增量大小。
---
## 📋 环境要求
- Ubuntu 16.x / 任意兼容发行版
- Git & 基本构建工具
---
## 📦 安装依赖
```bash
git clone https://github.com/<your-username>/kernel-build-snapshot-experiment.git
cd kernel-build-snapshot-experiment
chmod +x *.sh
./install.sh
```
---
## 🧪 准备源码
```bash
./prepare_kernel_source.sh --version v6.1
```
参数：
- `--version` Git tag/分支，如 `v6.1` / `v5.15` / `master`
- `--no-shallow` 取消浅克隆（完整历史）
---
## 🚀 运行实验
```bash
# 单次全量构建
./run_kernel_build_experiment.sh --jobs 8
# 多次增量构建，每轮 touch 1% 源文件制造局部重编译
./run_kernel_build_experiment.sh --jobs 8 --repeat 5 --touch-pct 1
# 每轮前完全清理 (mrproper) 放大写入
./run_kernel_build_experiment.sh --jobs 8 --repeat 3 --clean mrproper
```
主要参数：
- `--jobs` 并行度 (影响 CPU/内存写入速率)
- `--repeat` 重复次数（多轮观察增量对比）
- `--touch-pct` 每轮前随机 touch 的 `.c` 文件百分比，模拟局部代码改动
- `--clean` `none|clean|mrproper` 清理级别，越彻底写入越多
- `--target` 默认 `all`，也可测试 `modules` 等特定目标

每轮输出日志：`logs/build_*.log`，以及源码目录大小 `size_after_*.txt`。
---
## 📊 实验思路
- 全量第一次构建：最大写入 → 快照增量大
- 增量构建：仅重编译被 touch 影响的子集 → 增量快照显著减小
- 提高 `--touch-pct` 或使用 `mrproper`：放大写入差异，验证快照增量与写入范围近似线性相关

通过 (并行度 × 清理级别 × touch 比例 × 重复次数) 构建矩阵，建立编译型工作负载写入与增量大小关系曲线。
---
## 🟢 极简模式（新增场景）
```bash
# 低写入（增量式）：只 touch 1% 文件并增量构建
./run_simple_experiment.sh --duration 300 --scenario incremental
# 高写入（清理+重建）：每轮 make clean 放大写入
./run_simple_experiment.sh --duration 300 --scenario clean-rebuild
```
循环步骤（incremental）：
1. 随机 touch 1% `.c` 文件
2. 增量并行编译
3. 读取若干 `.o` 触发页缓存

循环步骤（clean-rebuild）：
1. `make clean`（清除大部分目标）
2. touch 1% `.c` 文件（保持对比一致性）
3. 全量重新编译 + 读部分 `.o`

公共安全机制：日志 >200MB 停止。

参数：`--duration`、`--scenario incremental|clean-rebuild`。
---
## 🧹 清理
```bash
./clean_kernel_build_outputs.sh         # 仅清日志
./clean_kernel_build_outputs.sh --deep  # 日志 + 删除源码
```
---
## 📂 结构
```
kernel-build-snapshot-experiment/
├── install.sh
├── prepare_kernel_source.sh
├── run_kernel_build_experiment.sh
├── clean_kernel_build_outputs.sh
├── workdir/linux-src/
├── logs/
└── README.md
```
---
## 📝 许可证
MIT License
