# Phase 3 Final Minor Refinement — Survey Report

## Question and evidence

The boundary guard compared `KMINNEXT` directly with `INF_TIME(IREC) + INTERVAL_MIN`. Source inspection shows these values have different origins:

- `KMIN` and `KMINNEXT` are elapsed model minutes from January 1 of `YYYY0` (`CMF_TIME_NMLIST` sets the model base year; `DATE2MIN` returns minutes from that base).
- `NOW_MIN` and CSV `INF_TIME` are calendar-absolute minutes produced by `cf_datetime_to_minutes`; NetCDF `INF_TIME` comes from the lower bounds of the CF time axis. The CF utility counts calendar days from year 1.

The previous expression compared unlike time bases. For the retained 2000 example, the small elapsed model-minute value is less than the CF-absolute value, so the crossing predicate could remain false even when the model timestep crossed the selected interval end.

## Correct comparison

The current input time is converted to the CF basis as `NOW_MIN`. The model step duration is `KMINNEXT - KMIN` minutes. The interval end check now compares:

`NOW_MIN + INT(KMINNEXT - KMIN, JPIB)`

with the selected interval's CF end. The existing strict `>` permits a timestep whose end equals the interval end. Inflow remains piecewise constant at the selected interval-mean Q.

## Findings

A real time-basis mismatch existed in the guard. The local correction removes it without changing record selection, Q application, adaptive stepping, or data formats. Runtime checks confirmed in-interval and exact-end cases complete; a true crossing is rejected by the Inflow guard. A Restart at 01:00 inside a 00:00–03:00 interval resumed record 1 and reproduced uninterrupted output exactly.

This review is limited to the fixed-interval runtime path and the representative Mekong test setup. It does not establish annual water-budget closure, hydrologic skill, or behavior for every calendar/dataset configuration.
