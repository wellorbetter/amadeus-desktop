# 外观、身份和助手能力

外观只改变显示。选择完整预设时才会一起更改称呼与表达方式。预设中的虚构经历不能成为用户事实，原有授权独立管理。模型资源由用户自行提供，缺少资源时仍可打开设置与文字对话。

| 模块 | 行为 | 实施与验证 |
| --- | --- | --- |
| AM-01 | [先预览，再应用](preview/SPEC.md) | [计划](preview/PLAN.md) |
| AM-02 | [只切换外观，保留同一位助手](appearance/SPEC.md) | [计划](appearance/PLAN.md) |
| AM-03 | [按需一起切换名字、说话方式和外观](persona/SPEC.md) | [计划](persona/PLAN.md) |
| AM-04 | [换形象后继续同一条获授权的跟进](../services/shared_step/SPEC.md) | [计划](../services/shared_step/PLAN.md) |
| AM-05 | [模型缺失时保留设置和桌面对话入口](recovery/SPEC.md) | [计划](recovery/PLAN.md) |
| AM-06 | [可选的本机语音交互](../voice/SPEC.md) | [计划](../voice/PLAN.md) |

在应用根目录执行 `node test/appearance_preview.cjs`，以合成画布检查预览状态与缩放。执行 `flutter test --no-pub` 检查配置、组件与授权。两者均无法确认真实桌面渲染、听写或音频设备行为。主动提示的发送条件见[提醒策略](../agent_policy/README.md)。

[桌面互动动作与减少动态效果](../companion/README.md)

[衣柜与本机服装包](../wardrobe/README.md)
