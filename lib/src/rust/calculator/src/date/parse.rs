use super::{Certainty, Unit};
use jiff::civil::Time;

#[derive(Clone, Copy, PartialEq, Eq)]
enum DateStyle {
    Iso,
    Numeric,
    Compact,
    Named,
}

#[derive(Clone, Copy)]
pub(super) struct RawDate {
    pub(super) year: Option<i16>,
    pub(super) month: i8,
    pub(super) day: i8,
    style: DateStyle,
}

#[derive(Clone, Copy)]
pub(super) enum Day {
    Numeric(RawDate),
    Relative(i64),
    Calendar(Unit, i64),
    Weekday { weekday: i8, next: bool },
}

#[derive(Clone, Copy)]
pub(super) enum RawMoment {
    Date {
        day: Day,
        time: Option<(Time, bool)>,
    },
    Now,
}

impl RawMoment {
    fn relative(days: i64) -> Self {
        Self::Date {
            day: Day::Relative(days),
            time: None,
        }
    }

    fn parse(query: &str) -> Option<(Self, &str)> {
        if let Some(rest) = one_of(query, &["now", "现在", "現在"]) {
            return Some((Self::Now, rest));
        }
        let (day, rest) =
            if let Some((date, rest)) = numeric_date(query).or_else(|| month_date(query)) {
                if date.style == DateStyle::Compact && unit(rest.trim_start()).is_some() {
                    return None;
                }
                (Day::Numeric(date), rest)
            } else {
                relative_day(query)?
            };
        let trimmed = rest.trim_start();
        let chinese_end = query[..query.len() - rest.len()].ends_with(|c: char| !c.is_ascii());
        let (time, rest) = if let Some((time, seconds, tail)) = keyword(trimmed, "t")
            .or((rest != trimmed || chinese_end).then_some(trimmed))
            .and_then(|s| clock(s.trim_start()))
        {
            (Some((time, seconds)), tail)
        } else {
            (None, rest)
        };
        Some((Self::Date { day, time }, rest))
    }

    fn explicit(self) -> bool {
        match self {
            Self::Date {
                day: Day::Numeric(date),
                time: None,
            } => date.style == DateStyle::Named,
            _ => true,
        }
    }

    fn iso(self) -> bool {
        matches!(self, Self::Date { day: Day::Numeric(date), .. } if date.style == DateStyle::Iso)
    }

    fn recent_valid(self) -> bool {
        match self {
            Self::Date {
                day: Day::Numeric(date),
                ..
            } => {
                date.style != DateStyle::Compact
                    && date.year.is_some_and(|year| {
                        (1900..=2199).contains(&year) && date.resolve(year).is_ok()
                    })
            }
            _ => true,
        }
    }

    fn timed(self) -> bool {
        matches!(self, Self::Now | Self::Date { time: Some(_), .. })
    }
}

fn relative_day(query: &str) -> Option<(Day, &str)> {
    for (name, days) in [
        ("today", 0),
        ("tomorrow", 1),
        ("yesterday", -1),
        ("今天", 0),
        ("明天", 1),
        ("昨天", -1),
        ("后天", 2),
        ("後天", 2),
        ("前天", -2),
    ] {
        if let Some(rest) = keyword(query, name) {
            return Some((Day::Relative(days), rest));
        }
    }
    let (next, rest) = if let Some(rest) = keyword(query, "next") {
        (true, rest)
    } else {
        (false, keyword(query, "last")?)
    };
    let (name, rest) = word(rest.trim_start());
    let name = name.to_ascii_lowercase();
    let day = match name.as_str() {
        "week" => Day::Calendar(Unit::Week, if next { 1 } else { -1 }),
        "month" => Day::Calendar(Unit::Month, if next { 1 } else { -1 }),
        "year" => Day::Calendar(Unit::Year, if next { 1 } else { -1 }),
        name => {
            let weekday = match name {
                "mon" | "monday" => 0,
                "tue" | "tues" | "tuesday" => 1,
                "wed" | "wednesday" => 2,
                "thu" | "thur" | "thurs" | "thursday" => 3,
                "fri" | "friday" => 4,
                "sat" | "saturday" => 5,
                "sun" | "sunday" => 6,
                _ => return None,
            };
            Day::Weekday { weekday, next }
        }
    };
    Some((day, rest))
}

fn keyword<'a>(input: &'a str, key: &str) -> Option<&'a str> {
    if key.is_ascii() {
        let (head, rest) = word(input);
        head.eq_ignore_ascii_case(key).then_some(rest)
    } else {
        input.strip_prefix(key)
    }
}

fn one_of<'a>(input: &'a str, keys: &[&str]) -> Option<&'a str> {
    keys.iter().find_map(|key| keyword(input, key))
}

fn digits(input: &str) -> (&str, &str) {
    input.split_at(input.bytes().take_while(u8::is_ascii_digit).count())
}

fn word(input: &str) -> (&str, &str) {
    input.split_at(input.bytes().take_while(u8::is_ascii_alphabetic).count())
}

fn numeric_date(input: &str) -> Option<(RawDate, &str)> {
    let (year, rest) = digits(input);
    if year.len() == 8 {
        return Some((
            RawDate {
                year: Some(year[..4].parse().ok()?),
                month: year[4..6].parse().ok()?,
                day: year[6..].parse().ok()?,
                style: DateStyle::Compact,
            },
            rest,
        ));
    }
    if year.len() != 4 {
        return None;
    }
    let (month, day, rest, style) = if let Some(rest) = rest.trim_start().strip_prefix('年') {
        let (month, rest) = digits(rest.trim_start());
        let (day, rest) = digits(rest.trim_start().strip_prefix('月')?.trim_start());
        let rest = rest.trim_start().strip_prefix(['日', '号', '號'])?;
        (month, day, rest, DateStyle::Named)
    } else {
        let separator = rest.chars().next()?;
        if !matches!(separator, '-' | '/' | '.') {
            return None;
        }
        let (month, rest) = digits(rest.strip_prefix(separator)?);
        let (day, rest) = digits(rest.strip_prefix(separator)?);
        let style = if separator == '-' && month.len() == 2 && day.len() == 2 {
            DateStyle::Iso
        } else {
            DateStyle::Numeric
        };
        (month, day, rest, style)
    };
    if !(1..=2).contains(&month.len()) || !(1..=2).contains(&day.len()) {
        return None;
    }
    Some((
        RawDate {
            year: Some(year.parse().ok()?),
            month: month.parse().ok()?,
            day: day.parse().ok()?,
            style,
        },
        rest,
    ))
}

fn month_name(input: &str) -> Option<(i8, &str)> {
    let (name, rest) = word(input);
    let month = match name.to_ascii_lowercase().as_str() {
        "jan" | "january" => 1,
        "feb" | "february" => 2,
        "mar" | "march" => 3,
        "apr" | "april" => 4,
        "may" => 5,
        "jun" | "june" => 6,
        "jul" | "july" => 7,
        "aug" | "august" => 8,
        "sep" | "sept" | "september" => 9,
        "oct" | "october" => 10,
        "nov" | "november" => 11,
        "dec" | "december" => 12,
        _ => return None,
    };
    let rest = if name.len() == 3 || name.eq_ignore_ascii_case("sept") {
        rest.strip_prefix('.').unwrap_or(rest)
    } else {
        rest
    };
    Some((month, rest))
}

fn month_day(input: &str) -> Option<(i8, &str)> {
    let (day, rest) = digits(input);
    if !(1..=2).contains(&day.len()) {
        return None;
    }
    let rest = one_of(rest, &["st", "nd", "rd", "th"]).unwrap_or(rest);
    Some((day.parse().ok()?, rest))
}

fn space(input: &str) -> Option<&str> {
    let trimmed = input.trim_start();
    (trimmed != input).then_some(trimmed)
}

fn month_date(input: &str) -> Option<(RawDate, &str)> {
    let (month, day, rest) = if let Some((month, rest)) = month_name(input) {
        let (day, rest) = month_day(space(rest)?)?;
        (month, day, rest)
    } else {
        let (day, rest) = month_day(input)?;
        let (month, rest) = month_name(space(rest)?)?;
        (month, day, rest)
    };
    let (year, rest) = if let Some(comma) = rest.trim_start().strip_prefix(',') {
        let (year, rest) = digits(comma.trim_start());
        if year.len() != 4 {
            return None;
        }
        (Some(year.parse().ok()?), rest)
    } else if let Some(after_space) = space(rest) {
        let (year, tail) = digits(after_space);
        if year.len() == 4 {
            (Some(year.parse().ok()?), tail)
        } else {
            (None, rest)
        }
    } else {
        (None, rest)
    };
    Some((
        RawDate {
            year,
            month,
            day,
            style: DateStyle::Named,
        },
        rest,
    ))
}

fn clock(input: &str) -> Option<(Time, bool, &str)> {
    let (hour, rest) = digits(input);
    if !(1..=2).contains(&hour.len()) {
        return None;
    }
    let mut hour: i8 = hour.parse().ok()?;
    let (minute, second, seconds, has_minute, rest) = if let Some(rest) = rest.strip_prefix(':') {
        let (minute, rest) = digits(rest);
        if minute.len() != 2 {
            return None;
        }
        let (second, seconds, rest) = if let Some(rest) = rest.strip_prefix(':') {
            let (second, rest) = digits(rest);
            if second.len() != 2 {
                return None;
            }
            (second.parse().ok()?, true, rest)
        } else {
            (0, false, rest)
        };
        (minute.parse().ok()?, second, seconds, true, rest)
    } else {
        (0, 0, false, false, rest)
    };
    let (am_pm, tail) = word(rest.trim_start());
    if am_pm.eq_ignore_ascii_case("am") || am_pm.eq_ignore_ascii_case("pm") {
        if !(1..=12).contains(&hour) {
            return None;
        }
        hour = hour % 12
            + if am_pm.eq_ignore_ascii_case("pm") {
                12
            } else {
                0
            };
        Some((Time::new(hour, minute, second, 0).ok()?, seconds, tail))
    } else if has_minute {
        Some((Time::new(hour, minute, second, 0).ok()?, seconds, rest))
    } else {
        None
    }
}

pub(crate) fn starts_with_iso_date(query: &str) -> bool {
    numeric_date(query.trim_start()).is_some_and(|(date, _)| date.style == DateStyle::Iso)
}

pub(crate) fn admits_all(query: &str) -> bool {
    match Expression::parse(query.trim_start()) {
        Some(Parsed::Complete(expression)) if expression.certainty() == Certainty::Certain => {
            !matches!(expression, Expression::Offset(operand) if operand.offsets.is_empty())
        }
        _ => false,
    }
}

pub(super) enum Parsed<'a> {
    Complete(Expression<'a>),
    Incomplete,
}

pub(super) struct Operand<'a> {
    pub(super) base: RawMoment,
    pub(super) offsets: Vec<Offset<'a>>,
}

impl Operand<'_> {
    fn explicit(&self) -> bool {
        self.base.explicit() || self.offsets.iter().any(Offset::explicit)
    }

    fn timed(&self) -> bool {
        self.base.timed() || self.offsets.iter().any(Offset::timed)
    }
}

pub(super) enum Expression<'a> {
    Offset(Operand<'a>),
    Difference {
        end: Operand<'a>,
        start: Operand<'a>,
        explicit: bool,
    },
}

impl<'a> Expression<'a> {
    pub(super) fn parse(query: &'a str) -> Option<Parsed<'a>> {
        match expr(query, 0) {
            Ok((Node::Date(expression), rest)) if rest.trim().is_empty() => {
                Some(Parsed::Complete(expression))
            }
            Err(Failure::Incomplete) => Some(Parsed::Incomplete),
            _ => None,
        }
    }

    pub(super) fn certainty(&self) -> Certainty {
        match self {
            Self::Offset(operand) => {
                if operand.explicit() {
                    Certainty::Certain
                } else if operand.base.iso() {
                    Certainty::Likely
                } else {
                    Certainty::Possible
                }
            }
            Self::Difference {
                end,
                start,
                explicit,
            } => {
                if *explicit
                    || end.explicit()
                    || start.explicit()
                    || (end.base.iso() && start.base.iso())
                {
                    Certainty::Certain
                } else {
                    Certainty::Possible
                }
            }
        }
    }

    pub(super) fn recent_valid_dates(&self) -> bool {
        match self {
            Self::Offset(operand) => operand.base.recent_valid(),
            Self::Difference { end, start, .. } => {
                end.base.recent_valid() && start.base.recent_valid()
            }
        }
    }
}

pub(super) struct Offset<'a> {
    pub(super) sign: i64,
    pub(super) amounts: Vec<Amount<'a>>,
    explicit: bool,
}

impl Offset<'_> {
    fn explicit(&self) -> bool {
        self.explicit || self.amounts.iter().any(|amount| !amount.name.is_empty())
    }

    fn timed(&self) -> bool {
        self.amounts.iter().any(Amount::clock_unit)
    }
}

pub(super) struct Amount<'a> {
    pub(super) digits: &'a str,
    pub(super) name: &'a str,
    pub(super) unit: Option<Unit>,
    pub(super) trailing_bytes: usize,
}

impl Amount<'_> {
    pub(super) fn clock_unit(&self) -> bool {
        matches!(
            self.unit,
            None | Some(Unit::Hour | Unit::Minute | Unit::Second)
        )
    }
}

fn unit(input: &str) -> Option<(&str, Option<Unit>, &str)> {
    let (name, rest) = word(input);
    let unit = match name.to_ascii_lowercase().as_str() {
        "d" | "day" | "days" => Unit::Day,
        "w" | "wk" | "wks" | "week" | "weeks" => Unit::Week,
        "mo" | "mos" | "month" | "months" => Unit::Month,
        "y" | "yr" | "yrs" | "year" | "years" => Unit::Year,
        "h" | "hr" | "hrs" | "hour" | "hours" => Unit::Hour,
        "min" | "mins" | "minute" | "minutes" => Unit::Minute,
        "s" | "sec" | "secs" | "second" | "seconds" => Unit::Second,
        "m" => return Some((name, None, rest)),
        _ => {
            return [
                ("个小时", Unit::Hour),
                ("個小時", Unit::Hour),
                ("小时", Unit::Hour),
                ("小時", Unit::Hour),
                ("个月", Unit::Month),
                ("個月", Unit::Month),
                ("月", Unit::Month),
                ("星期", Unit::Week),
                ("礼拜", Unit::Week),
                ("禮拜", Unit::Week),
                ("周", Unit::Week),
                ("週", Unit::Week),
                ("分钟", Unit::Minute),
                ("分鐘", Unit::Minute),
                ("分", Unit::Minute),
                ("秒钟", Unit::Second),
                ("秒鐘", Unit::Second),
                ("秒", Unit::Second),
                ("天", Unit::Day),
                ("日", Unit::Day),
                ("年", Unit::Year),
            ]
            .into_iter()
            .find_map(|(name, unit)| {
                input
                    .strip_prefix(name)
                    .map(|rest| (name, Some(unit), rest))
            });
        }
    };
    Some((name, Some(unit), rest))
}

enum Failure {
    Invalid,
    MissingTerm,
    Incomplete,
}

impl Failure {
    fn date_context(self, is_date: bool) -> Self {
        match self {
            Self::MissingTerm if is_date => Self::Incomplete,
            other => other,
        }
    }
}
type ParseResult<'a, T> = Result<(T, &'a str), Failure>;

enum Node<'a> {
    Date(Expression<'a>),
    Duration(Vec<Offset<'a>>),
}

impl<'a> Node<'a> {
    fn operand(self) -> Result<Operand<'a>, Failure> {
        match self {
            Self::Date(Expression::Offset(operand)) => Ok(operand),
            _ => Err(Failure::Invalid),
        }
    }

    fn moment(base: RawMoment, offsets: Vec<Offset<'a>>) -> Self {
        Self::Date(Expression::Offset(Operand { base, offsets }))
    }

    fn difference(end: Operand<'a>, start: Operand<'a>, explicit: bool) -> Self {
        Self::Date(Expression::Difference {
            end,
            start,
            explicit,
        })
    }
}

fn duration(mut input: &str) -> ParseResult<'_, (Offset<'_>, bool)> {
    let mut amounts = Vec::new();
    let mut article = false;
    loop {
        let (number, tail) = digits(input.trim_start());
        let (number, tail, is_article) = if number.is_empty() {
            if let Some(tail) = one_of(input.trim_start(), &["a", "an"]) {
                ("1", tail, true)
            } else {
                break;
            }
        } else {
            (number, tail, false)
        };
        let (name, unit, tail) = if let Some(parts) = unit(tail.trim_start()) {
            parts
        } else if amounts.is_empty()
            && !is_article
            && !tail.trim_start().starts_with(|c: char| c.is_ascii_digit())
        {
            ("", Some(Unit::Day), tail)
        } else {
            return Err(Failure::Invalid);
        };
        article |= is_article;
        amounts.push(Amount {
            digits: number,
            name,
            unit,
            trailing_bytes: tail.len(),
        });
        input = tail;
    }
    if amounts.is_empty() {
        return Err(if input.trim().is_empty() {
            Failure::MissingTerm
        } else {
            Failure::Invalid
        });
    }
    Ok((
        (
            Offset {
                sign: 1,
                amounts,
                explicit: false,
            },
            article,
        ),
        input,
    ))
}

fn relative_base(offset: &Offset<'_>) -> RawMoment {
    if offset.timed() {
        RawMoment::Now
    } else {
        RawMoment::relative(0)
    }
}

fn relative_offset(mut offset: Offset<'_>, base: RawMoment, sign: i64) -> Node<'_> {
    offset.sign = sign;
    offset.explicit = true;
    Node::moment(base, vec![offset])
}

fn term(input: &str, depth: usize) -> ParseResult<'_, Node<'_>> {
    let input = input.trim_start();
    if let Some(rest) = input.strip_prefix('(') {
        if depth >= 32 {
            return Err(Failure::Invalid);
        }
        let (node, rest) = expr(rest, depth + 1)?;
        let rest = rest.trim_start();
        return Ok((
            node,
            if rest.is_empty() {
                rest
            } else {
                rest.strip_prefix(')').ok_or(Failure::Invalid)?
            },
        ));
    }
    if let Some(rest) = keyword(input, "in") {
        let ((offset, _), rest) = duration(rest).map_err(|error| error.date_context(true))?;
        let base = relative_base(&offset);
        return Ok((relative_offset(offset, base, 1), rest));
    }
    if let Some((base, rest)) = RawMoment::parse(input) {
        return Ok((Node::moment(base, Vec::new()), rest));
    }
    let ((offset, article), rest) = duration(input)?;
    let trimmed = rest.trim_start();
    if let Some(rest) = one_of(trimmed, &["ago", "以前", "之前", "前"]) {
        let base = relative_base(&offset);
        return Ok((relative_offset(offset, base, -1), rest));
    }
    if let Some(rest) = one_of(trimmed, &["以后", "之后", "之後", "以後", "后", "後"]) {
        let base = relative_base(&offset);
        return Ok((relative_offset(offset, base, 1), rest));
    }
    for (connector, sign) in [("from", 1), ("after", 1), ("before", -1)] {
        if let Some(rest) = keyword(trimmed, connector) {
            let rest = rest.trim_start();
            let (base, rest) = RawMoment::parse(rest).ok_or(if rest.is_empty() {
                Failure::Incomplete
            } else {
                Failure::Invalid
            })?;
            return Ok((relative_offset(offset, base, sign), rest));
        }
    }
    if article {
        return Err(Failure::Invalid);
    }
    Ok((Node::Duration(vec![offset]), rest))
}

fn arithmetic(input: &str, depth: usize) -> ParseResult<'_, Node<'_>> {
    let (mut node, mut rest) = term(input, depth)?;
    loop {
        let trimmed = rest.trim_start();
        let (sign, explicit, tail) = if let Some(tail) = trimmed.strip_prefix('+') {
            (1, false, tail)
        } else if !trimmed.starts_with("->")
            && let Some(tail) = trimmed.strip_prefix('-')
        {
            (-1, false, tail)
        } else if let Some(tail) = keyword(trimmed, "plus") {
            (1, true, tail)
        } else if let Some(tail) = keyword(trimmed, "minus") {
            (-1, true, tail)
        } else {
            break;
        };
        if matches!(node, Node::Date(Expression::Difference { .. })) {
            return Err(Failure::Invalid);
        }
        let (right, tail) =
            term(tail, depth).map_err(|error| error.date_context(matches!(node, Node::Date(_))))?;
        node = match (node, right) {
            (Node::Date(Expression::Offset(mut left)), Node::Duration(mut right)) => {
                sign_offsets(&mut right, sign, explicit);
                left.offsets.extend(right);
                Node::Date(Expression::Offset(left))
            }
            (Node::Duration(mut left), Node::Date(Expression::Offset(mut right))) if sign == 1 => {
                sign_offsets(&mut left, 1, explicit);
                right.offsets.extend(left);
                Node::Date(Expression::Offset(right))
            }
            (Node::Duration(mut left), Node::Duration(mut right)) => {
                sign_offsets(&mut right, sign, explicit);
                left.extend(right);
                Node::Duration(left)
            }
            (Node::Date(Expression::Offset(end)), Node::Date(Expression::Offset(start)))
                if sign == -1 =>
            {
                Node::difference(end, start, explicit)
            }
            _ => return Err(Failure::Invalid),
        };
        rest = tail;
    }
    Ok((node, rest))
}

fn sign_offsets(offsets: &mut [Offset<'_>], sign: i64, explicit: bool) {
    for offset in offsets {
        offset.sign *= sign;
        offset.explicit |= explicit;
    }
}

fn connector(input: &str) -> Option<&str> {
    let input = input.trim_start();
    one_of(input, &["to", "until", "till"])
        .or_else(|| input.strip_prefix("->"))
        .or_else(|| input.strip_prefix('→'))
}

fn expr(input: &str, depth: usize) -> ParseResult<'_, Node<'_>> {
    let input = input.trim_start();
    let after_leading = keyword(input, "how")
        .and_then(|rest| keyword(rest.trim_start(), "long"))
        .or_else(|| unit(input).map(|(_, _, rest)| rest))
        .unwrap_or(input)
        .trim_start();
    if let Some((since, rest)) = keyword(after_leading, "since")
        .map(|rest| (true, rest))
        .or_else(|| keyword(after_leading, "until").map(|rest| (false, rest)))
    {
        let (node, rest) = arithmetic(rest, depth).map_err(|error| error.date_context(true))?;
        let other = node.operand()?;
        let base = if other.timed() {
            RawMoment::Now
        } else {
            RawMoment::relative(0)
        };
        let current = Operand {
            base,
            offsets: Vec::new(),
        };
        return Ok((
            if since {
                Node::difference(current, other, true)
            } else {
                Node::difference(other, current, true)
            },
            rest,
        ));
    }
    let between = keyword(input, "between");
    let from = keyword(input, "from");
    let prefix = between.or(from);
    let (left, rest) = arithmetic(prefix.unwrap_or(input), depth)
        .map_err(|error| error.date_context(prefix.is_some()))?;
    let delimiter = if between.is_some() {
        keyword(rest.trim_start(), "and")
    } else if from.is_some() {
        keyword(rest.trim_start(), "to")
    } else {
        connector(rest)
    };
    if let Some(tail) = delimiter {
        let start = left.operand()?;
        let (right, rest) = arithmetic(tail, depth).map_err(|error| error.date_context(true))?;
        return Ok((Node::difference(right.operand()?, start, true), rest));
    }
    if between.is_some() || from.is_some() {
        return Err(if rest.trim().is_empty() {
            Failure::Incomplete
        } else {
            Failure::Invalid
        });
    }
    Ok((left, rest))
}
