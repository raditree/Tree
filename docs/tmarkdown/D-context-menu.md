# 分册 D：右键工具栏方案（含文本选区工具栏）

> 分册：主索引见 [tmarkdown-and-file-explorer-recon.md](../tmarkdown-and-file-explorer-recon.md)
> （需求总览 / 接线总图 / 拍板记录 / 任务拆分 / 门禁与范围都在主索引）。
> 日期：2026-12-07。本册只讲一件事；跨册引用写「主索引 §x」。

> 对应主索引 §3 的 T1 组（菜单统一）。M2 默认值的三个数字见分册 B。

---

## 菜单方案

### 1. D-UI｜右键工具栏（用户 2026-12-07 拍板：统一 + 加速）

新增 `lib/ui/widgets/context_menu.dart`（插座③），全站唯一入口：

```
Future<T?> showContextMenu<T>({
  required BuildContext context,
  required Offset position,
  required List<TreeMenuEntry<T>> entries,   // 不是裸 PopupMenuEntry：行高/字号/图标/快捷键提示统一在这
})

sealed class TreeMenuEntry<T> { ... }        // item(label, icon, shortcut, enabled) / divider()
```

内部固定口径（写死一处，改一处全站生效）：

| 项 | 今天（M2 默认） | 目标 | 依据 |
| --- | --- | --- | --- |
| 进场动画 | 300ms + 逐项错峰淡入 | `popUpAnimationStyle: AnimationStyle(duration: Duration(milliseconds: 90), curve: Curves.easeOut)` | SDK `popup_menu.dart:42`（`_kMenuDuration`=300ms）、`:755-757`（逐项 `Interval`）；**`PopupMenuThemeData` 没有动画字段**（`popup_menu_theme.dart` 字段表），只能每次传 |
| 行高 | 48（`kMinInteractiveDimension`，SDK `:279`） | **28** | 触屏命中尺寸用在鼠标场景就是"又大" |
| 字号 | `titleMedium`（14~16） | 13 / `height: 1.2` | 与文件树（13）同档 |
| 左右内边距 | 16（`_PopupMenuDefaultsM2.menuItemPadding`） | 10 | 配合行高收紧 |
| 菜单内边距 | 竖向 8 | 竖向 4 | 上下留白 |
| 阴影 | elevation 8 | elevation 4 + 1px `dividerColor` 描边 | "又大又丑"里一半是投影过重 |
| 圆角 | `AppRadius.sm`(6) | 保持 6 | 不变量 33 |
| 快捷键提示 | 无 | 行尾右侧灰字（`Ctrl+S`） | 与快捷键表同源（分册 C §5），省一次"按键没反应"的疑惑 |

改造点：**13 处**（清单见分册 A 的 §4）全部换成 `showContextMenu` / `TreeMenuEntry`。
8 处 `PopupMenuButton` 保留自带弹出（它有 anchor 定位），但 `itemBuilder` 内部用同款
`PopupMenuItem(height: 28)` + 同款 `popUpAnimationStyle` + 同款 `menuPadding`。

**文本选区右键也统一**（用户未反对，按默认执行）：`SelectionArea` 的 `contextMenuBuilder` 是另一套 API
（SDK `selectable_region.dart:247`），现在渲染的是 Material 桌面工具栏（150ms 淡入 + 左右各 20 内边距 +
48×48 最小按钮，SDK `text_selection.dart:1588`）。统一后需要**一个共享的 `TreeSelectionToolbar`**，
所有可选中文本的位置都接它 —— 同样是一个插座，不是每处各写一个 builder。

### 2. 实施记录（P1 已落地，2026-12-12）

**已交付**（插件仓 `2088432` + `9da79bf` + 后续 W-5 收口）：

| 件 | 位置 | 说明 |
| --- | --- | --- |
| `showContextMenu` | `ui/widgets/context_menu.dart` | 右键（弹在鼠标位置）的唯一入口 |
| `TreeMenuEntry` | 同上 | 菜单项描述：图标 / 快捷键提示 / 禁用 / 危险色 / subtitle / **selected** / **trailing** |
| `TreeMenuButton` | 同上 | 左键下拉（保留锚点定位与键盘导航）的唯一入口 |
| `buildTreeSelectionToolbar` | 同上 | 文本选区右键的统一工具栏（中文文案） |
| 13 处改造 | 见分册 A §4 | 全部收口，含产线 3 处 |
| 护栏用例 | `test/context_menu_usage_test.dart` | 扫源码禁止裸 `showMenu` / `PopupMenuButton` |

**两个值得记下的实现细节**（都不是猜的，是踩出来的）：

1. **`TreeMenuEntry` 必须支持 `selected` 与 `trailing`**。第一版只做了 label/icon/shortcut，
   结果把临时员工切换器的"正在看谁（对勾 + 主色）"和"工作中（小圆点 + 灰字）"丢了 ——
   那两件事是既有行为（用户 2026-10-03 定的），不能为了统一而删。现在：
   `selected` 把图标换成对勾并走主色，`trailing` 承载行尾徽标。
   顺带把那 60 行自定义 `_item` 删掉（功能等价，但样式归一处）。
2. **护栏用例第一版是假绿的**。最初用 `text.contains('showMenu(')` 匹配，一条都没抓到 ——
   真实代码几乎都带泛型实参（`showMenu<String>(`、`PopupMenuButton<String>(`），
   字面量里没有 `(` 紧跟其后的形态。现在用正则 `(?<![A-Za-z])showMenu(?:<…>)?\s*\(`，
   并**加了一条"扫描器自检"用例**（拿真实形态喂给正则，认不出就红）。
   教训写进用例注释：**扫描类门禁自己也要被扫一次**。

**为什么开菜单前不能 await**（改法比原计划更好）：树菜单一开始写 `await unavailableReason(...)`
判断"能不能在资源管理器里显示"，结果开菜单要多等一次 `GET /api/agents/{id}` ——
树测试直接暴露（菜单弹出前卡住）。这正是本批要治的毛病，所以改成同步版
`unavailableReasonSync()`：只读已缓存的执行器配置，**开菜单零请求**。
代价是配置还没拉过时保守置灰，但点下去会走异步路径补齐配置 ——"置灰可能保守，绝不会假装成功"。
为此 `LocalExecutorService` 新增 `isTeamConfigured()`，把"没拉过"与"拉过且没配"分开（否则会给出错的原因）。


