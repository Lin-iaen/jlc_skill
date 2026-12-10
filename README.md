# jlc_skill

面向嘉立创 EDA 专业版的硬件开发工具 / AI Skill 实验仓库。当前阶段已建立 Git 与官方 CLI 的可复现工具链，具体参赛选题尚未确定。

## 获取仓库

```powershell
git clone --recurse-submodules https://github.com/Lin-iaen/jlc_skill.git
cd jlc_skill
```

已有工作副本请执行：

```powershell
git submodule update --init --recursive
```

## 环境与快速开始

必需：Git、Windows PowerShell 5.1、已手动安装并打开的嘉立创 EDA 专业版桌面客户端。CLI 最低版本为 4.1.70；本次实测为 4.1.128.eafc08c8。

CLI 是桌面客户端自带能力，**不是独立 npm 包**。不需要为运行 CLI 安装 Node.js、Python 或 PowerShell 7。Node.js 仅用于可选的 Windows 参数转义回归检查。

在仓库根目录运行：

```powershell
# 1. 只读检查官方 Skill、客户端、版本一致性和运行模式
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/bootstrap.ps1

# 2. 不依赖 EDA 的工具层回归测试
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-unit.ps1

# 3. 使用真实客户端运行 CLI 冒烟测试
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-cli.ps1
```

`-ExecutionPolicy Bypass` 仅用于该次 PowerShell 进程，不修改系统或用户的永久执行策略。运行记录保存于已忽略的 `artifacts/`，不提交本机路径或会话信息。

## 至少三个可运行的测试案例

| 案例 | 命令 | 预期结果 |
| --- | --- | --- |
| 工具层异常识别及参数转义 | `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-unit.ps1` | 已装 Node 时 17 项通过；未装时仅跳过可选参数往返检查 |
| 安装和桥接自检 | `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/bootstrap.ps1` | 检测成功，`connected=True`、`versionMatch=True`，输出真实运行模式 |
| 格式正反例、运行时与清理 | `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-cli.ps1` | bridge / valid-format / invalid-format / runtime / cleanup 均显示 PASS |

第三个案例包含合法与非法源记录流：合法样例应为 `value.ok=true`、零 error；故意缺少 `originY` 的反例必须返回 `SCHEMA_REQUIRED`。反例在 CLI 外层 `ok=true`、进程退出码为 0 时仍应被判定为无效。合法样例是孤立图页记录流，父原理图未包含，因此有一条 `REF_UNVERIFIABLE` 信息；这不是整工程或电气规则验证。

## 官方 CLI Skill

官方 Skill 以 Git 子模块固定在 `.agents/skills/easyeda-cli`，来源为 [easyeda/easyeda-cli-skill](https://github.com/easyeda/easyeda-cli-skill)，保留其 Apache-2.0 许可证。上游子模块不直接修改；本仓库包装层在 `scripts/`。获取仓库时请不要遗漏子模块。

需要更新上游时单独进行，并重新运行全部测试：

```powershell
git submodule update --remote .agents/skills/easyeda-cli
git diff --submodule
```

## Git 约定

- 主分支为 `main`，远程名为 `origin`。
- 开发从本仓库启动开始，持续保留真实 Commit / PR，不回填或伪造历史。
- 本仓库 Git 提交身份使用远程所有者账号名和 GitHub 隐私邮箱，仅写入 `.git/config`，不改变全局设置。
- 首次推送需要在本机完成 GitHub 认证；不把令牌写入 URL、脚本或仓库。认证完成后执行 `git push -u origin main`。

## 目录与安全边界

- `scripts/bootstrap.ps1`：环境检查。
- `scripts/test-unit.ps1`：不依赖 EDA 的回归检查。
- `scripts/test-cli.ps1`：真实 CLI 冒烟测试，使用独立隐藏会话并在 finally 中关闭。
- `tests/fixtures/`：格式正反例；`tests/runtime-probe.js`：只读运行时探针。
- `docs/toolchain.md`：工具链复现说明；`docs/verification-2026-12-11.md`：实测记录。
- `docs/acceptance.md`：当前阶段目标验收表。

不提交账号令牌、密码、`.env`、本机路径配置、运行日志或私人 EDA 工程。测试不关闭用户窗口、不执行 `stop` / `abort`、不切换全局运行模式、不修改云端项目。

## 当前限制

- 当前验证覆盖 CLI 连通、文档查询、格式检查、运行时调用及会话清理；**未验证完整电路、PCB、BOM、Gerber、Source API 写入或制造可用性**。
- 当前客户端处于 ONLINE；未为测试切换运行模式。
- GitHub 托管 CI 仅检查语法及工具层单元测试，不声称运行桌面 EDA 集成测试。
- 具体参赛功能、演示视频及模型兼容测试尚未开展；工具链初始化不等于参赛作品完赛。

## 参赛话题

#嘉立创EDA AI生态热身赛
