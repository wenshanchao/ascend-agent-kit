# ascend-agent-kit

让一台新主机上的 Claude Code 具备 vllm-ascend 远端验证能力的最小集合：
把未推送的分支同步进自己的 NPU 容器，按 CI 的方式跑受影响的 UT（两条 vLLM lane），
只在空闲芯片上跑 NPU 冒烟，并分析 profiler 数据。

The minimum a fresh Claude Code host needs to verify vllm-ascend changes on a
remote Ascend NPU machine.

## 组成

| 部分 | 内容 | 来源 |
| --- | --- | --- |
| `skills/ascend-remote-verify/` | 验证流程和规则（`SKILL.md`）+ 4 个脚本 | 本仓库 |
| npu-top 0.3.0 | 查看机器上谁占着芯片；Claude 通过 MCP 调用 | [mindie-agent/npu-top](https://github.com/mindie-agent/npu-top)（MIT），固定版本 |
| `patches/npu_top_probe_timeouts.py` | 给 npu-top 采集脚本里的 `df`/`findmnt` 加 5 秒超时，防止 NFS 卡住拖死整轮采集；`.patch` 文件是同一改动的 diff，供查看 | 本仓库 |
| mindie-profiler 0.5.0 | 按 step 统计 Ascend profiling 数据，输出 JSON | [mindie-agent/profiler](https://github.com/mindie-agent/profiler)（MIT），固定版本 |

刻意不包含：
- **mindie-agent 插件**：验证流程只用到 Bash（`ssh` + `docker exec`）和 npu-top。
- **机器地址、账号、密钥、密码**：只给示例（`examples/`），真实值留在本机。

## 安装

需要 [uv](https://docs.astral.sh/uv/)、`git`、`ssh`。Windows 用 Git Bash 执行。

```bash
git clone https://github.com/wenshanchao/ascend-agent-kit.git
```

```bash
cd ascend-agent-kit && ./install.sh
```

`install.sh` 可以重复执行。它会：用 uv 安装固定版本的 npu-top 和 mindie-profiler，
打上 npu-top 补丁，再把 skill 复制到 `~/.claude/skills/`（设置了 `CLAUDE_CONFIG_DIR` 时用它）。

之后手动做三件事：

**1. SSH。** 把 NPU 机器写进 `~/.ssh/config`，参考 `examples/ssh_config.example`。
脚本全部使用 `BatchMode=yes`，所以必须配好免密登录。

**2. npu-top 服务。** 按 `examples/npu-top-inventory.example.json` 写一份机器清单，
再按 `examples/verify.env.example` 设置 `MINDIE_TOP_*` 变量，然后让 `npu-top serve`
常驻后台（Windows 计划任务、systemd 用户服务或 launchd 均可）：

```bash
npu-top serve
```

**3. 注册 MCP：**

```bash
claude mcp add --scope user npu-top -e MINDIE_TOP_URL=http://127.0.0.1:8788 -- npu-top mcp
```

重启 Claude Code，MCP 和 skill 才会生效。

## 使用

先设置 `examples/verify.env.example` 里的变量（或者在对话里告诉 Claude），然后说：

> 用 ascend-remote-verify 验证 vllm-ascend 的 `<分支>`，UT 只跑 `<测试文件>`。

Claude 会依次：同步分支、核对完整 SHA、跑两条 lane 的 UT、检查芯片是否空闲；
有空闲芯片才跑 NPU，没有就报告"等卡"并停下。

## 确认迁移成功

在新主机上开一个新会话，挑一个已经在旧主机上验证过的提交，
只给出分支名和测试文件，看它能否独立复现同样的通过数。
复现不了，卡住的那一步就是这个仓库还缺的东西。

## 升级

npu-top 或 mindie-profiler 升级版本时：改 `install.sh` 里的版本号，
再重新执行。如果 npu-top 改了采集脚本、补丁对不上，`install.sh` 会报错停下，这时更新 `patches/npu_top_probe_timeouts.py`。

## License

MIT
