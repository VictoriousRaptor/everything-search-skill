---
name: everything-search
description: "在 Windows 上通过 es.exe 定位本地文件和文件夹。跨目录查找未知位置的文件，或按名称、路径、扩展名、日期、大小筛选时自动使用，无需点名 Everything；仓库内源码检索使用 rg，内容查询仍须用户明确要求。"
---

# Everything 文件搜索

使用 Everything 索引定位本地文件，默认只查名称、路径和元数据。跨目录查找未知位置的文件，或按名称、路径、扩展名、日期、大小筛选时自动使用本技能，无需用户明确点名 Everything、ES 或本技能。仓库内源码枚举和内容检索通常使用 rg。名称查询零命中不能自动改用内容查询。

## 选择调用方式

在当前 PowerShell 7.3+ 中执行，不嵌套启动其他 shell。随附官方 x64 ES 1.1.0.38；wrapper 的 `-EsPath` 可指定其他 ES，要求至少 1.1.0.37。Everything 搜索客户端必须运行。

- 常规查询、中文、嵌入引号或复杂路径正则：使用 `scripts/search-everything.ps1`。它只处理参数传递、UTF-8、显示窗口和错误；`-Query` 原样交给 Everything，不翻译查询语法。
- 需要 wrapper 未覆盖的统计、显示/导出参数或 IPC 诊断：直接调用同目录 `es.exe`。先读 [ES 调用参考](references/es-cli.md)，明确所用参数与版本；无需为了高级功能另写 wrapper。

根据本技能实际所在目录构造绝对路径，例如默认安装位置：

```powershell
$searchScript = Join-Path $env:USERPROFILE '.codex\skills\everything-search\scripts\search-everything.ps1'

& $searchScript -Query 'ext:pdf;docx 报告' -SearchPath 'D:\资料' -Kind Files |
    ConvertTo-Json -Depth 4

& $searchScript -Regex '^报告 \d{4}-(甲|乙)\.pdf$' -SearchPath 'D:\资料' -Kind Files |
    ConvertTo-Json -Depth 4

# 排序属性和列名使用 ES 原生名称；无需受固定枚举限制。
$result = & $searchScript -Query 'ext:pdf 报告' -SearchPath 'D:\资料' -Kind Files `
    -Sort 'date-created' -Descending -Columns 'filename;size;date-modified' -Format Csv
$result.Output | ConvertFrom-Csv
```

先遵循用户给定的目录、类型和匹配方式；范围不明时可查所有已索引位置。`-Regex` 默认匹配名称，`-MatchPath` 改为完整路径。PCRE 的反斜杠在 PowerShell 单引号字符串中保持原样。

默认返回路径对象：`Paths`、`ResultCount`、`ReachedLimit`、`EsExitCode` 等。默认最多显示 100 条，`-MaxResults` / `-Offset` 可调整窗口；达到上限不等于总命中数。`-Sort` 接受 ES 排序属性，兼容原来的 `DateModified` 写法；`-Descending` 指定倒序。`-Preview` 仅展示参数计划。

`-Columns` 用分号分隔原生列名，`-Format` 支持 `Text`、`Csv`、`Tsv`、`Json`。仅 `Text` + 单列 `filename` 解析为路径；其他组合把 ES 原始输出放在 `Output`，不解析多列、不推断条数（`ResultCount` / `ReachedLimit` 为 null，`Paths` 为空）。元数据列使用 CSV/TSV/JSON；CSV/TSV 带列标题，大小为字节、日期采用 ISO 格式。ES 零命中时可能返回空文本，解析前处理空输出；特殊格式或格式选项走原生 ES。

## 按需阅读参考

| 任务 | 参考 |
| --- | --- |
| AND/OR 优先级、分组、通配符、引用、PCRE 与修饰符 | [query-syntax.md](references/query-syntax.md) |
| 目录、类型、扩展名、日期、大小及其他函数 | [query-functions.md](references/query-functions.md) |
| ES 参数、排序/列/格式、统计、实例、引号与退出码 | [es-cli.md](references/es-cli.md) |
| 用户明确要求搜索文件内部文字 | [content-search.md](references/content-search.md) |
| 随附二进制来源、版本、哈希和许可 | [es-provenance.md](references/es-provenance.md) |

参考保存核心规则、常见用法和版本边界，并链接官方完整文档。遇到未列出的函数或参数，按对应官方页面核对，不推测语法；不要预先加载全部参考。

## 内容查询：仅按明确要求启用

只有用户明确提出“查文件内容 / 文件里包含某文字 / 正文正则”，或直接提供内容查询时，才读内容参考并使用 `-AllowContent`。开关记录调用意图，不能代替用户授权；直接 ES 也遵循相同规则。

推荐先限制目录和文件类型，但限制可写在 `-Query` 中，支持组合目录；`-SearchPath` 不是硬性要求。用户明确要求所有已索引位置时，按该范围执行并说明内容覆盖。`content*:` 可以使用，须按参考处理其消费查询尾部的规则及 ES 额外筛选的冲突。

## 可用性与结果说明

- 错误 8 表示客户端 IPC 不可达，检查运行进程、实例和执行环境；只有 Everything Service 不够。已知实例用 `-Instance`，不要假定 1.5 都叫 `1.5a`。沙箱隔离也可能导致错误 8，按现有权限流程重试只读查询。
- 错误 4/6 先查参数、版本和引号；错误 7 为 IPC 查询或回复失败。零命中是正常结果。
- `-DatabaseWaitMs` 对应 ES `-timeout`，只等待数据库加载，不是整次搜索的执行超时。长查询按工具等待机制处理，不重复提交内容查询。
- 零命中只说明当前索引和查询未命中。交付重要路径前用 `Test-Path -LiteralPath` 验证仍存在，说明条件及截断情况；普通查找不自动读取文件正文。
- 查询始终作为数据传递，禁止 `Invoke-Expression` 或拼接 shell 命令执行。

官方来源：[Everything 搜索](https://www.voidtools.com/support/everything/searching/)、[ES 文档](https://www.voidtools.com/support/everything/command_line_interface/)。
