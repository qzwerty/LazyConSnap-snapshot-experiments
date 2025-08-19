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
./clean_7zip_outputs.sh
```
只会删除压缩包和解压目录，保留输入文件。
---
## 📊 实验思路
- **压缩**：脏页较少，快照增量文件小。  
- **解压**：脏页大量生成，快照增量文件大。  
对比两种情况，可以直观验证 **快照增量文件大小 ~ 内存脏页写入强度** 的关系。  
---
## 📂 项目结构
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
