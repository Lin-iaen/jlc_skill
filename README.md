# jlc_skill

面向嘉立创 EDA 专业版的硬件开发工具 / AI Skill 实验仓库。当前阶段先建立可复现的 Git 与官方 CLI 工具链，具体参赛选题尚未确定。

## 获取仓库

```powershell
git clone --recurse-submodules https://github.com/Lin-iaen/jlc_skill.git
cd jlc_skill
```

已有工作副本请执行：

```powershell
git submodule update --init --recursive
```

## 官方 CLI Skill

官方 Skill 以 Git 子模块固定在 `.agents/skills/easyeda-cli`，来源为 [easyeda/easyeda-cli-skill](https://github.com/easyeda/easyeda-cli-skill)。保留上游内容和许可证，不直接修改子模块。CLI 属于嘉立创 EDA 专业版桌面客户端，不是独立的 npm 包。

## 环境要求

- Git；Windows PowerShell 5.1（运行上游检测器）。
- PowerShell 7（运行本仓库工具脚本）。
- 嘉立创 EDA 专业版桌面客户端；以本机 `--help` / `doc` 为 API 权威。
- Node.js / Python 为后续开发的可选工具，CLI 本身不依赖它们。

## 开发约定

- 开发从本仓库立项开始，持续保留真实的 Commit / PR 记录。
- 不提交账号令牌、密码、`.env`、本机路径配置、运行日志或私人 EDA 工程。
- CLI 测试只操作自己创建的会话，不关闭用户窗口、不切换全局运行模式。
- 初始化记录不代表已实现硬件设计、PCB、BOM 或制造文件导出。

## 参赛话题

#嘉立创EDA AI生态热身赛
