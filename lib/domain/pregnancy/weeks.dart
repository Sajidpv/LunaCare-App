/// Which week page applies. No text here. Port of src/lib/pregnancy/weeks.ts.
library;

/// An int, or 'w0' or 'w41', as the word keys name them (`wk.$band.baby`).
typedef WeekBand = Object;

/// Weeks 0–3 share a page, as do 41 and after.
WeekBand weekBand(int week) => week <= 3
    ? 'w0'
    : week >= 41
    ? 'w41'
    : week;

/// Weeks that have an average size.
bool hasSize(WeekBand band) => band is int && band >= 5;

/// From 41 weeks exactly: the "contact your hospital today" line.
const past41Days = 287;

/// Before this, tightenings are not to be timed.
const termDays = 259;

/// Movement counting opens at 24 weeks.
const movementDays = 168;
