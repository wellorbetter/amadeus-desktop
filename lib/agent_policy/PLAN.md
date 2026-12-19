# AM-14 · 按紧迫性决定提醒并拆分助手提示词

[需求规格](SPEC.md)

## 实施顺序

1. 使用已确认的到期时间和负责人筛选候选。
2. 独立维护身份、画像、关系、目标、反思、回顾、主动和工作边界。
3. 将模型建议限制在授权的工具结果，发送前复核开关，保留现有免打扰。

## 验证

- A1　临近事项优先于新录入的远期事项，完成、取消及他人承诺不再催办。
- A2　主动提示复核授权与开关，普通对话不继承本机原文。
- A3　可单独检查各 SP 的装配、角色、工作边界和回顾依据。

使用虚构输入运行 `flutter test --no-pub test/agent_policy_test.dart test/attention_feedback_test.dart test/work_mode_test.dart`。系统设备和实际模型另验。

## 补充验证

按模块整理可公开的规格和计划，执行 `node test/appearance_preview.cjs`。真实桌面预览仍需独立验证。
