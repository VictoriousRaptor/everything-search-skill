# ES 调用参考

核对日期：2026-10-04。随附 ES 1.1.0.38 x64；`-argv` 自 1.1.0.37 加入。核心参数按 [官方 ES 文档](https://www.voidtools.com/support/everything/command_line_interface/) 整理，未列出的开关、别名和版本要求在该页或 `es.exe -help` 查找。查询语言由运行的 Everything 客户端决定，不由 ES 版本单独决定。

## 两种调用路径

wrapper 适合需要可靠传递中文、双引号、反斜杠的查询。保留原生 `-Query`，仅提供常用执行选项；不建立新的查询语言、不展开宏、不解析属性记录。

原生 ES 适合统计、特殊列/格式、导出、实例诊断等未覆盖选项。在当前 PowerShell 7.3+ 用 `-argv` 和 `--` 分隔查询：

```powershell
$es = Join-Path $env:USERPROFILE '.codex\skills\everything-search\scripts\es.exe'
$PSNativeCommandArgumentPassing = 'Standard'

& $es -version
& $es -argv -get-everything-version

# 用户需要总命中数时使用；不自动为每次查找重复查询。
& $es -argv -no-match-path -no-case -get-result-count -- 'ext:pdf 报告'
$LASTEXITCODE

# 元数据可直接查询；复杂转义条件仍优先用 wrapper。
& $es -argv -cp 65001 -columns 'filename;size;date-modified' -json `
    -date-format 1 -size-format 1 -no-digit-grouping -no-footer -no-highlight -no-pause `
    -no-case -no-match-path -viewport-count 20 -sort date-modified-descending -- 'ext:pdf 报告'
$LASTEXITCODE
```

调用后立即保存/检查 `$LASTEXITCODE`，不要将错误输出当作查询结果。重定向文本涉及中文时，原生 ES 的 `-cp 65001` 与当前进程的 UTF-8 输出解码须一致；wrapper 已设置编码。原生示例设置了相关行为，但其他未指定的选项仍可能来自已有 ES 设置，遇到偏差先查设置与参数。

## 核心参数

| 类别 | ES 参数 | 用法 |
| --- | --- | --- |
| 查询 | `-- <query>` | 停止开关解析，后面只作为查询数据 |
| 正则 | `-regex <pattern>` / `-r <pattern>` | 要求模式参数；不是布尔开关 |
| 匹配 | `-case`、`-whole-word`、`-match-path`、`-diacritics` | 大小写、完整单词、完整路径、音调符号；可用相应 `-no-...` 关闭 |
| 其他匹配 | `-prefix`、`-suffix`、`-ignore-punctuation`、`-ignore-whitespace` | 按任务明确启用，不默认为普通精确匹配 |
| 目录 | `-path <dir>` / `-parent <dir>` | 目录树 / 直属子项；也可写在原生查询里 |
| 类型 | `/a-d` / `/ad` | 文件 / 文件夹；其他属性按 `/a<flags>` |
| 显示窗口 | `-viewport-count <n>`、`-viewport-offset <n>` | 显示条数 / 从零开始的偏移 |
| 查询数量 | `-count <n>` / `-n <n>` | 限制结果数量，与显示窗口不同 |
| 排序 | `-sort <property>`，`-sort-ascending/descending` | 如 `name`、`path`、`size`、`extension`、`date-created`、`date-modified`；也可在属性后加 `-ascending/descending` |
| 列 | `-columns <names>` / `-add-columns <names>` | 重置 / 增加列，以分号分隔；`filename` 是完整文件路径 |
| 格式 | `-txt`、`-csv`、`-tsv`、`-json` | TXT 为路径列表，元数据列用 CSV/TSV/JSON；其他格式如 EFU/M3U 按官方文档 |
| 列表清理 | `-no-footer`、`-no-highlight`、`-no-pause` | 适合程序读取 |
| 标题/引用 | `-header` / `-no-header`、`-double-quote` / `-no-double-quote` | 按格式与解析需要选择，不混为查询引用 |
| 大小/日期 | `-size-format 1`、`-date-format 1` / `3` | 字节、ISO 日期 / UTC ISO 日期 |
| 编码 | `-cp 65001` | UTF-8 输出代码页 |
| 统计 | `-get-result-count`、`-get-total-size` | 返回数量 / 总大小，随后退出；不是路径列表 |
| 导出 | `-export-csv/json/tsv/txt <file>` | 写入指定文件；仅在任务需要导出时使用明确的输出路径 |
| 连接 | `-instance <name>`、`-ipc1/2/3` | 已知实例和协议；不要猜测实例名或盲目切换 |
| 数据库等待 | `-timeout <ms>` | 等待数据库加载，不是查询整体执行超时 |
| 版本 | `-version`、`-get-everything-version` | ES / 客户端版本；后者需要 IPC |

常见列：`filename`、`name`、`path`、`extension`、`size`、`date-created`、`date-modified`、`date-accessed`、`attributes`。其他属性及任意属性排序通常要求 Everything 1.5；属性是否索引会影响查询速度。1.4 支持的排序/列范围应按客户端版本核对。

`-viewport-count` 只限制输出，不保证查询扫描少、运行快；`-get-result-count` 才是单独的统计操作。wrapper 不自动再跑一次统计。wrapper 多列输出保留原始文本，不按行数冒充结果数；CSV/TSV 标题以及 JSON 结构应由调用方按实际输出解析。本机 ES 1.1.0.38 实测 JSON 零命中时输出空文本；先用 `IsNullOrWhiteSpace` 判断空输出，再解析有内容的 JSON，不假定一定输出 `[]`。

## PowerShell 与 ES 的引号边界

ES 1.1.0.38 的 `-search` 仍用自身三重引号解析，即使添加 `-argv` 也不会改用一般参数规则；不要把 `-argv --` 示例机械改成 `-argv -search`。实际源码会把 `-regex` 转成 `regex:` 条件，不支持 `-no-regex`。

wrapper 直接创建隐藏的 ES 进程，使用 `-no-argv` 和 `-search`，按 ES 规则把参数内的 `"` 编为 `"""`，保持反斜杠原样；没有 shell 求值。`-search` 消费完整查询参数，不把其中的查询文本再次解析为开关。`-search*` 则消费原始命令行尾部，不能直接替换。

`-argv --` 可正常处理普通条件及单个反斜杠路径，但其一般参数解析仍可能处理成对反斜杠；Windows 完整路径 PCRE 常需要 `\\`，此时用 wrapper。PowerShell 单引号只解决 shell 层引用，不能取消 ES 自己的解析层。包含原生高级参数又需复杂转义时，可按 wrapper 的直接进程传递方式构造调用，不新建查询解析器。

这些边界依据官方 [参数说明](https://www.voidtools.com/support/everything/command_line_interface/)、[变更记录](https://github.com/voidtools/ES/blob/main/Changes.txt)、[ES 源码](https://github.com/voidtools/ES/blob/main/src/es.c) 及本机 1.1.0.38 实测。其他版本变化需重新验证。

## 退出码与连接排查

| 码 | 处理 |
| --- | --- |
| 0 | 成功，可能零命中 |
| 4 | 缺少参数或参数无效，先查拼写与引用 |
| 5 | 导出文件创建失败，查目标路径与权限 |
| 6 | 未知开关，查 ES 版本及支持范围 |
| 7 | IPC 请求失败或回复无效 |
| 8 | 找不到客户端 IPC，检查客户端、实例和执行环境 |
| 9 | 仅启用 `-no-result-error` 时表示零命中 |
| 1 / 2 / 3 | 窗口类注册、窗口创建或内存失败，按官方码表诊断 |

ES 查询依赖运行中的 Everything 搜索客户端，只有 Everything Service 不够。沙箱查询失败而客户端在运行时，可能是 IPC 隔离，按现有权限流程重试只读查询。实例名不固定为 `1.5a`，使用已知运行实例的名称。

原生调用也遵循 [内容查询授权](content-search.md)，不能用原生路径绕过默认关闭正文搜索的规则。
