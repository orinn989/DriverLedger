import { describe, it, expect } from 'vitest';
import { Temporal } from '@js-temporal/polyfill';
import { emptyLedger, type Trip, type Transaction } from './models';
import { amount, inputAmount, add, MAX_VND, vnd } from './money';
import { report, validate, balance, saveTrip, saveTransaction, deleteTrip, chart } from './ledger';
import { intervalFor, previousInterval, daysRemaining, fromLocalDateTime, day } from './calendar';
import { encodeBackup, decodeBackup, mergeBackup, exportCSV } from './backup';
import { demoLedger } from './demo';
const uid = (value: number) => `00000000-0000-4000-8000-${value.toString(16).padStart(12, '0')}`;
const startedAt = '2026-12-24T03:00:00Z',
  endedAt = '2026-12-24T04:00:00Z';
function trip(overrides: Partial<Trip> = {}): Trip {
  return {
    id: uid(1),
    start: 'Điểm đón',
    destination: 'Điểm đến',
    startedAt,
    endedAt,
    platform: 'independent',
    status: 'completed',
    fare: '150000',
    tip: '10000',
    commission: '30000',
    additionalExpense: '20000',
    distance: 0,
    vehicleId: null,
    ...overrides,
  };
}
function tx(overrides: Partial<Transaction> = {}): Transaction {
  return {
    id: uid(2),
    title: 'Chi phí',
    kind: 'expense',
    amount: '40000',
    date: endedAt,
    categoryId: null,
    vehicleId: null,
    maintenance: null,
    ...overrides,
  };
}
function fixture() {
  return {
    ...emptyLedger(),
    trips: [trip()],
    transactions: [tx(), tx({ id: uid(3), kind: 'income', amount: '50000', title: 'Thu khác' })],
  };
}

describe('exact checked whole VND', () => {
  it('parses Vietnamese grouping without decimals, signs or precision loss', () => {
    expect(inputAmount(' 150.000 ')).toBe('150000');
    expect(inputAmount('000150000')).toBe('150000');
    expect(inputAmount(MAX_VND.toString())).toBe(MAX_VND.toString());
    for (const invalid of ['-1', '1,5', '1.5', '1e6', '', '1.000.00', 'abc'])
      expect(() => inputAmount(invalid)).toThrow();
  });
  it('rejects invalid line items and cumulative overflow', () => {
    expect(() => amount(-1)).toThrow();
    expect(() => amount('01')).toThrow();
    expect(() => amount('-1')).toThrow();
    expect(() => amount((MAX_VND + 1n).toString())).toThrow();
    expect(() => amount('1'.repeat(10000))).toThrow();
    expect(() => add(MAX_VND, 1n)).toThrow();
    expect(add(MAX_VND - 1n, 1n)).toBe(MAX_VND);
  });
  it('formats every Int64 digit and negative profit', () => {
    expect(vnd(MAX_VND)).toContain('9.223.372.036.854.775.807');
    expect(vnd(-25000n)).toContain('-25.000');
  });
});
describe('Vietnam calendar and reporting', () => {
  it('uses completion time, half-open Vietnam days and completed trips only', () => {
    const ledger = fixture();
    ledger.trips.push(
      trip({ id: uid(4), status: 'cancelled' }),
      trip({ id: uid(5), status: 'pending', endedAt: null }),
      trip({ id: uid(6), status: 'inProgress', endedAt: null }),
    );
    validate(ledger);
    const summary = report(ledger, intervalFor('today', endedAt));
    expect(summary).toMatchObject({
      revenue: 210000n,
      expense: 60000n,
      commission: 30000n,
      costs: 90000n,
      profit: 120000n,
      trips: 1,
      distance: 0,
      hasDistance: true,
      tripRevenue: 160000n,
    });
  });
  it('excludes the exact end boundary but includes the preceding nanosecond', () => {
    const interval = intervalFor('today', endedAt);
    const before = Temporal.Instant.from(interval.end).subtract({ nanoseconds: 1 }).toString();
    const ledger = {
      ...emptyLedger(),
      trips: [trip({ endedAt: before }), trip({ id: uid(4), endedAt: interval.end })],
    };
    expect(report(ledger, interval).trips).toBe(1);
    expect(interval.start).toBe('2026-12-23T17:00:00Z');
  });
  it('allows legacy completed records without an end and checks nanosecond chronology', () => {
    const ledger = { ...emptyLedger(), trips: [trip({ endedAt: null })] };
    validate(ledger);
    expect(report(ledger).trips).toBe(1);
    expect(() =>
      validate({
        ...ledger,
        trips: [
          trip({
            startedAt: '2026-12-24T04:00:00.000000002Z',
            endedAt: '2026-12-24T04:00:00.000000001Z',
          }),
        ],
      }),
    ).toThrow();
  });
  it('handles Monday weeks, leap months, inclusive custom dates and prior years', () => {
    const week = intervalFor('week', endedAt);
    expect(day(week.start)).toBe('2026-12-21');
    expect(day(week.end)).toBe('2026-12-28');
    const leap = intervalFor('custom', endedAt, '2024-02-28', '2024-02-29');
    expect(day(leap.end)).toBe('2024-03-01');
    const year = intervalFor('year', '2027-01-01T00:00:00Z');
    expect(day(previousInterval('year', year).start)).toBe('2026-01-01');
    expect(fromLocalDateTime('2026-12-24T07:00')).toBe('2026-12-24T00:00:00Z');
    expect(daysRemaining('2026-12-25', '2026-12-24T16:59:59Z')).toBe(1);
    expect(() => intervalFor('custom', endedAt, '2026-12-25', '2026-12-24')).toThrow();
    expect(() => intervalFor('custom', endedAt, '2000-01-01', '2026-01-01')).toThrow();
  });
  it('rejects reversed/empty ranges and aggregate overflow before writing', () => {
    expect(() => report(fixture(), { start: endedAt, end: startedAt })).toThrow();
    expect(() => report(fixture(), { start: endedAt, end: endedAt })).toThrow();
    expect(() =>
      validate({
        ...emptyLedger(),
        transactions: [tx({ amount: MAX_VND.toString() }), tx({ id: uid(3), amount: '1' })],
      }),
    ).toThrow();
  });
  it('keeps deterministic distance and chart totals after fetch-order changes', () => {
    const ledger = fixture();
    ledger.trips.push(trip({ id: uid(10), distance: 0.1 }), trip({ id: uid(11), distance: 0.2 }));
    const interval = intervalFor('7days', endedAt);
    expect(report(ledger, interval)).toEqual(
      report({ ...ledger, trips: [...ledger.trips].reverse() }, interval),
    );
    const buckets = chart(ledger, interval).buckets;
    expect(buckets).toHaveLength(7);
    expect(buckets.reduce((sum, value) => sum + value.revenue, 0n)).toBe(
      report(ledger, interval).revenue,
    );
    expect(buckets.reduce((sum, value) => sum + value.costs, 0n)).toBe(
      report(ledger, interval).costs,
    );
  });
});
describe('cash and commission settlement', () => {
  it('separates accrual profit from actual payment dates and outstanding', () => {
    const ledger = fixture();
    ledger.payments = [
      {
        id: uid(7),
        tripId: uid(1),
        kind: 'payout',
        amount: '100000',
        date: '2026-12-25T04:00:00Z',
      },
      {
        id: uid(8),
        tripId: uid(1),
        kind: 'commission',
        amount: '10000',
        date: '2026-12-25T04:00:00Z',
      },
    ];
    validate(ledger);
    expect(report(ledger, intervalFor('today', endedAt))).toMatchObject({
      profit: 120000n,
      received: 50000n,
      spent: 60000n,
      receivable: 160000n,
      unpaidCommission: 30000n,
    });
    expect(report(ledger, intervalFor('today', '2026-12-25T04:00:00Z'))).toMatchObject({
      profit: 0n,
      received: 100000n,
      spent: 10000n,
      cashNet: 90000n,
      receivable: 60000n,
      unpaidCommission: 20000n,
    });
  });
  it('withheld fees reduce payout once and never become an extra cash expense', () => {
    const ledger = {
      ...emptyLedger(),
      trips: [trip({ additionalExpense: '0' })],
      settlements: [{ tripId: uid(1), mode: 'withheld' as const }],
      payments: [
        { id: uid(7), tripId: uid(1), kind: 'payout' as const, amount: '130000', date: endedAt },
      ],
    };
    validate(ledger);
    expect(report(ledger)).toMatchObject({
      revenue: 160000n,
      commission: 30000n,
      profit: 130000n,
      received: 130000n,
      spent: 0n,
      receivable: 0n,
      unpaidCommission: 0n,
    });
  });
  it('rejects overpayments, payment-before-completion, missing trips and invalid mode changes', () => {
    const base = {
      ...emptyLedger(),
      trips: [trip()],
      payments: [
        { id: uid(7), tripId: uid(1), kind: 'payout' as const, amount: '160001', date: endedAt },
      ],
    };
    expect(() => validate(base)).toThrow();
    expect(() =>
      validate({ ...base, payments: [{ ...base.payments[0], amount: '1', date: startedAt }] }),
    ).toThrow();
    expect(() =>
      validate({
        ...base,
        trips: [trip({ status: 'pending' })],
        payments: [{ ...base.payments[0], amount: '1' }],
      }),
    ).toThrow();
    expect(() =>
      validate({
        ...base,
        payments: [{ ...base.payments[0], amount: '160000' }],
        settlements: [{ tripId: uid(1), mode: 'withheld' }],
      }),
    ).toThrow();
    expect(() => validate({ ...base, trips: [] })).toThrow();
  });
  it('deleting a trip cascades payments and terms, leaving independent postings', () => {
    const ledger = fixture();
    ledger.payments.push({
      id: uid(7),
      tripId: uid(1),
      kind: 'payout',
      amount: '1',
      date: endedAt,
    });
    ledger.settlements.push({ tripId: uid(1), mode: 'separate' });
    const next = deleteTrip(ledger, uid(1));
    validate(next);
    expect(next.payments).toHaveLength(0);
    expect(next.settlements).toHaveLength(0);
    expect(next.transactions).toEqual(ledger.transactions);
  });
});
describe('vehicles and graph integrity', () => {
  it('counts maintenance once and preserves history after archival', () => {
    const ledger = fixture();
    ledger.vehicles.push({
      id: uid(5),
      name: 'Xe A',
      plate: 'TEST-01',
      odometer: '100',
      archived: false,
    });
    const next = saveTransaction(
      ledger,
      tx({ vehicleId: uid(5), maintenance: { odometer: '100', notes: 'Thay dầu' } }),
    );
    expect(report(next).costs).toBe(90000n);
    expect(report(next, undefined, uid(5)).costs).toBe(40000n);
    next.vehicles[0].archived = true;
    validate(next);
    expect(report(next, undefined, uid(5)).costs).toBe(40000n);
    expect(() => saveTrip(next, trip({ id: uid(9), vehicleId: uid(5) }))).toThrow();
  });
  it('rejects backwards odometers, category-kind mismatches and duplicate logical identities', () => {
    const ledger = fixture();
    ledger.vehicles.push({ id: uid(5), name: 'Xe A', plate: '', odometer: '200', archived: false });
    ledger.transactions = [
      tx({ vehicleId: uid(5), maintenance: { odometer: '100', notes: '' } }),
      tx({
        id: uid(6),
        vehicleId: uid(5),
        date: '2026-12-25T04:00:00Z',
        maintenance: { odometer: '90', notes: '' },
      }),
    ];
    expect(() => validate(ledger)).toThrow();
    const mismatch = fixture();
    mismatch.categories.push({ id: uid(5), name: 'Thu', kind: 'income' });
    mismatch.transactions[0].categoryId = uid(5);
    expect(() => validate(mismatch)).toThrow();
    const duplicates = fixture();
    duplicates.trips.push(trip());
    expect(() => validate(duplicates)).toThrow();
  });
  it('validates explicit demo without posting samples to any live ledger', () => {
    const sample = demoLedger(endedAt);
    validate(sample);
    expect(report(sample).trips).toBe(7);
    expect(emptyLedger().trips).toHaveLength(0);
    expect(sample.trips.some((v) => v.status === 'cancelled')).toBe(true);
  });
});
describe('backup, merge and CSV', () => {
  it('round-trips all record types and exact maximum money', () => {
    const ledger = demoLedger(endedAt);
    ledger.transactions = [tx({ amount: MAX_VND.toString() })];
    ledger.trips = [];
    ledger.payments = [];
    ledger.settlements = [];
    expect(decodeBackup(encodeBackup(ledger))).toEqual(ledger);
    expect(amount(decodeBackup(encodeBackup(ledger)).transactions[0].amount)).toBe(MAX_VND);
  });
  it('rejects malformed, unsupported, negative and dangling-reference backups', () => {
    for (const input of [
      'not-json',
      '{"format":"driverledger-web","version":99}',
      JSON.stringify({
        format: 'driverledger-web',
        version: 1,
        ledger: {
          ...fixture(),
          payments: [{ id: uid(4), tripId: uid(99), kind: 'payout', amount: '1', date: endedAt }],
        },
      }),
      JSON.stringify({
        format: 'driverledger-web',
        version: 1,
        ledger: { ...emptyLedger(), transactions: [tx({ amount: '-1' })] },
      }),
    ])
      expect(() => decodeBackup(input)).toThrow();
  });
  it('merges stable IDs idempotently and refuses cross-record inconsistencies', () => {
    const original = fixture();
    const incoming = { ...emptyLedger(), transactions: [tx({ title: 'Đã sửa', amount: '60000' })] };
    const merged = mergeBackup(original, incoming);
    expect(merged.transactions).toHaveLength(2);
    expect(merged.transactions.find((v) => v.id === uid(2))?.title).toBe('Đã sửa');
    expect(mergeBackup(merged, incoming)).toEqual(merged);
    const categorized = fixture();
    categorized.categories.push({ id: uid(7), kind: 'expense', name: 'Xăng' });
    categorized.transactions[0].categoryId = uid(7);
    expect(() =>
      mergeBackup(categorized, {
        ...emptyLedger(),
        categories: [{ id: uid(7), kind: 'income', name: 'Thu mới' }],
      }),
    ).toThrow();
  });
  it('quotes CSV, neutralizes formula text and excludes cancelled/out-of-period records', () => {
    const ledger = fixture();
    ledger.transactions[0].title = '=SUM(1,2)\n"nội dung"';
    ledger.trips.push(trip({ id: uid(9), status: 'cancelled', start: 'Chuyến hủy không tính' }));
    const csv = exportCSV(ledger, intervalFor('today', endedAt));
    expect(csv.startsWith('\uFEFF')).toBe(true);
    expect(csv).toContain("'=SUM(1,2)");
    expect(csv).toContain('""nội dung""');
    expect(csv).not.toContain('Chuyến hủy không tính');
    expect(exportCSV(ledger, intervalFor('today', '2026-12-26T00:00:00Z'))).not.toContain('SUM');
  });
  it('keeps exact totals and bounded chart buckets with ten thousand trips', () => {
    const ledger = emptyLedger();
    for (let i = 0; i < 10000; i++) {
      const date = Temporal.PlainDate.from('2026-01-01')
        .add({ days: i % 365 })
        .toZonedDateTime('Asia/Ho_Chi_Minh')
        .toInstant()
        .toString();
      ledger.trips.push(
        trip({
          id: uid(100 + i),
          startedAt: date,
          endedAt: date,
          fare: '100000',
          tip: '0',
          commission: '10000',
          additionalExpense: '0',
          status: i % 5 === 0 ? 'cancelled' : 'completed',
        }),
      );
    }
    validate(ledger);
    const interval = intervalFor('year', endedAt);
    const summary = report(ledger, interval);
    expect(summary.trips).toBe(8000);
    expect(summary.revenue).toBe(800000000n);
    expect(summary.profit).toBe(720000000n);
    const data = chart(ledger, interval);
    expect(data.buckets.length).toBeLessThanOrEqual(54);
    expect(data.buckets.reduce((sum, v) => sum + v.revenue, 0n)).toBe(summary.revenue);
    expect(decodeBackup(encodeBackup(ledger))).toEqual(ledger);
  }, 20000);
});
