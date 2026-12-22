# Templates

可直接复制使用的模板（v0.1 已完成）。复制到 `features/[<group>/...]FEATURE-NNN-<slug>/`（简记 `<feature-dir>`，`<slug>` 必填，`FEATURE-NNN` 全产品唯一）对应位置后填写；【必填】不可留空，【可选】可删除。字段与状态术语见 `docs/glossary.md`。

| 模板 | 复制目标 | 关键必填字段 |
|---|---|---|
| requirement.md | `<feature-dir>/requirement.md` | 需求范围、验收标准（AC-N）、确认记录 |
| design.md | `<feature-dir>/design.md` | 总体方案、模块与仓库划分、跨仓库契约索引 |
| task.md | `<feature-dir>/tasks/TASK-NNN.md` | Repository、Status、Owner、测试状态、变更记录 |
| session.md | `<feature-dir>/sessions/SESSION-YYYYMMDD-NNN.md` | Session ID、Current Task、Owner、Checkpoints |
| handoff.md | `<feature-dir>/handoff.md`（全 Feature 唯一） | Git Snapshot（代码仓库行完整 40 位 SHA；product-docs 行：Transfer 完成态 `SELF`、其他快照 `PENDING`，规则 H-13）、Working Tree、Transfer 记录（Pre 结果在 B Commit 内、Post 结果在审计记录） |
| review.md | `<feature-dir>/reviews/REVIEW-TASK-NNN-m.md` | 审查对象 SHA、逐条 AC 核对、结论 |
| delivery.md | `<feature-dir>/delivery.md` | 验收结果、未解决问题、交付状态 |
