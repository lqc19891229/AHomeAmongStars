# 星海归途 · 化学实验舱 v0.1

Godot 4.6 / GDScript / Compatibility 渲染器，无第三方依赖。

## 运行
1. 解压项目。
2. 在 Godot 4.6 项目管理器中导入 `project.godot`。
3. 打开项目，按 F6（主场景）或 F5（运行项目）。

## 内容
- 5 种元素、11 种物质、5 条元素守恒反应、3 个采集地点。
- 自动采集、并行设备生产、能源与仓库限制、手动时间推进。
- 本地 JSON 存档（`user://chemistry_v1.json`），离线最多 24 小时。
- 每秒刷新 UI、每 10 秒自动存档，关闭窗口时保存。

## 结构
- `project.godot`：项目配置。
- `main.tscn`：主场景。
- `scripts/main.gd`：UI、交互与运行调度。
- `scripts/simulation.gd`：独立模拟与存档逻辑。
- `data/chemistry.json`：物质、反应、星球配置。
- `tests/simulation_test.gd`：逻辑冒烟测试。

## 测试
在项目目录运行（按本地 Godot 可执行文件名称调整）：
```sh
godot --headless --path . --script tests/simulation_test.gd
```
当前制作环境没有 Godot 可执行文件，尚未实际运行引擎或上述 GDScript 测试。

## 原型限制
- 星球切换瞬时完成，未接入航线或舰船建设。
- 能耗与速率为游戏占位值；不模拟真实压力、温度或气体分仓。
- 固定设备处理顺序，按 10 秒以内的步长推进，在线与离线结果可能存在微小步长差异。
- 使用系统字体回退；若系统缺少中文字体，需要在 Godot 中配置中文字体资源。
- 本地系统时钟用于离线结算，不包含防作弊机制。


## v0.2 基础工业材料

- 钢材：9.8 kg 铁 + 0.2 kg 碳 → 10 kg 钢材。
- 石英玻璃：5 kg 石英 → 5 kg 石英玻璃。
- 结构件：10 kg 钢材 → 1 个（10 kg）。
- 化学反应仍使用 mol；加工使用 kg/批，物品按整批制造，库存内部统一使用 kg。
- 新设备默认停用，沿用原有存档路径；旧存档缺少加工进度时自动初始化。
- 配比、能耗和速度为游戏平衡占位值；制造尚未接入舰船建设。
- 运行测试：`godot --headless --path . --script tests/simulation_test.gd`。
