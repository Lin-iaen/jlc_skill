# 工具链与复现说明

## 组成

| 工具 | 用途 | 必需性 |
| --- | --- | --- |
| Git | 本地历史、远程关联、上游 Skill 子模块锁定 | 必需 |
| Windows PowerShell 5.1 | 官方检测器和本仓库脚本 | 必需 |
| 嘉立创 EDA 专业版桌面客户端 | 内置 CLI、API 文档、校验器、编辑器桥接 | 必需 |
| Node.js | 工具层可选 Windows argv 往返检查；后续 JS 开发 | 可选 |
| Python | 当前工具链不使用；可供后续数据处理 | 可选 |

没有为占位安装 npm 包、MCP 服务、仿真器或其他尚无实际需求的依赖。官方 CLI 直接调用桌面客户端，不另装未知来源的同名 CLI。

## 安装与检测

1. 手动安装官方桌面版，且至少 4.1.70。客户端升级及首次 GUI 登录由用户完成。
2. `git submodule update --init --recursive` 获取固定版本的官方 Skill。
3. 运行 README 的 bootstrap 命令。安装探测每次从官方检测器开始，不硬编码安装路径。
4. 检查 doctor：`connected=true` 且 `versionMatch=true`；读取 `mode query`。

如果检测出多个发行版，脚本停止并要求明确选择，不混用国内版和国际版。检测失败或版本不兼容也会停止，不自动下载替换客户端。

## 本机帮助是接口权威

以官方检测器返回的 `executable` 调用：

```powershell
& $cli --help | Out-String
& $cli open --help | Out-String
& $cli invoke --help | Out-String
& $cli session close --help | Out-String
& $cli doc api --search getEditorCurrentVersion | Out-String
& $cli doc api --class-name SYS_Environment --method-name getEditorCurrentVersion | Out-String
& $cli doc format --class-name TDocHead | Out-String
& $cli doc format --class-name TMSheet | Out-String
& $cli doc format --class-name TSchCanvas | Out-String
```

不要无条件输出整个 API / format 命名空间。查询顺序为关键词、类、方法。升级客户端后重新发现命令和签名。

## PowerShell 输出与参数

Windows 下直接赋值 `$x = & $cli ...` 可能得不到该 GUI 可执行文件的标准输出。交互查询可用 `| Out-String`；本仓库包装层使用 `ProcessStartInfo` 同时捕获 stdout / stderr，UTF-8 解码并设置进程等待上限。

Windows 参数按命令行引号与反斜杠规则转义，单元测试实际通过 Node 接收空字符串、空格、引号、尾随反斜杠、JSON 与换行参数。长 JavaScript 使用 `--code-file`，不塞入命令行。

脚本执行策略使用 `powershell -NoProfile -ExecutionPolicy Bypass -File ...`，不写入永久策略。脚本源代码仅包含 ASCII，避免 Windows PowerShell 5.1 将无 BOM UTF-8 中文误读；中文文档仍为 UTF-8。

## 三层成功判定

1. 进程退出码必须为 0。
2. JSON 外层 `ok` 必须为布尔值且为 true。
3. 若 `value.ok` 存在且为 false，默认视为业务或校验失败。

格式反例测试是唯一显式允许 `value.ok=false` 的场景，且必须额外断言错误为 `SCHEMA_REQUIRED`、字段为 `originY`。`invoke` 内部操作仍须主动检查业务值；外层成功只表示 JavaScript 执行完毕。

## 会话与运行模式安全

测试先记录现有会话，再执行 `open --headless true`，仅操作自己得到的 sessionId。无论调用成功或抛错，都通过 finally 执行 `session close --session <id> --destroy`，再核实该会话关闭且原用户会话仍存在。

不执行 `stop`、`abort`、`activate`，不切换全局模式，不对用户原窗口调用编辑操作。若 open 在返回 sessionId 前异常中断，脚本会只读比较创建前后的会话列表，写入 `cleanup-recovery.json` 并明确标记 cleanup UNVERIFIED、整体失败。不能凭时间或新旧列表就认定会话归属，因此不自动关闭可疑新会话；应先核对日志和 `session list`，防范晚到结果，不要盲目重试。如果 invoke 超时，编辑器端代码可能继续执行；不得把客户端进程超时理解为远端操作已撤销。

当前为 ONLINE，未创建或写入任何硬件工程。文件系统工程根目录 API 在当前本机文档中标为仅半 / 全离线有效，因此未强行调用或修改运行模式。

## 后续工程写入验证

正式选择电路 / 工具题目后，再明确工程名称、路径和导出范围。应先查询合法工程根目录，再创建测试工程；原理图优先 Source API，并分别等待落盘屏障和画布一致性屏障。验证应包含磁盘工件、网表 / DRC，以及真实导出结果，不以 CLI 外层成功代替电气正确性。

当前 fixtures 仅用于格式检查，缺少父原理图的孤立样例会有 `REF_UNVERIFIABLE` info，不能直接宣传为可生产的电路工程。

## 远程认证

远程使用 HTTPS，不在 remote URL 中嵌入令牌。当前没有可用于写入远程的 GitHub 认证，首次非交互推送已明确失败；本地提交不受影响。用户自行在可信终端完成 Git Credential Manager 登录后执行：

```powershell
git push -u origin main
```

不要把 PAT 发给 Agent，也不要创建含密钥的仓库配置。

## CI 边界

Windows 托管 CI 使用只读仓库权限，运行源码语法检查和工具层单元测试。桌面客户端、GUI 登录与本地桥接不在托管环境中，集成测试只能在已安装 EDA 的受控本机运行。CI 未执行之前不得称其已通过。
