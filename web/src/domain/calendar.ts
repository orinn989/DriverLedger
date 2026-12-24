import { Temporal } from '@js-temporal/polyfill';
export const ZONE = 'Asia/Ho_Chi_Minh';
export type Period =
  'today' | 'yesterday' | '7days' | 'week' | 'month' | 'lastMonth' | 'year' | 'custom';
export interface Interval {
  start: string;
  end: string;
}
export const periods: Record<Period, string> = {
  today: 'Hôm nay',
  yesterday: 'Hôm qua',
  '7days': '7 ngày qua',
  week: 'Tuần này',
  month: 'Tháng này',
  lastMonth: 'Tháng trước',
  year: 'Năm nay',
  custom: 'Tùy chọn ngày',
};
export const nowISO = () => Temporal.Now.instant().toString();
export const day = (value = nowISO()) =>
  Temporal.Instant.from(value).toZonedDateTimeISO(ZONE).toPlainDate().toString();
export const localDateTime = (value: string) =>
  Temporal.Instant.from(value)
    .toZonedDateTimeISO(ZONE)
    .toPlainDateTime()
    .toString({ smallestUnit: 'minute' });
export const fromLocalDateTime = (value: string) =>
  Temporal.PlainDateTime.from(value).toZonedDateTime(ZONE).toInstant().toString();
export const instantMs = (value: string) => Temporal.Instant.from(value).epochMilliseconds;
export const compareTime = (left: string, right: string) => Temporal.Instant.compare(left, right);
export const inInterval = (date: string, interval: Interval) =>
  compareTime(date, interval.start) >= 0 && compareTime(date, interval.end) < 0;
export function intervalFor(
  period: Period,
  asOf = nowISO(),
  customStart?: string,
  customEnd?: string,
): Interval {
  let start = Temporal.Instant.from(asOf).toZonedDateTimeISO(ZONE).startOfDay();
  let end = start.add({ days: 1 });
  switch (period) {
    case 'yesterday':
      end = start;
      start = start.subtract({ days: 1 });
      break;
    case '7days':
      start = start.subtract({ days: 6 });
      break;
    case 'week':
      start = start.subtract({ days: start.dayOfWeek - 1 });
      end = start.add({ days: 7 });
      break;
    case 'month':
      start = start.with({ day: 1 });
      end = start.add({ months: 1 });
      break;
    case 'lastMonth':
      end = start.with({ day: 1 });
      start = end.subtract({ months: 1 });
      break;
    case 'year':
      start = start.with({ month: 1, day: 1 });
      end = start.add({ years: 1 });
      break;
    case 'custom': {
      if (!customStart || !customEnd) throw new Error('Chọn đủ ngày bắt đầu và kết thúc.');
      const first = Temporal.PlainDate.from(customStart);
      const last = Temporal.PlainDate.from(customEnd);
      const days = first.until(last, { largestUnit: 'days' }).days;
      if (days < 0 || days >= 3660)
        throw new Error('Khoảng ngày phải tăng dần và tối đa 3.660 ngày.');
      start = first.toZonedDateTime(ZONE);
      end = last.add({ days: 1 }).toZonedDateTime(ZONE);
      break;
    }
  }
  return { start: start.toInstant().toString(), end: end.toInstant().toString() };
}
export function previousInterval(period: Period, interval: Interval): Interval {
  const end = Temporal.Instant.from(interval.start).toZonedDateTimeISO(ZONE);
  const start =
    period === 'year'
      ? end.subtract({ years: 1 })
      : period === 'month' || period === 'lastMonth'
        ? end.subtract({ months: 1 })
        : end.subtract({
            days: end
              .toPlainDate()
              .until(Temporal.Instant.from(interval.end).toZonedDateTimeISO(ZONE).toPlainDate())
              .days,
          });
  return { start: start.toInstant().toString(), end: end.toInstant().toString() };
}
export const daysRemaining = (due: string, asOf = nowISO()) =>
  Temporal.PlainDate.from(day(asOf)).until(Temporal.PlainDate.from(due)).days;
export const displayDate = (value: string, includeTime = true) =>
  new Intl.DateTimeFormat('vi-VN', {
    timeZone: ZONE,
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    ...(includeTime ? ({ hour: '2-digit', minute: '2-digit' } as const) : {}),
  }).format(new Date(value.length === 10 ? `${value}T00:00:00+07:00` : value));
export function daySequence(interval: Interval) {
  let date = Temporal.Instant.from(interval.start).toZonedDateTimeISO(ZONE).toPlainDate();
  const last = Temporal.Instant.from(interval.end).toZonedDateTimeISO(ZONE).toPlainDate();
  const result: string[] = [];
  while (Temporal.PlainDate.compare(date, last) < 0) {
    result.push(date.toString());
    if (result.length > 3660) throw new Error('Khoảng báo cáo quá dài.');
    date = date.add({ days: 1 });
  }
  return result;
}
