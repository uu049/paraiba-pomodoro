# Paraiba

一个安静、可悬浮的 macOS 番茄钟。没有提示音，也不发系统通知：切换时段时，整张悬浮窗会用**帕拉伊巴青**闪回三次，然后自动进入下一段。

![悬浮倒计时](docs/screenshots/panel-dark.png)

[English README](README.md) · [下载最新安装包](https://github.com/uu049/paraiba-pomodoro/releases/latest)

## 下载

**已构建好的安装包：** [Paraiba v1.1](https://github.com/uu049/paraiba-pomodoro/releases/latest)（Apple Silicon，macOS 14+）。下载后解压，把 `Paraiba.app` 拖进「应用程序」即可。

App 为本地 ad-hoc 签名、未公证；如果首次打开被 macOS 拦截，请右键 `Paraiba.app` → 打开。SHA-256 校验值在 Release 说明里。

## 特性

- 始终置顶的悬浮倒计时窗，会在所有桌面空间显示。
- 全自动循环：学习 → 闪回 ×3 → 休息 → 闪回 ×3 → …，直到完成设定的学习时段数。
- 分段「能量条」：一段对应一个学习时段，边学边填满；填满后变成更深、更实的强调色。
- 静音提醒：用 3 次帕拉伊巴青闪回（亮约 0.26 秒、暗约 0.18 秒）代替声音和系统通知。
- 学习时长、休息时长、总时段数均有预设，也都可以自定义。
- 浅色、深色、跟随系统三种外观。
- 可拖动并记住位置；右下角把手可把悬浮窗缩放到 75%–150%，双击恢复 100%，菜单里也有预设大小。
- 不联网、不需要账号、不申请系统权限。

## 系统要求与构建

- macOS 14 或更高，Apple Silicon（在 macOS 26.4 上实测）。
- Xcode Command Line Tools（提供 `swiftc`）。

从源码构建：

```bash
git clone https://github.com/uu049/paraiba-pomodoro.git
cd paraiba-pomodoro
./build_app.sh
open dist/Paraiba.app
```

`build_app.sh` 会生成 `dist/Paraiba.app` 和 `dist/Paraiba-v1.1.zip`；想在「应用程序」里常驻，把 `Paraiba.app` 拖进去即可。构建产物目录 `.build/`、`dist/` 不纳入版本库。脚本也负责生成图标（`REBUILD_ICON=1 ./build_app.sh` 可强制重建），并使用本地 ad-hoc 签名。

## 悬浮窗怎么用

| 操作 | 位置 / 效果 |
| --- | --- |
| 开始 / 暂停 / 继续 | 左侧圆形按钮 |
| 收起 / 展开详情 | 右侧 `⌃` / `⌄` 箭头。展开后显示当前阶段、第几段、设置入口和完整能量条 |
| 移动悬浮窗 | 按住顶部的小横条拖动；位置会自动记住 |
| 调整窗口大小 | 拖动右下角的斜向箭头，范围 **75%–150%**；双击恢复 100% |
| 打开时段设置 | 展开后右侧「设置」，或菜单栏图标 →「时段设置…」，或 `⌘,` |
| 退出 | 菜单栏图标 →「退出 Paraiba」，或 `⌘Q` |

菜单栏的计时器图标里也有「悬浮窗大小」预设：75% / 100% / 125% / 150%；主菜单的「窗口 › 悬浮窗大小」同样可以切换。

窗口大小、位置、外观和最近一次设置会被记住。**当前倒计时进度不会保存**：退出 App 会结束正在进行的这一组。

### 能量条

悬浮窗底部是按「总时段数」等分的分段进度条，每一段对应一个**学习时段**。正在进行的时段会逐渐填满，填满后会用更深、更实的强调色标成已完成；休息时已完成的学习段保持填满。全部完成后，所有段都会变成实心深色。

## 自定义时长

「学习（分钟）」「休息（分钟）」「总时段数」三行的最左侧都有 **＋**：

- 学习：默认 20 / 15 / 30 / 45 / 60，自定义范围 1–180 分钟。
- 休息：默认 5 / 10 / 15 / 20 / 25，自定义范围 1–180 分钟。
- 总时段数：默认 2 / 4 / 6 / 8 / 10，自定义范围 1–20。

点＋，输入整数并确定，新数值会加入该行选项并自动选中。非法输入会给出提示。

## 计时与提醒规则

- 「总时段数」是**学习时段的数量**。例如 4 个学习时段 = 4 段学习 + 3 次休息，顺序为：
  `学习 → 闪回 → 休息 → 闪回 → 学习 → 闪回 → 休息 → 闪回 → 学习 → 闪回 → 休息 → 闪回 → 学习 → 闪回 → 全部完成`
- 最后一段学习结束后不会再多出一次休息；完成时显示「完成」和「全部完成」。
- 学习阶段主色为蓝色，休息阶段切换为暖橙色；两种主题在浅色、深色模式下都有对应配色。
- 每次阶段结束后的提醒是**静音**的：悬浮窗整张卡片变成帕拉伊巴青并闪 3 次，随后自动切入下一段并开始计时。期间暂停按钮会暂时禁用。
- 暂停只会停止倒计时；点继续后从原来的剩余时间接着跑。完成后，左侧的圆形箭头可以用同一组设置再开一轮。

## 外观

设置窗口左上角的圆形图标可切换：**跟随系统 / 浅色 / 深色**。该选择同时作用于设置窗和悬浮窗；「跟随系统」会跟随 macOS 的当前外观。

<p>
  <img src="docs/screenshots/settings-light.png" width="420" alt="浅色设置" />
  <img src="docs/screenshots/settings-dark.png" width="420" alt="深色设置" />
</p>

## 文件结构

```
.
├── Sources/
│   ├── Models.swift        # 配置、状态机、倒计时/暂停/闪回
│   ├── Theme.swift         # 浅色 / 深色 / 帕拉伊巴青高亮配色
│   ├── SettingsView.swift  # 学习时段设置与自定义输入
│   ├── FloatingPanelView.swift
│   ├── WindowSupport.swift # 拖动、缩放把手、悬浮窗口类
│   ├── AppCoordinator.swift
│   └── main.swift
├── Tests/ModelTests.swift  # 状态机/闪回次数/暂停测试
├── Scripts/make_icon.swift
├── Resources/
├── docs/screenshots/
├── build_app.sh
├── LICENSE
├── README.md
└── README.zh-CN.md
```

运行状态机测试：

```bash
swiftc -swift-version 5 -target arm64-apple-macos14.0 \
  -module-cache-path "$PWD/.build/module-cache" \
  Sources/Models.swift Tests/ModelTests.swift -o .build/model_tests
.build/model_tests
```

测试覆盖：两段学习的完整自动循环顺序、每段三次闪回（共 9 次上升沿）、休息时第一个学习段保持填满、完成时所有能量段填满、暂停时剩余时间不变、继续后时间继续减少。

## 许可证

[MIT](LICENSE)
