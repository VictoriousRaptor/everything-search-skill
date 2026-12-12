# 目录与元数据函数

核对日期：2026-10-04。以下覆盖常见查找，函数列表和版本专属能力以 [官方 Search Functions](https://www.voidtools.com/support/everything/search_functions/) 为准。当前新版页面面向 1.5；旧客户端核对兼容性。函数查询可直接传给 wrapper 的 `-Query`，无需等待脚本添加对应参数。

## 名称、路径与类型

| 条件 | 用途 / 示例 |
| --- | --- |
| `ext:` | 完整扩展名；多个值用分号：`ext:pdf;docx`。文件夹没有扩展名 |
| `extension:` | 扩展名文本查询，与 `ext:` 的完整匹配不同 |
| `file:` / `folder:` | 文件或文件夹：`file: ext:txt`、`folder: 报告` |
| `parent:` | 直接父目录：`parent:"D:\资料"`，仅直属子项 |
| 带尾部分隔符的路径 | 目录及其后代：`"D:\资料\" ext:pdf`。尾部 `\` 避免匹配 `D:\资料备份` |
| `ancestor:` | 任意上级目录匹配完整路径（1.5）：`ancestor:D:\资料` |
| `path:` / `no-path:` | 在完整路径 / 名称上匹配（修饰符）：`path:报告` |
| `path-part:` | 搜索目录部分（1.5），不等于完整路径 `path:` |
| `attrib:` | 属性筛选，例如 `attrib:h`；完整属性值查官方函数表 |

也可用 wrapper `-SearchPath` 或原生 ES `-path` 限定目录树；`-Kind Files/Folders` 对应 ES `/a-d` / `/ad`。多根目录可在原生查询里显式分组：`<"D:\资料\" | "E:\归档\"> ext:pdf`，无需额外使用 `-SearchPath`。`parent:` 与目录树范围不同，不要互换。

## 比较、范围与大小

函数数值可用 `>`、`>=`、`<`、`<=`、`=`、`!=` 和 `..` 范围，例如 `size:>1048576`、`size:1024..2048`。按需要明确边界，不将相对日期或粒度匹配当作精确数值。

| 示例 | 说明 |
| --- | --- |
| `size:=1048576` | 精确等于 1048576 字节 |
| `size:>1mb` | 大于 1 MB；默认 JEDEC 单位为 1024 进位 |
| `size:1kb` | 按单位粒度匹配，通常是 1024–2047 字节；不是精确 1024 |
| `size:=1kb` | 精确 1024 字节（JEDEC 单位） |
| `metric:size:>1mb` | 公制单位，1 MB = 1000000 字节（1.5） |

需要确定字节边界时传不带单位的整数。特殊属性可能没有索引，需要读取属性而较慢。

## 日期

| 函数 | 含义 |
| --- | --- |
| `dm:` / `date-modified:` | 修改时间 |
| `dc:` / `date-created:` | 创建时间 |
| `da:` / `date-accessed:` | 访问时间 |
| `rc:` / `date-recently-changed:` | 索引记录的近期变更时间，取决于现有索引能力 |

优先用 ISO 日期，避开本地化斜杠格式：`yyyy-mm-dd`、`yyyy-mm`、`yyyy`，日期时间用 `yyyy-mm-ddThh:mm:ss`。例如：

- `dm:2026-10`：该月；`dm:2026-10-01..2026-10-04`：日期范围。
- `dm:>=2026-10-01 dm:<2026-11-01`：显式月边界。
- `dm:today`、`dm:yesterday`、`dm:thisyear`：日历常量。
- `dm:7days`：相对日期表达式；不要未经核对把它解释为精确的 168 小时窗口。

查询按客户端日期/时区和函数定义处理；需要精确时间边界时明确日期时间。其他常量、相对单位、未知日期值及版本支持查官方日期章节。

## 常见组合

```text
<报告 | 总结> ext:pdf !草稿
parent:"D:\资料" ext:txt dm:>=2026-10-01
"D:\资料\" ext:pdf;docx size:>1048576
<"D:\资料\" | "E:\归档\"> file: regex:"^报告 \d{4}.*"
```

媒体时长/尺寸、文档属性、重复项、书签宏等低频功能先查 [官方函数表](https://www.voidtools.com/support/everything/search_functions/) 与 [属性表](https://www.voidtools.com/support/everything/properties/)，确认函数名、是否需要索引和目标版本。内容函数独立见 [content-search.md](content-search.md)，默认不使用。
