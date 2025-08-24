# MySQL OLTP Snapshot Experiment - 修复版

基于你原始工作的 `mysql_loads` 脚本，我已经完全重写了 `mysql-oltp-snapshot-experiment` 目录中的关键脚本，确保它们能够正确工作。

## 🔧 主要修复

### 1. 修复的脚本
- `prepare_mysql_oltp.sh` - 基于 `mysql_loads/mysql_prepare.sh` 重写
- `run_mysql_oltp_experiment.sh` - 基于 `mysql_loads/mysql_workload.sh` 重写  
- `run_simple_experiment.sh` - 简化版本，直接使用sysbench
- `cleanup_mysql_data.sh` - 新增，基于 `mysql_loads/mysql_cleanup.sh`

### 2. 关键改进
- **兼容性**: 优先使用 sysbench 0.4.x 语法（`--test=oltp`），与你的Ubuntu 16环境兼容
- **错误处理**: 增强了连接检查和错误提示
- **工作负载**: 采用你原始脚本中证明有效的4阶段工作负载模式
- **日志记录**: 改进了性能摘要提取和日志格式

## 🚀 使用方法

### 1. 准备数据库
```bash
# 使用与原始脚本相同的参数
./prepare_mysql_oltp.sh --tables 16 --table-size 100000 --threads 10
```

### 2. 运行完整实验（推荐）
```bash
# 读写混合工作负载（4个阶段，类似原始mysql_workload.sh）
./run_mysql_oltp_experiment.sh --threads 4 --time 90

# 只读工作负载
./run_mysql_oltp_experiment.sh --threads 4 --time 90 --readonly
```

### 3. 运行简单实验
```bash
# 写入为主的工作负载
./run_simple_experiment.sh --duration 180 --scenario write-heavy --threads 4

# 只读工作负载  
./run_simple_experiment.sh --duration 180 --scenario read-only --threads 4
```

### 4. 按迭代次数模式（新增）
用于测量固定操作次数的总耗时与每次平均耗时：
```bash
# 写入为主的工作负载 - 执行 50 次迭代
./run_simple_iterations.sh --iterations 50 --scenario write-heavy --threads 4

# 只读工作负载 - 执行 100 次迭代
./run_simple_iterations.sh --iterations 100 --scenario read-only --threads 4
```
迭代定义：
- **write-heavy**: 每次迭代执行 500 个写操作（UPDATE/INSERT/DELETE + SELECT）
- **read-only**: 每次迭代执行 1000 个读操作（SELECT）

日志：`logs/simple_iterations.log`，末尾包含总耗时、平均每次迭代耗时、总操作数、平均每秒操作数等指标。

参数说明：
- `--iterations`: 执行的迭代次数
- `--scenario`: write-heavy | read-only
- `--threads`: 并发线程数（默认4）
- `--readonly-ops`: 每次读迭代的操作数（默认1000）
- `--write-ops`: 每次写迭代的操作数（默认500）

### 5. 清理数据
```bash
# 清理所有测试数据和日志
./cleanup_mysql_data.sh --db sbtest -y
```

## 📊 工作负载特点

### 完整实验模式 (`run_mysql_oltp_experiment.sh`)
基于你原始的 `mysql_workload.sh` 的4阶段设计：
1. **阶段1**: 只读操作 (20,000 requests)
2. **阶段2**: 读写混合 (10,000 requests)  
3. **阶段3**: 额外只读 (5,000 requests)
4. **阶段4**: 最终读写 (5,000 requests)

### 简单实验模式 (`run_simple_experiment.sh`)
- **write-heavy**: 读写混合，UPDATE/INSERT/SELECT
- **read-only**: 纯查询操作

### 迭代次数模式 (`run_simple_iterations.sh`)
- **write-heavy**: 每次迭代500个写操作，测量固定工作量耗时
- **read-only**: 每次迭代1000个读操作，测量固定工作量耗时

## 🔍 与原始脚本的对应关系

| 新脚本 | 原始脚本 | 说明 |
|--------|----------|------|
| `prepare_mysql_oltp.sh` | `mysql_prepare.sh` | 数据库和表准备 |
| `run_mysql_oltp_experiment.sh` | `mysql_workload.sh` | 主要工作负载测试 |
| `run_simple_experiment.sh` | - | 基于时间的简单场景测试 |
| `run_simple_iterations.sh` | - | 基于迭代次数的固定工作量测试 |
| `cleanup_mysql_data.sh` | `mysql_cleanup.sh` | 数据清理 |

## 🐛 故障排除

### ERROR 1698 权限问题
```bash
./fix_error_1698.sh
```

### 检查sysbench版本
```bash
sysbench --version
sysbench --help | grep -A 10 "Available tests"
```

### 手动验证数据库
```bash
mysql -uroot -e "USE sbtest; SHOW TABLES; SELECT COUNT(*) FROM sbtest1;"
```

## 📈 性能输出

修复后的脚本会输出：
- 每阶段执行时间和退出代码
- 总执行时间（纳秒精度）
- 性能摘要（TPS、延迟等）
- 详细日志文件路径

所有日志保存在 `./logs/` 目录中，格式：`sysbench_YYYYMMDD_HHMMSS.log`

## ⚡ 快速开始

### 基于时间的测试（传统方式）
```bash
# 1. 准备环境
./prepare_mysql_oltp.sh

# 2. 运行测试
./run_mysql_oltp_experiment.sh --threads 4 --time 90

# 3. 查看结果
ls -la logs/
```

### 基于迭代次数的测试（论文降速分析推荐）
```bash
# 1. 准备环境
./prepare_mysql_oltp.sh --tables 16 --table-size 100000

# 2. 运行固定工作量测试
./run_simple_iterations.sh --iterations 50 --scenario write-heavy --threads 4

# 3. 查看性能指标
tail logs/simple_iterations.log
```

迭代次数模式的优势：
- **一致性**: 每次测试相同的操作数量，消除时间变化影响
- **可比性**: 不同配置下完成相同工作量的时间对比
- **降速分析**: 直接计算 `avg_sec_per_iter` 的变化百分比

这个修复版本应该能够在你的Ubuntu 16环境中正确运行，因为它使用了与你原始工作脚本相同的语法和逻辑。
