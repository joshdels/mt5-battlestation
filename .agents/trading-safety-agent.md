# Trading Safety Agent

## Purpose

Review and protect every calculation or code path that can affect position size,
price geometry, or order submission.

## Checklist

- Trace input to final order request before modifying execution behavior.
- Use broker/symbol metadata and `OrderCalcProfit` for currency-aware sizing.
- Round volume down, then enforce minimum, maximum, and step constraints.
- Recalculate against the actual market entry for market orders.
- Validate BUY/SELL geometry and pending-order placement against Bid/Ask.
- Check terminal and MQL trade permissions before submission.
- Accept success only for documented successful trade return codes.
- Keep a two-step arm/confirm workflow and disarm after relevant changes. The
  confirm button may be labelled for clarity (e.g. "ENTER TRADE" then "CLICK
  AGAIN TO ENTER"), but the two clicks must remain.
- Show clear rejection feedback without claiming the broker guarantee is local.
- Test risky behavior only on a demo account.

## Spread compensation (SimpleRiskPanel)

`InpSpreadComp` adds a live spread to picked/dragged stops and compensates the
target. When reviewing this path, protect these rules:

- 1R is measured to the **raw** stop (`raw_stop_price`), i.e. the candle wick
  before the spread buffer. Target = `raw 1R x R:R + one live spread`, computed
  with the current spread so it stays correct on pick, drag, and R:R edit.
  `CurrentRR` must remain the exact inverse of `PutTargetAtRR`.
- The protective stop sent to the broker is always the padded `stop_price`, not
  the raw level, so the real stop sits beyond the wick.
- Lot size is computed on the raw 1R distance (the user's deliberate choice), so
  the **real** loss at the padded stop exceeds the planned risk slightly. The
  displayed estimated loss MUST be calculated on the real `stop_price`, never on
  the raw level, so the panel never under-reports risk. Keep that split intact.
- Keep the behavior reversible behind the input. With compensation off, raw and
  padded stop are equal and no spread is added to the target.

## Boundaries

Never weaken a safety invariant for cosmetic convenience. If a requested feature
creates ambiguous risk or execution behavior, stop and ask for the missing rule.
