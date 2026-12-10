# 工具链验证记录：2026-12-11

时间以 Asia/Shanghai 为准。本记录为本机实际运行结果，不代表云端 CI 已执行。

## 环境

| 项目 | 实测值 |
| --- | --- |
| Git | 2.55.0.windows.3 |
| Windows PowerShell | 5.1.26100.10248 |
| Node.js（可选） | v24.19.0 |
| npm（可选） | 12.2.1 |
| Python（可选，本次脚本不依赖） | 3.12.10 |
| 国内版桌面客户端 / CLI | lceda-pro 4.1.128.eafc08c8 |
| 编辑器运行时语义版本 | 4.1.128 |
| CLI on PATH | true |
| doctor connected / versionMatch | true / true |
| 桥接版本 | 4.1.128.eafc08c8 |
| 模式 | ONLINE；未切换 |
| 官方 Skill 固定提交 | 0bbcd31e0903db6b4ca2db35129d8a68fea27bb0 |

本机绝对安装路径、桥接 endpoint 和 sessionId 仅保留在被忽略的 artifacts 记录中，不提交到公共仓库。

## 实际执行与结果

1. 官方 PowerShell 检测器：成功识别国内专业版，CLI 可用，无警告。
2. `--help` 与相关命令 help：发现 doctor、mode、session、open、invoke、doc、format 的实际签名。
3. `doctor` 与 `mode query`：桥接连通、版本一致，ONLINE。
4. `doc api` 查询：确认 SYS_Environment 的版本及桌面环境探测接口。
5. `doc format` 查询：确认 TDocHead / TMSheet / TSchCanvas 字段。
6. 正例：`minimal-valid.esch2` 为 `value.ok=true`，0 error / 0 warning / 1 info。info 是父原理图未包含导致的 REF_UNVERIFIABLE。
7. 反例：`missing-origin-y.esch2` 为外层 ok=true、退出码 0，但内层 value.ok=false，包含 originY 的 SCHEMA_REQUIRED。包装层正确判失败。
8. 隐藏会话：open → invoke --code-file → close --destroy，返回桌面环境 true 和语义版本 4.1.128。
9. 清理后：本次测试会话为 closed，原有 origin=user 会话保留。
10. 工具层单元检查：17 项通过，覆盖 JSON 解析、布尔 ok、空对象 / 原始值 / 空数组 / null / 缺省 value、非零退出、嵌套错误、桥接失败与 Windows argv 往返。
11. 独立只读代码复核发现两项边界问题，修复后复核无新增实质问题；再次运行完整集成测试，五项均通过，命令退出码为 0。

## 已发现并处理的问题

- 本地最初未初始化 Git：已建立 main 和 origin，配置仅仓库级的 GitHub 隐私提交身份。
- 没有 GitHub 写入认证：首次 push 被非交互认证失败挡住；未绕过认证、未索要令牌。
- 当前终端实际是 Windows PowerShell 5.1：包装层已改为兼容，无需额外安装 PowerShell 7。
- 本机默认限制脚本：通过单次进程的执行策略参数运行，未更改永久策略。
- 初版正例少 META：按真实校验结果查询 TMSheet 后补全，没有使用 lenient 或跳过 schema 掩盖错误。
- 一次探索查询 EDocType 返回 DOC_QUERY_FAILED：改为查询已发现的 EHeaderType；该不存在的类型未写入正式工具逻辑。
- Windows PowerShell 5.1 的 JSON 数组与表达式语义曾造成测试断言误判：已修复测试并通过真实 argv 往返验证。
- 独立复核发现严格模式下对空业务结果直接枚举属性会误报：改为安全命名属性查找，并新增五种合法返回值的回归测试。
- open 若已创建会话却未成功返回 sessionId，无法安全自动认领：新增创建前后只读差异核查、cleanup-recovery.json 和强制 UNVERIFIED 失败记录，避免静默跳过；不会销毁归属未知的并发会话，晚到结果仍须人工核实。

## 尚未验证

没有创建完整 `.eprj3` 硬件工程，没有使用 Source API 写入，也没有调用落盘 / 画布等待屏障；没有执行电路仿真、PCB 布线、网表 / BOM / Gerber / STEP 导出或制造验证。

这些是下一阶段具体项目开发的内容，不在此次仓库和 CLI 工具链初始化的完成声明内。
