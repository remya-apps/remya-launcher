use jiff::civil::{Date, DateTime, Time};
use jiff::tz::TimeZone;
use jiff::{Span, Timestamp, Unit as JiffUnit, Zoned};
use serde_json::json;

use crate::protocol::{Candidate, Diagnostic, Format};

mod parse;
use parse::{Amount, Day, Expression, Offset, Operand, Parsed, RawDate, RawMoment};
pub(crate) use parse::{admits_all, starts_with_iso_date};

#[cfg(test)]
mod tests;

const SECONDS_PER_DAY: i64 = 86_400;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Certainty {
    Certain,
    Likely,
    Possible,
}

pub(crate) struct Reading {
    pub certainty: Certainty,
    pub result: Result<Candidate, Diagnostic>,
}

pub(crate) fn preview(query: &str, now: &Zoned, pinned: bool) -> Option<Reading> {
    let expression = match Expression::parse(query.trim_start())? {
        Parsed::Complete(expression) => expression,
        Parsed::Incomplete if pinned => {
            return Some(Reading {
                certainty: Certainty::Certain,
                result: Err(date_diagnostic(Diagnostic::warning("incomplete_input"))),
            });
        }
        Parsed::Incomplete => return None,
    };
    let certainty = expression.certainty();
    if !pinned && certainty != Certainty::Certain && !expression.recent_valid_dates() {
        return None;
    }

    Some(Reading {
        certainty,
        result: expression.evaluate(query, now),
    })
}

impl RawDate {
    fn resolve(self, current_year: i16) -> Result<Date, Diagnostic> {
        let year = self.year.unwrap_or(current_year);
        Date::new(year, self.month, self.day).map_err(|_| {
            let mut diagnostic = Diagnostic::error("invalid_date");
            diagnostic.parameters = json!({"type": "date", "year": year, "month": self.month});
            if let Ok(month) = Date::new(year, self.month, 1) {
                diagnostic.parameters["days"] = json!(month.days_in_month());
            }
            diagnostic
        })
    }
}

impl RawMoment {
    fn resolve(self, now: &Zoned) -> Result<Moment, Diagnostic> {
        match self {
            Self::Now => {
                let timestamp =
                    Timestamp::from_second(now.timestamp().as_second()).map_err(overflow)?;
                Ok(Moment::Now(timestamp.to_zoned(now.time_zone().clone())))
            }
            Self::Date { day, time } => {
                let today = now.date();
                let date = match day {
                    Day::Numeric(date) => date.resolve(today.year())?,
                    Day::Relative(days) => today
                        .checked_add(Span::new().days(days))
                        .map_err(overflow)?,
                    Day::Calendar(unit, sign) => today
                        .checked_add(unit.add_to(Span::new(), sign)?)
                        .map_err(overflow)?,
                    Day::Weekday { weekday, next } => {
                        let delta = i64::from(weekday - today.weekday().to_monday_zero_offset());
                        let days = if next {
                            (delta - 1).rem_euclid(7) + 1
                        } else {
                            -((-delta - 1).rem_euclid(7) + 1)
                        };
                        today
                            .checked_add(Span::new().days(days))
                            .map_err(overflow)?
                    }
                };
                Ok(match time {
                    Some((time, seconds)) => Moment::Civil(date.to_datetime(time), seconds),
                    None => Moment::Date(date),
                })
            }
        }
    }
}

impl Expression<'_> {
    fn evaluate(self, query: &str, now: &Zoned) -> Result<Candidate, Diagnostic> {
        let mut candidate = match self {
            Self::Offset(operand) => {
                let resolved = operand.resolve(query, now)?;
                let zoned = match &resolved.moment {
                    Moment::Now(zoned) => Some(zoned),
                    _ => None,
                };
                date_candidate(
                    &resolved.normalized,
                    resolved.moment.date(),
                    zoned,
                    resolved.seconds,
                    resolved.assumptions,
                )
            }
            Self::Difference { end, start, .. } => difference(
                end.resolve(query, now)?,
                start.resolve(query, now)?,
                now.time_zone(),
            )?,
        };
        candidate.provenance = Some(json!({"kind": "jiff_civil"}));
        Ok(candidate)
    }
}

impl Operand<'_> {
    fn resolve(&self, query: &str, now: &Zoned) -> Result<Resolved, Diagnostic> {
        apply_offsets(self.base.resolve(now)?, &self.offsets, query, now)
    }
}

impl Offset<'_> {
    fn span(
        &self,
        query: &str,
        normalized: &mut String,
        assumptions: &mut Vec<String>,
    ) -> Result<Span, Diagnostic> {
        normalized.push_str(if self.sign < 0 { " -" } else { " +" });
        let mut span = Span::new();
        for amount in &self.amounts {
            let value: i64 = amount.digits.parse().map_err(overflow)?;
            let unit = amount.unit.ok_or_else(|| ambiguous(query, amount, value))?;
            let label = unit.quantity(value);
            normalized.push(' ');
            normalized.push_str(&label);
            if amount.name.is_empty() {
                assumptions.push(format!("{value} read as days"));
            }
            span = unit.add_to(span, self.sign * value)?;
        }
        Ok(span)
    }
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Unit {
    Year,
    Month,
    Week,
    Day,
    Hour,
    Minute,
    Second,
}

impl Unit {
    fn quantity(self, value: i64) -> String {
        let unit = match self {
            Self::Year => "year",
            Self::Month => "month",
            Self::Week => "week",
            Self::Day => "day",
            Self::Hour => "hour",
            Self::Minute => "minute",
            Self::Second => "second",
        };
        let plural = if value.unsigned_abs() == 1 { "" } else { "s" };
        format!("{value} {unit}{plural}")
    }

    fn add_to(self, span: Span, value: i64) -> Result<Span, Diagnostic> {
        let total = |prior: i64| prior.checked_add(value).ok_or_else(|| overflow(()));
        match self {
            Self::Year => span.try_years(total(span.get_years().into())?),
            Self::Month => span.try_months(total(span.get_months().into())?),
            Self::Week => span.try_weeks(total(span.get_weeks().into())?),
            Self::Day => span.try_days(total(span.get_days().into())?),
            Self::Hour => span.try_hours(total(span.get_hours().into())?),
            Self::Minute => span.try_minutes(total(span.get_minutes())?),
            Self::Second => span.try_seconds(total(span.get_seconds())?),
        }
        .map_err(overflow)
    }
}

fn ambiguous(query: &str, amount: &Amount<'_>, value: i64) -> Diagnostic {
    let end = query.len() - amount.trailing_bytes;
    let start = end - amount.name.len();
    let start_utf16 = query[..start].encode_utf16().count();
    let end_utf16 = start_utf16 + amount.name.encode_utf16().count();

    let mut diagnostic = Diagnostic::error("ambiguous_time_unit");
    diagnostic.parameters = json!({"type": "date", "unit": "m"});
    diagnostic.span = Some(json!({"startUtf16": start_utf16, "endUtf16": end_utf16}));
    for (id, text, unit) in [
        ("months", "mo", Unit::Month),
        ("minutes", "min", Unit::Minute),
    ] {
        let label = format!(
            "{}{text}{}",
            query[..start].trim_start(),
            query[end..].trim_end()
        );
        diagnostic.suggestions.push(json!({
            "id": id,
            "label": label,
            "detail": unit.quantity(value),
            "replacement": {"startUtf16": start_utf16, "endUtf16": end_utf16, "text": text},
        }));
    }
    diagnostic
}

enum Moment {
    Date(Date),
    Civil(DateTime, bool),
    Now(Zoned),
}

impl Moment {
    fn date(&self) -> Date {
        match self {
            Self::Date(date) => *date,
            Self::Civil(civil, _) => civil.date(),
            Self::Now(zoned) => zoned.date(),
        }
    }

    fn normalized(&self) -> String {
        match self {
            Self::Date(date) => date.to_string(),
            Self::Civil(civil, seconds) => {
                format!("{} {}", civil.date(), display_clock(civil.time(), *seconds))
            }
            Self::Now(zoned) => {
                let civil = zoned.datetime();
                if zoned
                    .time_zone()
                    .to_ambiguous_zoned(civil)
                    .compatible()
                    .is_ok_and(|earlier| earlier.timestamp() != zoned.timestamp())
                {
                    // The later occurrence of a repeated clock time has no wall-clock spelling.
                    return "now".into();
                }
                format!(
                    "{} {}",
                    civil.date(),
                    display_clock(civil.time(), civil.second() != 0)
                )
            }
        }
    }

    fn to_zoned(&self, tz: &TimeZone, assumptions: &mut Vec<String>) -> Result<Zoned, Diagnostic> {
        match self {
            Self::Date(date) => resolve_local(date.to_datetime(Time::midnight()), tz, assumptions),
            Self::Civil(civil, _) => resolve_local(*civil, tz, assumptions),
            Self::Now(zoned) => Ok(zoned.clone()),
        }
    }
}

struct Resolved {
    moment: Moment,
    normalized: String,
    assumptions: Vec<String>,
    seconds: bool,
    has_offsets: bool,
}

impl Resolved {
    fn operand_text(&self) -> String {
        if self.has_offsets {
            format!("({})", self.normalized)
        } else {
            self.normalized.clone()
        }
    }
}

fn apply_offsets(
    base: Moment,
    offsets: &[Offset<'_>],
    query: &str,
    now: &Zoned,
) -> Result<Resolved, Diagnostic> {
    let mut normalized = base.normalized();
    let mut assumptions = Vec::new();
    let timed = !matches!(base, Moment::Date(_))
        || offsets
            .iter()
            .flat_map(|offset| &offset.amounts)
            .any(Amount::clock_unit);
    let seconds = offsets
        .iter()
        .flat_map(|offset| &offset.amounts)
        .any(|amount| amount.unit == Some(Unit::Second));

    let spans = offsets
        .iter()
        .map(|offset| offset.span(query, &mut normalized, &mut assumptions))
        .collect::<Result<Vec<_>, _>>()?;
    let mut date = base.date();
    let mut zoned = timed
        .then(|| base.to_zoned(now.time_zone(), &mut assumptions))
        .transpose()?;
    for span in spans {
        note_end_of_month(date, span, &mut assumptions)?;
        if let Some(current) = &mut zoned {
            let calendar = span.hours(0).minutes(0).seconds(0);
            if !calendar.is_zero() {
                let local = current.datetime().checked_add(calendar).map_err(overflow)?;
                // Zoned arithmetic applies calendar fields in local time, before elapsed fields.
                resolve_local(local, now.time_zone(), &mut assumptions)?;
            }
            *current = current.checked_add(span).map_err(overflow)?;
            date = current.date();
        } else {
            date = date.checked_add(span).map_err(overflow)?;
        }
    }

    Ok(Resolved {
        moment: zoned.map_or(Moment::Date(date), Moment::Now),
        normalized,
        assumptions,
        seconds,
        has_offsets: !offsets.is_empty(),
    })
}

fn note_end_of_month(
    date: Date,
    span: Span,
    assumptions: &mut Vec<String>,
) -> Result<(), Diagnostic> {
    let years = i64::from(span.get_years());
    let months = i64::from(span.get_months());
    if years == 0 && months == 0 {
        return Ok(());
    }
    let calendar = Span::new().years(years).months(months);
    let end = date.checked_add(calendar).map_err(overflow)?;
    if end.day() < date.day() {
        let from = date.strftime("%b %-d");
        let to = end.strftime("%b %-d");
        let quantities = quantities(
            [(years.abs(), Unit::Year), (months.abs(), Unit::Month)],
            false,
        );
        let sign = if years < 0 || months < 0 { "-" } else { "+" };
        assumptions.push(format!("{from} {sign} {quantities} → {to} (end of month)"));
    }
    Ok(())
}

fn resolve_local(
    civil: DateTime,
    tz: &TimeZone,
    assumptions: &mut Vec<String>,
) -> Result<Zoned, Diagnostic> {
    let zoned = tz
        .to_ambiguous_zoned(civil)
        .compatible()
        .map_err(overflow)?;
    if zoned.datetime() != civil {
        let from = display_clock(civil.time(), civil.second() != 0);
        let to = display_clock(zoned.time(), zoned.second() != 0);
        assumptions.push(format!(
            "{from} does not exist on {}, read as {to}",
            civil.date()
        ));
    }
    Ok(zoned)
}

fn display_clock(time: Time, seconds: bool) -> String {
    time.strftime(if seconds { "%H:%M:%S" } else { "%H:%M" })
        .to_string()
}

fn date_candidate(
    normalized: &str,
    date: Date,
    zoned: Option<&Zoned>,
    seconds: bool,
    assumptions: Vec<String>,
) -> Candidate {
    let weekday = date.strftime("%a").to_string();
    let mut display = date.to_string();
    let mut long = date.strftime("%a, %b %-d, %Y").to_string();
    let time = zoned.map(|zoned| display_clock(zoned.time(), seconds));
    let mut value = json!({"tag": "date", "date": date.to_string(), "weekday": weekday});
    if let Some(time) = &time {
        display.push(' ');
        display.push_str(time);
        long.push_str(", ");
        long.push_str(time);
        value["time"] = json!(time);
    }
    value["display"] = json!(display);

    let week = date.iso_week_date().to_string();
    let mut candidate = Candidate::new("date", "date", normalized, normalized, value);
    candidate.assumptions = assumptions;
    candidate.formats = vec![
        Format::new("iso", &display, &display),
        Format::new("long", &long, &long),
        Format::new("week", &week, &week),
    ];
    if let Some(zoned) = zoned {
        let unix = zoned.timestamp().as_second().to_string();
        candidate
            .formats
            .push(Format::new("unix", format!("Unix {unix}"), unix));
    }
    candidate
}

fn difference(end: Resolved, start: Resolved, tz: &TimeZone) -> Result<Candidate, Diagnostic> {
    let end_text = end.operand_text();
    let start_text = start.operand_text();
    let mut assumptions = end.assumptions;
    assumptions.extend(start.assumptions);
    let (days, formats) = match (&end.moment, &start.moment) {
        (Moment::Date(end), Moment::Date(start)) => date_difference(*end, *start)?,
        _ => {
            let end = end.moment.to_zoned(tz, &mut assumptions)?;
            let start = start.moment.to_zoned(tz, &mut assumptions)?;
            let elapsed = end.duration_since(&start).as_secs();
            (elapsed / SECONDS_PER_DAY, duration_formats(elapsed))
        }
    };
    let mut candidate = Candidate::new(
        "date",
        "date",
        &format!("{end_text} - {start_text}"),
        &format!("{start_text} → {end_text}"),
        json!({"tag": "date_difference", "days": days, "display": formats[0].label}),
    );
    candidate.assumptions = assumptions;
    candidate.formats = formats;
    Ok(candidate)
}

fn date_difference(end: Date, start: Date) -> Result<(i64, Vec<Format>), Diagnostic> {
    let days = end.duration_since(start).as_secs() / SECONDS_PER_DAY;
    let abs = days.abs();
    let label = Unit::Day.quantity(days);
    let mut formats = vec![Format::new("days", &label, &label)];
    if abs >= 7 {
        let label = quantities([(abs / 7, Unit::Week), (abs % 7, Unit::Day)], days < 0);
        formats.push(Format::new("weeks", &label, &label));

        let (first, last) = (start.min(end), start.max(end));
        let calendar = first.until((JiffUnit::Year, last)).map_err(overflow)?;
        let years = i64::from(calendar.get_years());
        let months = i64::from(calendar.get_months());
        if years > 0 || months > 0 {
            let days_left = i64::from(calendar.get_days());
            let label = quantities(
                [
                    (years, Unit::Year),
                    (months, Unit::Month),
                    (days_left, Unit::Day),
                ],
                days < 0,
            );
            formats.push(Format::new("months", &label, &label));
        }
    }
    Ok((days, formats))
}

fn duration_formats(elapsed: i64) -> Vec<Format> {
    let abs = elapsed.abs();
    let days = abs / SECONDS_PER_DAY;
    let hours = abs / 3600;
    let minutes = (abs / 60 % 60, Unit::Minute);
    let seconds = (abs % 60, Unit::Second);
    let label = quantities(
        [
            (days, Unit::Day),
            (hours % 24, Unit::Hour),
            minutes,
            seconds,
        ],
        elapsed < 0,
    );
    let mut formats = vec![Format::new("duration", &label, &label)];
    if days > 0 {
        let label = quantities([(hours, Unit::Hour), minutes, seconds], elapsed < 0);
        formats.push(Format::new("hours", &label, &label));
    }
    formats
}

fn quantities<const N: usize>(parts: [(i64, Unit); N], negative: bool) -> String {
    let mut result = if negative {
        String::from("-")
    } else {
        String::new()
    };
    let mut first = true;
    for (value, unit) in parts {
        if value != 0 {
            if !first {
                result.push(' ');
            }
            result.push_str(&unit.quantity(value));
            first = false;
        }
    }
    if first {
        result.push_str("0 days");
    }
    result
}

fn overflow(_: impl std::fmt::Debug) -> Diagnostic {
    date_diagnostic(Diagnostic::error("numeric_overflow"))
}

fn date_diagnostic(mut diagnostic: Diagnostic) -> Diagnostic {
    diagnostic.parameters = json!({"type": "date"});
    diagnostic
}
