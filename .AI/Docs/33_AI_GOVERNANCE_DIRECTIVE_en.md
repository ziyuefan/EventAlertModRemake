<!-- EAM_DOCUMENTATION_SOURCE: zh-TW -->
# EventAlertMod AI Agent Structured XML Governance Directive Manual

> 🤖 **Authoritative XML Structured Governance Directive Designed for LLM / Agentic AI Prompt Ingestion and Zero Cold-Start Anchoring**

---

## 🧭 1. Core Definition & Technical Positioning

The **.xml governance directive** established in this specification is fundamentally distinct from the FrameXML used in World of Warcraft AddOn UI layouts:

- ❌ **Not AddOn Runtime XML**: Does not render in-game frames; not loaded by `EventAlertMod.toc`.
- ✅ **Agentic AI Governance XML**: Serves as a high-fidelity, zero-ambiguity structured directive for Large Language Models (LLMs such as Claude, Gemini Pro, Codex) and Subagent clusters. The physical XML file is maintained at [`.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml`](file:///d:/Project/AGY/EventAlertMod/.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml).

---

## 💡 2. Why Structured XML for AI Governance?

In multi-agent and cross-session collaboration, standard prose and markdown often suffer from **attention dilution (Lost-in-the-Middle), memory loss during model upgrades, and degradation of negative constraint adherence**.

Structured XML provides three decisive advantages:
1. **Hierarchical Scoping & Tag Boundaries**: Explicit tags such as `<iron_rules>` and `<secret_values_sentinel>` eliminate ambiguity and ensure strict boundary enforcement.
2. **Subtree Extraction for Subagents**: When calling `invoke_subagent`, the primary agent can extract relevant subtrees (e.g., `<secret_values_sentinel>`) and inject them directly into subagent prompts without cluttering context windows.
3. **Zero Cold-Start Continuity**: When switching model tiers or recovering from conversation truncation, ingesting `AI_GOVERNANCE_DIRECTIVE.xml` restores complete architectural awareness in milliseconds.

---

## ⚖️ 3. Decisional Matrix: When to Establish and Ingest AI Governance XML

The architecture framework delegates the timing and triggers for establishing and expanding AI governance XMLs to four distinct criteria:

| Trigger ID | Scenario | Required Action |
| :--- | :--- | :--- |
| **C1_CROSS_MODEL_CONTINUITY** | **Session Handoff / Context Window Truncation** | **Mandatory Ingestion**. When an agent experiences memory reset or starts a new session, ingesting `AI_GOVERNANCE_DIRECTIVE.xml` restores architectural alignment immediately. |
| **C2_SUBAGENT_PROMPT_INJECTION** | **Subagent Task Delegation** | **Dynamic Slicing**. Extract corresponding XML nodes based on subagent duties (including `<level3_closed_xml_ticket_standard>` for high-risk Level 3 tickets) and inject into prompts. |
| **C3_COMPLEX_MODULE_REFACTOR** | **Major Module Refactoring** | **Structured Expansion**. Update state machine and pool boundaries within `<architecture_contracts>` and issue a closed `<eam_ticket>` XML dispatch contract. |
| **C4_PROTECTED_API_INCIDENT** | **Blizzard API Change / Taint Incident** | **Immediate Lockdown**. Append forbidden operations into `<secret_values_sentinel>` as an unbreakable firewall. |
| **C5_MEMORY_DRIFT_DETECTION** | **Semantic Drift / Markdown Ambiguity** | **Hard Semantic Reset**. When context truncation or ambiguity occurs, re-ingest `AI_GOVERNANCE_DIRECTIVE.xml` as the deterministic single source of truth. |

---

## 🎯 4. Dual-Model Governance & Level 3 Closed XML Schema

- **AGY Built-in Orchestrator Precedence**: When **`Orchestrator (Neon)`** is selected in AGY, AGY's built-in dual-model orchestration takes precedence.
- **Manual Dual-Model Architecture (`2026-11-24`)**: **`Gemini 4 Neon (Extra High)`** serves as the primary planning, dispatch, and Cold-Context Drift Audit review model, paired with **`Gemini 4 Hydrogen`** dynamic thinking intensity (`LOW / MEDIUM / HIGH / XHIGH`) as execution workers. Legacy Argon/Flash model governance has been removed.
- **4-Tier Self-Routing & Reply Header**: Every user response begins with `【任務階段：＜階段名稱＞｜建議模型與檔位：Neon (Extra High) / Hydrogen (LOW / MEDIUM / HIGH / XHIGH) / Orchestrator (Neon)｜治理模式：輕量 / L1+L2 / 完整 XML】`.
- **Level 3 Closed `<eam_ticket>` XML**: Node #13 defines the complete closed schema (`<meta>`, `<scope>/<allowed_files>`, `<immutable_files>`, `<invariants>`, `<execution_plan>`, `<verification>`, `<cold_context_review>`) for high-risk core engine or multi-module refactors.

---

## 📌 5. Physical File Reference

- **Physical AI Governance XML Directive**: [`.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml`](file:///d:/Project/AGY/EventAlertMod/.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml) (`v1.6`, updated `2026-11-24`)
- **Validation**: Validated with Python `xml.etree.ElementTree` parser across all 13 top-level structural nodes (including `<dual_model_governance>` and `<level3_closed_xml_ticket_standard>`).
