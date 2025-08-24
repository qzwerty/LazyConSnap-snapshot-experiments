# 7zip Snapshot Experiment
基于 **7zip 压缩/解压** 的实验，用于产生不同规模的 **脏页写入**，观测虚拟机快照增量文件大小的变化。
---
## 📋 环境要求
- Ubuntu 16.x（已验证）  
- Bash shell  
- 软件包：
  - `p7zip-full`
  - `time`
---
## 📦 安装
```bash
git clone https://github.com/<your-username>/7zip-snapshot-experiment.git
cd 7zip-snapshot-experiment
chmod +x *.sh
./install.sh
```
---
## 🚀 使用流程
### 1. 准备输入文件（只需一次）
```bash
./prepare_7zip_input.sh --size 4096
```
会在 `workdir/` 下生成一个 4GB 的输入文件 `bigfile.img`。
---
### 2. 运行实验
- 压缩 + 解压（默认）  
```bash
./run_7zip_experiment.sh --mode both
```
- 仅压缩  
```bash
./run_7zip_experiment.sh --mode compress
```
- 仅解压  
```bash
./run_7zip_experiment.sh --mode decompress
```
日志会保存在 `logs/` 中，压缩包和解压目录会在 `workdir/` 里生成。
---
### 3. 清理中间文件
```bash
# 默认：删除压缩包与解压目录
./clean_7zip_outputs.sh
# 仅删解压目录，保留压缩包
./clean_7zip_outputs.sh --keep-archive
# 仅删压缩包，保留解压目录
./clean_7zip_outputs.sh --keep-decompressed
# 专用：只删解压目录（等价于 --keep-archive）
./clean_7zip_decompressed.sh
```
输入原始文件 `bigfile.img` 始终保留。
---
## 📊 实验思路
- **压缩**：脏页较少，快照增量文件小。  
- **解压**：脏页大量生成，快照增量文件大。  
对比两种情况，可以直观验证 **快照增量文件大小 ~ 内存脏页写入强度** 的关系。  
---
## � 极简模式（仅持续写入）
如果只想用一个时长参数制造稳定脏页，可使用新增脚本：
```bash
# 解压场景（高写入 / 文件展开）
./run_simple_experiment.sh --duration 180 --scenario decompress
# 压缩场景（CPU/写入相对较少）
./run_simple_experiment.sh --duration 180 --scenario compress
```
实现方式：
- decompress：循环 解压 -> 读取部分 -> 删除展开目录
- compress：循环 拷贝输入片段 -> 压缩 -> 读取部分归档 -> 删除临时文件
磁盘占用恒定；脚本检测 `logs/` 超过 200MB 提前退出。

前置条件说明：
| 场景 | 必需文件 | 如何获得 |
|------|----------|----------|
| decompress | `workdir/bigfile.7z` | 先 `./prepare_7zip_input.sh --size 1024` 生成 `bigfile.img`，再 `./run_7zip_experiment.sh --mode compress` 或 `7z a workdir/bigfile.7z workdir/bigfile.img` |
| compress   | `workdir/bigfile.img` | `./prepare_7zip_input.sh --size 1024` |

快速完整示例：
```bash
# 生成原始文件 + 压缩包，再进入 180 秒解压简单场景
./prepare_7zip_input.sh --size 1024
./run_7zip_experiment.sh --mode compress   # 产生 workdir/bigfile.7z
./run_simple_experiment.sh --duration 180 --scenario decompress
```
如果仅想做 compress 简化场景：
```bash
./prepare_7zip_input.sh --size 1024
./run_simple_experiment.sh --duration 180 --scenario compress
```
磁盘占用恒定；脚本检测 `logs/` 超过 200MB 提前退出。
参数：
- `--duration` 运行秒数
- `--scenario` decompress | compress
需先准备输入文件与初始压缩包：`prepare_7zip_input.sh` + `run_7zip_experiment.sh --mode compress`。
> 注意：`decompress` 没有自动创建缺失的 `bigfile.7z`，若未事先压缩会直接报错退出。`compress` 场景只需要 `bigfile.img`。

### ⏱️ 按迭代次数模式（新）
用于测量固定操作次数的总耗时与每次平均耗时：
```bash
# 解压 50 次
./run_simple_iterations.sh --iterations 50 --scenario decompress
# 压缩 80 次
./run_simple_iterations.sh --iterations 80 --scenario compress
```
日志：`logs/simple_iterations.log`，末尾含 `elapsed_seconds` 与 `avg_sec_per_iter`。
迭代定义：
- decompress：解压 -> 读取 10MB -> 清理
- compress：复制 -> 压缩 -> 读取 10MB -> 清理
参数：`--iterations`、`--scenario`。
---
## �📂 项目结构
```
7zip-snapshot-experiment/
├── install.sh
├── prepare_7zip_input.sh
├── run_7zip_experiment.sh
├── clean_7zip_outputs.sh
├── workdir/
├── logs/
└── README.md
```
---
## 📝 许可证
MIT License
