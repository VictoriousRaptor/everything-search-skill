# 明确要求时搜索内容

仅在用户要求查文件内部文字时使用本页。已明确授权就继续执行，不重复确认；普通“找文件”及名称查询零命中均不等于授权。直接提供 `content:` / `regex:content:` 等查询属于明确要求。wrapper 和原生 ES 共用此规则。

## 普通内容与正文正则

```powershell
$searchScript = Join-Path $env:USERPROFILE '.codex\skills\everything-search\scripts\search-everything.ps1'

& $searchScript -Query 'ext:txt;md content:"需要查找的完整短语"' `
    -SearchPath 'D:\资料' -Kind Files -AllowContent | ConvertTo-Json -Depth 4

# regex: 作用于正文条件。
& $searchScript -Query 'ext:txt;md regex:content:"订单号\s*[:：]\s*\d{6}"' `
    -SearchPath 'D:\资料' -Kind Files -AllowContent | ConvertTo-Json -Depth 4

# 范围也可写在原生查询中，不必传 -SearchPath。
& $searchScript -Query '<"D:\资料\" | "E:\归档\"> file: ext:txt content:订单号' `
    -AllowContent | ConvertTo-Json -Depth 4
```

推荐目录/类型/名称/日期先筛选，再搜索正文；尊重用户已经指定的范围。用户明确要求所有已索引位置时，可以该范围查询，不强制额外目录参数。未索引内容可能很慢；显示条数上限和数据库等待都不是扫描量或总执行时间限制。

待查文字包含查询运算符时用引用或字符实体。例如查 HTML 片段：`ext:txt content:"<div class=&quot:menu&quot:>"`。`&quot:` 是 Everything 实体，不是 `&quot;`；正文正则的字面双引号可用 PCRE `\x22`。把用户文字当作数据，不让它改变前面的筛选条件。

## 尾部文字查询 `content*:`

`content*:` 将其后整个查询尾部视为内容文字，可保留空格和字面双引号；`regex:content*:` 为对应正则模式。筛选条件必须放在前面，之后不能追加 AND/OR、分组结束符或其他筛选。

```powershell
# 所有筛选写进 Query，不传 -SearchPath，也不传 -Kind Files/Folders。
& $searchScript -Query 'parent:"D:\资料" file: ext:txt content*:<div class="menu">' `
    -AllowContent | ConvertTo-Json -Depth 4
```

随附 ES 1.1.0.38 的 `-path`、`-parent`、`/a-d` / `/ad` 等额外筛选会给搜索文字外加 `<...>` 分组，尾部模式可能把最后的 `>` 当成正文，造成漏命中。因此用尾部模式时，把目录和文件类型放进 `-Query`；不要同时传 wrapper 的 `-SearchPath` / 非 All 的 `-Kind`，也不要给原生 ES 传相应额外筛选。需要这些参数时改用普通 `content:"..."` 与字符实体。wrapper 允许合法尾部查询，不把它统一列为不支持，也不改写用户查询；该行为已按随附源码与客户端实测核对。

## 意图检查与覆盖

wrapper 对直接出现的 `content:`、`content*:` 和部分编码别名做保守检查，缺少 `-AllowContent` 会拒绝。这不是完整语法解析器：书签宏、替换或其他读取文件的函数仍须判断用户意图，不借它们规避规则。`-Regex 'content:abc'` 是名称正则，不读取正文。原生 ES 没有这个开关，调用方必须先确认本次任务已明确要求正文搜索。

普通文本可以直接搜索；PDF、Word 等依赖可用的 IFilter 或现有内容索引，不能保证所有格式可搜索。扫描 PDF、图片文字、压缩容器内正文可能无法命中，需要 OCR 或专用解析。Everything 1.5 的内容索引覆盖会影响查询结果与速度。零结果不能证明文件中没有该文字。

ES 返回匹配文件和所选元数据，不提供正文命中行号或片段。需要片段时，在已授权范围内对找到的文本文件用 `rg -n --fixed-strings -- '文字' '绝对路径'` 核对。

官方参考：[内容查询](https://www.voidtools.com/support/everything/searching/#content-searching)、[content: 函数](https://www.voidtools.com/support/everything/search_functions/#content)、[修饰符与尾部正则](https://www.voidtools.com/support/everything/search_modifiers/)、[字符实体](https://www.voidtools.com/support/everything/search_syntax/#character-entities)、[ES 筛选组合源码](https://github.com/voidtools/ES/blob/main/src/es.c)。
