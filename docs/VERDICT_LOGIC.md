# VERITAS Verdict & Confidence Logic Specification

This document formally specifies the **Deterministic Verdict & Confidence Engine** in VERITAS.
The engine contains **NO LLM hallucination in verdict determination**. All verdicts (`SUPPORTED`, `CONTRADICTED`, `UNSUPPORTED`) and confidence scores ($[0.0, 1.0]$) are computed via strictly deterministic, unit-tested mathematical rules.

---

## 1. Evidence Weighting Formulation

Each retrieved evidence passage $i$ possesses three quality dimensions:
1. **Source Quality ($q_i \in [0.0, 1.0]$)**: Domain reputation, peer-reviewed vs. user-generated authority.
2. **Directness ($d_i \in [0.0, 1.0]$)**: How directly the excerpt addresses the core claim assertion.
3. **Recency Decay ($\delta_i \in [0.1, 1.0]$)**: Exponential decay based on publication age:
   $$\delta_i = 2^{-\frac{\Delta t_{\text{days}}}{t_{\text{half-life}}}}$$
   *(Default $t_{\text{half-life}} = 730\text{ days}$ / 2 years. Fallback $\delta_i = 0.85$ if no timestamp is present)*.

The effective evidence weight $w_i$ for item $i$ is:
$$w_i = q_i \times d_i \times \delta_i$$

Total Evidence Weight:
$$W_{\text{total}} = \sum_{i=1}^{N} w_i$$

---

## 2. Verdict Decision Rules

### Score Accumulation
- **Weighted Support Sum**:
  $$W_S = \sum_{i \in \text{SUPPORTS}} w_i$$
- **Weighted Contradiction Sum**:
  $$W_C = \sum_{i \in \text{CONTRADICTS}} w_i$$
- **Normalized Support Score ($S$)** and **Contradiction Score ($C$)**:
  $$S = \frac{W_S}{W_{\text{total}}} \times \min\left(1.0, \frac{W_{\text{total}}}{W_{\text{min}}}\right)$$
  $$C = \frac{W_C}{W_{\text{total}}} \times \min\left(1.0, \frac{W_{\text{total}}}{W_{\text{min}}}\right)$$
  *(Default $W_{\text{min}} = 0.50$)*.

### Configurable Thresholds
| Parameter | Symbol | Default | Description |
|---|---|---|---|
| Support Threshold | $T_s$ | $0.65$ | Minimum support score required for validation |
| Contradiction Threshold | $T_c$ | $0.65$ | Minimum contradiction score required for refutation |
| Decision Margin | $M$ | $0.20$ | Minimum lead over opposing stance |
| Minimum Weight | $W_{\text{min}}$ | $0.50$ | Minimum cumulative evidence weight required |

### Decision Algorithm
1. **Insufficient Evidence Rule**:
   $$\text{If } N = 0 \text{ or } W_{\text{total}} < W_{\text{min}} \implies \mathbf{UNSUPPORTED}$$
   *(Missing, stale, or low-quality evidence is labeled `UNSUPPORTED`, **never** "false")*.
2. **Supported Rule**:
   $$\text{If } S \ge T_s \text{ and } (S - C) \ge M \implies \mathbf{SUPPORTED}$$
3. **Contradicted Rule**:
   $$\text{If } C \ge T_c \text{ and } (C - S) \ge M \implies \mathbf{CONTRADICTED}$$
4. **Mixed / Inconclusive Fallback**:
   $$\text{Otherwise } \implies \mathbf{UNSUPPORTED}$$

---

## 3. Confidence Score Formulation

The confidence score $Score \in [0.05, 0.99]$ represents the certainty of the verdict.

### Components
1. **Evidence Strength ($c_{\text{strength}} \in [0.0, 1.0]$)**:
   $$c_{\text{strength}} = 1 - e^{-\frac{W_{\text{total}}}{1.5}}$$
2. **Source Authority ($c_{\text{authority}} \in [0.0, 1.0]$)**: Weighted average quality $q_i$ of agreeing sources.
3. **Consensus Agreement ($c_{\text{agreement}} \in [0.0, 1.0]$)**:
   $$c_{\text{agreement}} = \frac{\max(W_S, W_C)}{W_{\text{total}}}$$
4. **Directness ($c_{\text{directness}} \in [0.0, 1.0]$)**: Weighted average directness $d_i$ of relevant sources.
5. **Recency ($c_{\text{recency}} \in [0.0, 1.0]$)**: Weighted average recency decay $\delta_i$.
6. **Conflict Penalty ($P_{\text{conflict}} \in [0.0, 1.0]$)**:
   $$P_{\text{conflict}} = \min\left(1.0, \frac{2 \times \min(W_S, W_C)}{W_{\text{total}}}\right)$$

### Component Weights
| Component | Weight |
|---|---|
| Evidence Strength | 30% |
| Source Authority | 25% |
| Consensus Agreement | 20% |
| Directness | 15% |
| Recency | 10% |

### Base Score & Conflict Attenuation
$$\text{Base} = 0.30 \cdot c_{\text{strength}} + 0.25 \cdot c_{\text{authority}} + 0.20 \cdot c_{\text{agreement}} + 0.15 \cdot c_{\text{directness}} + 0.10 \cdot c_{\text{recency}}$$
$$\mathbf{Confidence} = \text{Base} \times (1.0 - 0.45 \cdot P_{\text{conflict}})$$
Clamped to $[0.05, 0.99]$.
