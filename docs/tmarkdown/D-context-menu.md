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

