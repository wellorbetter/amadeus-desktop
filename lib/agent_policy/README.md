# 按紧迫性决定提醒并拆分助手提示词

把近期要处理的事和日常回顾放在合适的场景，工作提醒受工作模式控制，助手人设和资料按需加载。

## 使用与约束

在 TimeTrace 人物簿中开启本机查询。生活待办还需要“允许生活待办提醒”，工作待办还需要工作模式。两类分别受助手主动开关、休眠、交互和频控限制。助手在 7 点至 23 点之间的已有提醒机会查找今天、明天、已过期或没有时间的本人承诺，优先有明确截止时间且更紧迫的事项。未确认、更改后失效、取消、对方负责和已完成的事项均不进入候选。提醒不等于定时闹钟。

提示词位于 `assets/prompts`。按用途维护 identity、user-profile、relationships、goals、memory-reflect、memory-recall、daily-review、proactive 与 work-mode。普通聊天延用用户所选对话服务及原有聊天记忆。TimeTrace 授权的原文、人物资料及行动列表只用于本机工具回答。主动工作开关关闭后，自动问候不读取历史语料。打包后通过 Flutter 资源加载，修改资源需要重新构建。

不推送未确认的判断，不自动改变工作模式、授权和关系。

## 维护

使用已确认的到期时间和负责人筛选候选。独立维护身份、画像、关系、目标、反思、回顾、主动和工作边界。将模型建议限制在授权的工具结果，发送前复核开关，保留现有免打扰。

使用合成输入执行 `flutter test --no-pub test/agent_policy_test.dart test/attention_feedback_test.dart test/work_mode_test.dart`。
