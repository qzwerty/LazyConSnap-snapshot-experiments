# mplayer Snapshot Experiment
基于 **mplayer 媒体解码/读取** 的实验，通过控制播放/解码/纯读取模式与循环次数，制造不同强度的 **内存脏页与缓存命中差异**，用于观测虚拟机快照增量文件大小。
---
## 📋 环境要求
- Ubuntu 16.x（建议，与 7zip 实验一致）
- Bash shell
- 软件包：
  - `mplayer`
  - `time`
  - `wget` (可选，用于下载媒体)
---
## 📦 安装
```bash
git clone https://github.com/<your-username>/mplayer-snapshot-experiment.git
cd mplayer-snapshot-experiment
chmod +x *.sh
./install.sh
```
---
## 🚀 使用流程
### 1. 准备媒体文件（可二选一）
- 下载真实媒体：
```bash
./prepare_mplayer_input.sh --url https://sample-videos.com/video123/mp4/720/big_buck_bunny_720p_1mb.mp4
```
- 生成伪媒体（仅用于 IO 压力，不是可播放视频）：
```bash
./prepare_mplayer_input.sh --count 4 --duration 300
```
会在 `workdir/media/` 下生成若干文件，并创建 `playlist.txt`。
---
### 2. 运行实验
模式说明：
- `play`：正常解码 + 音频输出（默认）
- `decode`：解码但丢弃视频输出（`-vo null`）减少 GPU / 控制脏页写入特征
- `noop`：不使用 mplayer，仅用 `cat` 读取文件，主要产生页缓存 IO，无解码脏页

示例：
```bash
# 正常播放 2 轮
./run_mplayer_experiment.sh --mode play --loops 2
# 解码丢弃输出
./run_mplayer_experiment.sh --mode decode --loops 3
# 仅文件读取比较
./run_mplayer_experiment.sh --mode noop --loops 5
```
日志位于 `logs/`，每个文件含 `/usr/bin/time -v` 的资源统计。
---
### 3. 清理中间数据
```bash
./clean_mplayer_outputs.sh
```
不会删除媒体文件，仅清理日志与缓存目录。
---
## 📊 实验思路
- `play`：音视频解码 + 缓冲，CPU 与内存写入较高 → 预期快照增量较大。
- `decode`：剥离部分输出，仍解码 → 脏页中等。
- `noop`：纯文件读取，主要是页缓存命中/读 → 脏页最少，增量文件最小。
通过不同模式与循环次数放大差异，从而验证 **快照增量 ~= 运行期间脏页写入数量/频率**。
---
## � 极简模式
```bash
# 解码场景（CPU+内存写入）
./run_simple_experiment.sh --duration 180 --scenario decode
# 纯文件读取（主要页缓存读，较低写入）
./run_simple_experiment.sh --duration 180 --scenario read
```
`decode`：完整解码丢弃视频输出；`read`：仅顺序读取片段模拟最小写入。日志 >200MB 自动停止。
参数：`--duration`、`--scenario decode|read`。

前置条件说明：
| 场景 | 必需文件 | 如何获得 | 备注 |
|------|----------|----------|------|
| decode | `workdir/playlist.txt` + `workdir/media/*` | 运行 `./prepare_mplayer_input.sh --url <媒资>` 或 `--count --duration` 生成 dummy | playlist 自动生成 |
| read   | 同上 | 同上 | 读取相同文件子集，无额外生成 |

快速示例：
```bash
./prepare_mplayer_input.sh --count 3 --duration 120
./run_simple_experiment.sh --duration 180 --scenario decode
```

### ⏱️ 按迭代次数模式（新）
一次迭代 = 针对首个媒体文件 decode 或 read：
```bash
./run_simple_iterations.sh --iterations 60 --scenario decode
./run_simple_iterations.sh --iterations 120 --scenario read
```
日志：`logs/simple_iterations.log` 含平均耗时。
参数：`--iterations`、`--scenario`。
---
## �📂 项目结构
```
mplayer-snapshot-experiment/
├── install.sh
├── prepare_mplayer_input.sh
├── run_mplayer_experiment.sh
├── clean_mplayer_outputs.sh
├── workdir/
├── logs/
└── README.md
```
---
## 📝 许可证
MIT License
